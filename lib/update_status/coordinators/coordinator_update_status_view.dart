import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../api/document_upload_service.dart';
import '../../core/theme.dart';
import '../../core/widgets/document_preview_upload_page.dart';
import '../../customer_details/customer_details_model.dart';
import '../../login_page/token_storage.dart';
import '../status_update_result.dart';
import '../widgets/attach_documents_card.dart';
import '../widgets/branch_manager_field_card.dart';
import '../widgets/notes_field_card.dart';
import '../widgets/calender_field_card.dart';
import '../widgets/status_selector_chips.dart';
import '../widgets/update_status_header.dart';
import 'coordinator_update_status_view_model.dart';

/// Screen allowing Coordinator (formerly Super Admin) to update the status, notes, schedule,
/// and assigned branch manager for a customer lead using MVVM/MVVC architecture.
class CoordinatorUpdateStatusView extends StatefulWidget {
  final CustomerDetailsData customer;
  final http.Client? client;
  final TokenStorage? tokenStorage;
  final CoordinatorUpdateStatusViewModel? viewModel;

  const CoordinatorUpdateStatusView({
    super.key,
    required this.customer,
    this.client,
    this.tokenStorage,
    this.viewModel,
  });

  @override
  State<CoordinatorUpdateStatusView> createState() =>
      _CoordinatorUpdateStatusViewState();
}

/// Backward compatibility alias for CoordinatorUpdateStatusView
typedef CoordinatorUpdateStatusPage = CoordinatorUpdateStatusView;

class _CoordinatorUpdateStatusViewState
    extends State<CoordinatorUpdateStatusView> {
  late final CoordinatorUpdateStatusViewModel _viewModel;
  late final bool _internalVm;

  @override
  void initState() {
    super.initState();
    if (widget.viewModel != null) {
      _viewModel = widget.viewModel!;
      _internalVm = false;
    } else {
      _viewModel = CoordinatorUpdateStatusViewModel(
        customer: widget.customer,
        client: widget.client,
        tokenStorage: widget.tokenStorage,
      );
      _internalVm = true;
    }
    _viewModel.loadBranchManagers();
    _viewModel.loadStatusChips();
  }

  @override
  void dispose() {
    if (_internalVm) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  Future<void> _handleSave() async {
    final success = await _viewModel.saveStatus(context);
    if (success && mounted) {
      Navigator.of(context).pop(
        StatusUpdateResult(
          status: _viewModel.selectedStatus,
          scheduleDate: _viewModel.scheduleDate,
          notes: widget.customer.notes,
          staffNotes: _viewModel.notesController.text.trim(),
          documents: _viewModel.documents,
          branchManager: _viewModel.selectedBranchManager,
        ),
      );
    }
  }

  Future<void> _handlePickDocuments() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'docx', 'doc', 'png', 'jpg', 'jpeg'],
      );

      if (files.isNotEmpty && mounted) {
        final uploadService = DocumentUploadService(
          client: widget.client,
          tokenStorage: widget.tokenStorage,
        );

        for (final file in files) {
          if (!mounted) break;

          List<int>? bytes;
          try {
            bytes = await file.readAsBytes();
          } catch (_) {}

          if (!mounted) break;

          final uploadedUrl = await Navigator.of(context).push<String>(
            MaterialPageRoute(
              builder: (context) => DocumentPreviewUploadPage(
                fileName: file.name,
                filePath: file.path,
                fileBytes: bytes != null ? Uint8List.fromList(bytes) : null,
                uploadService: uploadService,
                bookingId: widget.customer.id,
              ),
            ),
          );

          if (!mounted) break;

          if (uploadedUrl != null) {
            _viewModel.addDocument(uploadedUrl);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Document "${file.name}" uploaded successfully'),
                backgroundColor: AppColors.primaryGreen,
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }
      }
    } catch (e) {
      debugPrint('FilePicker error: $e');
    }
  }

  Future<void> _handlePreviewDocument(String doc) async {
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

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _viewModel,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          body: SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 12.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Header with back button, avatar, and Customer Name
                  UpdateStatusHeader(
                    customerName: widget.customer.name,
                    onBack: () => Navigator.of(context).pop(),
                  ),

                  const SizedBox(height: 20),

                  // 2. Select Status Section
                  const Text(
                    'Select Status',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  StatusSelectorChips(
                    selectedStatus: _viewModel.selectedStatus,
                    chips: _viewModel.statusChips,
                    options: _viewModel.availableOptions,
                    isLoading: _viewModel.isLoadingChips,
                    hasError: _viewModel.hasStatusError,
                    onStatusSelected: _viewModel.setStatus,
                  ),

                  const SizedBox(height: 20),

                  // 3. Branch Manager Selection Card
                  BranchManagerFieldCard(
                    selectedManager: _viewModel.selectedBranchManager,
                    onManagerChanged: _viewModel.setBranchManager,
                    managers: _viewModel.availableManagers,
                    isLoading: _viewModel.isLoadingManagers,
                    hasMore: _viewModel.hasMoreManagers,
                    isLoadingMore: _viewModel.isLoadingMoreManagers,
                    onLoadMore: _viewModel.loadNextBranchManagersPage,
                  ),

                  const SizedBox(height: 20),

                  // 4. Schedule (Calendar) Section (hidden when Cancelled)
                  if (_viewModel.showSchedule) ...[
                    ScheduleFieldCard(
                      dateText: _viewModel.scheduleDate,
                      onDateChanged: _viewModel.setScheduleDate,
                    ),
                    const SizedBox(height: 20),
                  ],

                  // 5. Notes Section (read-only per requirements)
                  NotesFieldCard(controller: _viewModel.notesController),

                  const SizedBox(height: 20),

                  // 6. Attach Documents Section
                  AttachDocumentsCard(
                    documents: _viewModel.documents,
                    onAttach: _viewModel.isUploadingDocument ? null : _handlePickDocuments,
                    onDelete: _viewModel.removeDocument,
                    onPreview: _handlePreviewDocument,
                  ),

                  const SizedBox(height: 24),

                  // 7. Save Button
                  SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _viewModel.isSaving ? null : _handleSave,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.whatsappGreen,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(26),
                        ),
                      ),
                      child: _viewModel.isSaving
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.check, size: 20, color: Colors.white),
                                SizedBox(width: 8),
                                Text(
                                  'Save',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
