import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../api/api.dart';
import '../../customer_details/customer_details_model.dart';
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
    }

    updateChatItemStatus(
      customerName: customer.name,
      newStatus: status,
      newDate: effectiveDate,
      newStaffNotes: notes.trim(),
    );
    return true;
  }
  return false;
}
