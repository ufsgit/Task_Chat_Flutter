import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../api/api.dart';
import '../../api/document_upload_service.dart';
import '../../core/theme.dart';
import '../../core/widgets/document_preview_upload_page.dart';
import '../../customer_details/customer_details_model.dart';
import '../../login_page/token_storage.dart';
import '../../today/today_view_model.dart';
import '../branch_manager/branch_manager_update_status_logic.dart';
import '../models/status_chip_model.dart';

/// Matches a status string against loaded [StatusChipModel] items by label or code.
StatusChipModel? findStatusChip(String status, List<StatusChipModel> chips) {
  final target = status.toLowerCase().trim();
  for (final chip in chips) {
    if (chip.label.toLowerCase().trim() == target ||
        chip.code.toLowerCase().trim() == target) {
      return chip;
    }
  }
  return null;
}

/// Resolves whether a status requires/shows the date field based on `isDate` from /api/status.
bool isDateRequiredForStatus(String status, {StatusChipModel? chip}) {
  if (status.trim().isEmpty) return false;
  if (chip != null) {
    return chip.isDate;
  }
  final lower = status.toLowerCase().trim();
  return lower != 'cancelled' && lower != 'completed';
}

/// Returns `true` if [rawDate] parses to a calendar day strictly before today.
bool isScheduleDateInPast(String rawDate, {DateTime? now}) {
  final trimmed = rawDate.trim();
  if (trimmed.isEmpty) return false;

  DateTime? parsed = DateTime.tryParse(trimmed);
  if (parsed != null) {
    parsed = parsed.isUtc ? parsed.toLocal() : parsed;
  } else {
    final parts = trimmed.split('/');
    if (parts.length == 3 && parts[2].length == 4) {
      final p0 = int.tryParse(parts[0]);
      final p1 = int.tryParse(parts[1]);
      final p2 = int.tryParse(parts[2]);
      if (p0 != null && p1 != null && p2 != null) {
        final day = p0 > 12 ? p0 : p1;
        final month = p0 > 12 ? p1 : p0;
        if (month >= 1 && month <= 12 && day >= 1 && day <= 31) {
          final candidate = DateTime(p2, month, day);
          if (candidate.month == month && candidate.day == day) {
            parsed = candidate;
          }
        }
      }
    }
  }

  if (parsed == null) return false;
  final current = now ?? DateTime.now();
  final today = DateTime(current.year, current.month, current.day);
  final target = DateTime(parsed.year, parsed.month, parsed.day);
  return target.isBefore(today);
}

/// Resolves the `isFollowUp` integer flag (1 or 0) for POST /api/status.
int resolveIsFollowUpFlag(String status, {bool? explicitIsFollowUp}) {
  if (explicitIsFollowUp != null) {
    return explicitIsFollowUp ? 1 : 0;
  }
  final lower = status.toLowerCase().trim();
  return (lower == 'completed' || lower == 'cancelled') ? 0 : 1;
}

/// Shared helper that performs the status update POST and optional document sync PUT.
Future<bool> executeStatusUpdateSubmit({
  required http.Client client,
  required Map<String, String> headers,
  required StatusUpdateRequest requestPayload,
  required CustomerDetailsData customer,
  required String status,
  required String effectiveDate,
  required String notes,
  List<String>? documents,
  void Function(bool documentsSucceeded)? onDocumentsSyncResult,
}) async {
  final response = await client
      .post(
        Uri.parse(ApiConfig.statusUpdate),
        headers: headers,
        body: jsonEncode(requestPayload.toJson()),
      )
      .timeout(const Duration(seconds: 10));

  if (response.statusCode >= 200 && response.statusCode < 300) {
    var allSucceeded = true;
    if (documents != null && !listEquals(documents, customer.documents)) {
      var docsOk = false;
      try {
        final bookingUri = Uri.parse('${ApiConfig.bookings}/${customer.id}');
        final putResponse = await client
            .put(
              bookingUri,
              headers: headers,
              body: jsonEncode({'documents': documents}),
            )
            .timeout(const Duration(seconds: 10));
        docsOk = putResponse.statusCode >= 200 && putResponse.statusCode < 300;
      } catch (_) {
        docsOk = false;
      }
      onDocumentsSyncResult?.call(docsOk);
      if (!docsOk) {
        allSucceeded = false;
      }
    }

    updateChatItemStatus(
      customerName: customer.name,
      newStatus: status,
      newDate: effectiveDate,
      newStaffNotes: notes.trim(),
    );
    return allSucceeded;
  }
  return false;
}

/// Shared picker + preview + upload flow used by both Update Status screens.
Future<void> pickAndUploadStatusDocuments({
  required BuildContext context,
  required dynamic bookingId,
  required void Function(String uploadedUrl) onUploaded,
  http.Client? client,
  TokenStorage? tokenStorage,
}) async {
  DocumentUploadService? uploadService;
  try {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'docx', 'doc', 'png', 'jpg', 'jpeg'],
    );

    if (files.isEmpty || !context.mounted) return;

    uploadService = DocumentUploadService(
      client: client,
      tokenStorage: tokenStorage,
    );
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    for (final file in files) {
      if (!context.mounted) break;

      List<int>? bytes;
      try {
        bytes = await file.readAsBytes();
      } catch (_) {}

      if (!context.mounted) break;

      final uploadedUrl = await nav.push<String>(
        MaterialPageRoute(
          builder: (context) => DocumentPreviewUploadPage(
            fileName: file.name,
            filePath: file.path,
            fileBytes: bytes != null ? Uint8List.fromList(bytes) : null,
            uploadService: uploadService,
            bookingId: bookingId,
          ),
        ),
      );

      if (!context.mounted) break;

      if (uploadedUrl != null) {
        onUploaded(uploadedUrl);
        messenger.showSnackBar(
          SnackBar(
            content: Text('Document "${file.name}" uploaded successfully'),
            backgroundColor: AppColors.primaryGreen,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  } catch (e) {
    debugPrint('FilePicker error: $e');
  } finally {
    uploadService?.close();
  }
}

/// Opens the remote document preview page for an attached document URL or path.
Future<void> previewStatusDocument(BuildContext context, String doc) async {
  final fileName = doc.split('/').last.isNotEmpty ? doc.split('/').last : doc;
  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (context) => DocumentPreviewUploadPage(
        fileName: fileName,
        fileUrl: doc,
      ),
    ),
  );
}
