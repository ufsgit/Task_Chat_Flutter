import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/widgets/app_pill_notification.dart';
import '../../core/widgets/circular_back_button.dart';
import '../../core/widgets/document_preview_upload_page.dart';
import '../../core/theme.dart';
import '../../api/document_upload_service.dart';
import '../../login_page/login_model.dart';
import '../../settings/settings_model.dart';
import '../viewmodel/add_booking_view_model.dart';
import '../viewmodel/area_view_model.dart';
import '../viewmodel/district_view_model.dart';
import '../model/add_booking_model.dart';
import '../model/state_model.dart';
import '../viewmodel/state_view_model.dart';
import '../widgets/area_selector_dropdown.dart';
import '../widgets/district_selector_dropdown.dart';
import '../widgets/lead_document_upload_card.dart';
import '../widgets/lead_form_card.dart';
import '../widgets/lead_labeled_row.dart';
import '../widgets/lead_stage_selector.dart';
import '../widgets/location_link_card.dart';
import '../widgets/state_selector_dropdown.dart';

class AddBookingView extends StatefulWidget {
  final LeadFormData? initialData;
  final List<String>? stages;
  final ValueChanged<LeadFormData>? onSave;
  final VoidCallback? onCancel;
  final AreaViewModel? areaViewModel;
  final DistrictViewModel? districtViewModel;
  final StateViewModel? stateViewModel;
  final AddBookingViewModel? viewModel;
  final bool? isCoordinator;

  const AddBookingView({
    super.key,
    this.initialData,
    this.stages,
    this.onSave,
    this.onCancel,
    this.areaViewModel,
    this.districtViewModel,
    this.stateViewModel,
    this.viewModel,
    this.isCoordinator,
  });

  @override
  State<AddBookingView> createState() => _AddBookingViewState();
}

/// Backwards compatibility alias for [AddBookingView].
typedef add_booking = AddBookingView;

class _AddBookingViewState extends State<AddBookingView> {
  late final TextEditingController _nameController;
  late final TextEditingController _mobileController;
  late final TextEditingController _addressController;
  late final TextEditingController _notesController;
  late final TextEditingController _mapLinkController;
  late final AddBookingViewModel _viewModel;
  late List<String> _documents;
  final bool _isUploadingDocument = false;
  bool _isLocalViewModel = false;

  late List<String> _stages;
  late int _selectedStageIndex;
  late bool _isCoordinator;
  String? _selectedState;
  String? _selectedDistrict;

  @override
  void initState() {
    super.initState();
    final data = widget.initialData ?? initialLeadData;
    _nameController = TextEditingController(text: data.name);
    _mobileController = TextEditingController(text: data.mobile);
    _addressController = TextEditingController(text: data.address);
    _notesController = TextEditingController(text: data.notes);
    _mapLinkController = TextEditingController(text: data.mapLink ?? '');
    _documents = List<String>.from(data.documents);

    _stages = widget.stages ?? defaultLeadStages;
    final stageIdx = _stages.indexOf(data.stage);
    _selectedStageIndex = stageIdx != -1 ? stageIdx : 0;

    _isCoordinator = widget.isCoordinator ?? false;
    _selectedState = data.stateName;
    _selectedDistrict = data.district;

    if (widget.viewModel != null) {
      _viewModel = widget.viewModel!;
      _isLocalViewModel = false;
    } else {
      _viewModel = AddBookingViewModel(
        areaViewModel: widget.areaViewModel,
        districtViewModel: widget.districtViewModel,
        stateViewModel: widget.stateViewModel,
      );
      _isLocalViewModel = true;
    }

    if (data.stateId != null && data.stateId! > 0) {
      _viewModel.stateViewModel.selectStateById(data.stateId);
    } else if (data.stateName != null && data.stateName!.isNotEmpty) {
      _viewModel.stateViewModel.selectStateByName(data.stateName);
    }

    if (data.district != null && data.district!.isNotEmpty) {
      _viewModel.districtViewModel.selectDistrictByName(data.district);
    }

    if (widget.isCoordinator != null) {
      if (_isCoordinator) {
        _viewModel.areaViewModel.isCoordinator = true;
        _initCoordinatorDistrictAndAreas(data);
      } else {
        _viewModel.areaViewModel.isCoordinator = false;
        _viewModel.areaViewModel.fetchAreas(isCoordinator: false);
      }
    } else {
      _loadCoordinatorRole();
    }

    if (data.areaId != null) {
      _viewModel.areaViewModel.selectAreaById(data.areaId);
    }
  }

  Future<void> _initCoordinatorDistrictAndAreas(LeadFormData data) async {
    UserModel? user;
    if (data.district == null || data.district!.isEmpty) {
      user = await UserProfileData.loadUser();
      if (!mounted) return;
      if (user != null) {
        if (user.stateName != null && user.stateName!.isNotEmpty) {
          setState(() {
            _selectedState = user!.stateName;
          });
          _viewModel.stateViewModel.selectStateByName(user.stateName);
        } else if (user.stateId != null && user.stateId! > 0) {
          _viewModel.stateViewModel.selectStateById(user.stateId);
        }

        if (user.districtName != null && user.districtName!.isNotEmpty) {
          setState(() {
            _selectedDistrict = user!.districtName;
          });
          _viewModel.districtViewModel.selectDistrictByName(user.districtName);
        } else if (user.districtId != null && user.districtId! > 0) {
          _viewModel.districtViewModel.selectDistrictById(user.districtId);
        }
      }
    }

    await _viewModel.stateViewModel.fetchStates();
    if (!mounted) return;

    final resolvedStateName = _viewModel.stateViewModel.selectedStateName;
    if (resolvedStateName != null && resolvedStateName.isNotEmpty) {
      setState(() {
        _selectedState = resolvedStateName;
      });
    }

    await _viewModel.districtViewModel.fetchDistricts(
      stateId: _viewModel.stateViewModel.selectedStateId,
    );
    if (!mounted) return;

    if (user != null) {
      if (user.districtId != null && user.districtId! > 0) {
        _viewModel.districtViewModel.selectDistrictById(user.districtId);
      } else if (user.districtName != null && user.districtName!.isNotEmpty) {
        _viewModel.districtViewModel.selectDistrictByName(user.districtName);
      }
    }

    final resolvedName = _viewModel.districtViewModel.selectedDistrictName;
    if (resolvedName != null && resolvedName.isNotEmpty) {
      setState(() {
        _selectedDistrict = resolvedName;
      });
    }

    final selectedDId = _viewModel.districtViewModel.selectedDistrictId;
    final effectiveDistrictId =
        (selectedDId != null && selectedDId > 0) ? selectedDId : user?.districtId;
    _viewModel.areaViewModel.fetchAreas(
      isCoordinator: true,
      districtId: effectiveDistrictId,
    );
  }

  Future<void> _loadCoordinatorRole() async {
    final user = await UserProfileData.loadUser();
    if (mounted && user != null) {
      final isCoord = user.canSelectDistrictInBooking;
      setState(() {
        _isCoordinator = isCoord;
        _viewModel.areaViewModel.isCoordinator = isCoord;
        if (user.stateName != null && user.stateName!.isNotEmpty) {
          _selectedState = user.stateName;
          _viewModel.stateViewModel.selectStateByName(user.stateName);
        } else if (user.stateId != null && user.stateId! > 0) {
          _viewModel.stateViewModel.selectStateById(user.stateId);
        }
        if (user.districtName != null && user.districtName!.isNotEmpty) {
          _selectedDistrict = user.districtName;
          _viewModel.districtViewModel.selectDistrictByName(user.districtName);
        } else if (user.districtId != null && user.districtId! > 0) {
          _viewModel.districtViewModel.selectDistrictById(user.districtId);
        }
      });
      if (isCoord) {
        await _viewModel.stateViewModel.fetchStates();
        if (!mounted) return;
        final resolvedStateName = _viewModel.stateViewModel.selectedStateName;
        if (resolvedStateName != null && resolvedStateName.isNotEmpty) {
          setState(() {
            _selectedState = resolvedStateName;
          });
        }
        await _viewModel.districtViewModel.fetchDistricts(
          stateId: _viewModel.stateViewModel.selectedStateId,
        );
        if (!mounted) return;
        if (user.districtId != null && user.districtId! > 0) {
          _viewModel.districtViewModel.selectDistrictById(user.districtId);
        }
        final resolvedName = _viewModel.districtViewModel.selectedDistrictName;
        if (resolvedName != null && resolvedName.isNotEmpty) {
          setState(() {
            _selectedDistrict = resolvedName;
          });
        }
        final selectedDId = _viewModel.districtViewModel.selectedDistrictId;
        final dId = (selectedDId != null && selectedDId > 0)
            ? selectedDId
            : user.districtId;
        _viewModel.areaViewModel.fetchAreas(
          isCoordinator: true,
          districtId: dId,
        );
      } else {
        _viewModel.areaViewModel.fetchAreas(isCoordinator: false);
      }
    } else if (mounted) {
      _viewModel.areaViewModel.fetchAreas(isCoordinator: false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    _addressController.dispose();
    _notesController.dispose();
    _mapLinkController.dispose();
    if (_isLocalViewModel) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  Future<void> _onStateSelected(StateItem item) async {
    setState(() {
      _selectedState = item.name;
      _selectedDistrict = null;
    });
    _viewModel.stateViewModel.selectState(item);
    _viewModel.districtViewModel.clearSelection();
    _viewModel.areaViewModel.clearSelection();
    await _viewModel.districtViewModel.fetchDistricts(stateId: item.id);
    if (!mounted) return;
    final newDistrict = _viewModel.districtViewModel.selectedDistrict;
    if (newDistrict != null) {
      setState(() {
        _selectedDistrict = newDistrict.name;
      });
      if (newDistrict.id > 0) {
        _viewModel.areaViewModel.fetchAreas(
          isCoordinator: true,
          districtId: newDistrict.id,
        );
      }
    }
  }

  Future<void> _handleSave() async {
    final selectedStage =
        (_selectedStageIndex >= 0 && _selectedStageIndex < _stages.length)
        ? _stages[_selectedStageIndex]
        : (_stages.isNotEmpty ? _stages[0] : 'NEW');

    final stateVm = _viewModel.stateViewModel;
    final selectedStateItem = stateVm.selectedState;
    final effectiveStateId = _isCoordinator
        ? (selectedStateItem != null && selectedStateItem.id > 0
              ? selectedStateItem.id
              : null)
        : null;
    final effectiveStateName = _isCoordinator
        ? (_selectedState ?? selectedStateItem?.name)
        : null;

    final districtVm = _viewModel.districtViewModel;
    final selectedDistrictItem = districtVm.selectedDistrict;
    final effectiveDistrictId = _isCoordinator
        ? (selectedDistrictItem != null && selectedDistrictItem.id > 0
              ? selectedDistrictItem.id
              : null)
        : null;
    final effectiveDistrictName = _isCoordinator
        ? (_selectedDistrict ?? selectedDistrictItem?.name)
        : null;

    final trimmedMapLink = _mapLinkController.text.trim();
    final result = LeadFormData(
      name: _nameController.text.trim(),
      mobile: _mobileController.text.trim(),
      address: _addressController.text.trim(),
      notes: _notesController.text.trim(),
      stage: selectedStage,
      areaId: _viewModel.areaViewModel.selectedAreaId,
      areaName: _viewModel.areaViewModel.selectedAreaName,
      stateId: effectiveStateId,
      stateName: effectiveStateName,
      districtId: effectiveDistrictId,
      districtName: effectiveDistrictName,
      district: effectiveDistrictName,
      mapLink: trimmedMapLink.isNotEmpty ? trimmedMapLink : null,
      documents: _documents,
    );

    final saveResult = await _viewModel.saveBooking(result);

    if (!mounted) return;

    if (saveResult.isSuccess) {
      AppNotification.showBookingSaved(context, aboveBottomNav: true);

      if (widget.onSave != null) {
        widget.onSave!(result);
      } else {
        Navigator.of(context).pop(result);
      }
    } else {
      AppNotification.showError(
        context,
        saveResult.errorMessage ?? 'Failed to save booking',
        aboveBottomNav: true,
      );
    }
  }

  void _handleCancel() {
    if (widget.onCancel != null) {
      widget.onCancel!();
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _handlePickDocuments() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'docx', 'doc', 'png', 'jpg', 'jpeg'],
      );

      if (files.isNotEmpty && mounted) {
        final uploadService = DocumentUploadService(client: _viewModel.client);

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
              ),
            ),
          );

          if (!mounted) break;

          if (uploadedUrl != null) {
            setState(() {
              if (!_documents.contains(uploadedUrl)) {
                _documents.add(uploadedUrl);
              }
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Document "${file.name}" uploaded successfully',
                  style: const TextStyle(fontFamily: 'Helvetica Neue'),
                ),
                backgroundColor: AppColors.whatsappGreen,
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
        builder: (context) =>
            DocumentPreviewUploadPage(fileName: fileName, fileUrl: doc),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryTextColor = isDark
        ? AppDarkColors.textPrimary
        : const Color(0xFF0F172A);
    final subtitleTextColor = isDark
        ? AppDarkColors.textSubtitle
        : const Color(0xFF475569);
    final placeholderColor = isDark
        ? AppDarkColors.textPlaceholder
        : const Color(0xFF94A3B8);
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: scaffoldBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leadingWidth: 58,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16.0),
          child: Center(child: CircularBackButton(onBack: _handleCancel)),
        ),
        title: Text(
          'New booking',
          style: TextStyle(
            color: primaryTextColor,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        titleSpacing: 8,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Name Card
              LeadFormCard(
                child: TextField(
                  controller: _nameController,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w500,
                    color: primaryTextColor,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Full Name',
                    hintStyle: TextStyle(color: placeholderColor),
                    border: InputBorder.none,
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 2. Mobile Card
              LeadFormCard(
                child: LeadLabeledRow(
                  label: 'Mobile',
                  controller: _mobileController,
                  hintText: 'Mobile number',
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9+\- ]')),
                  ],
                  maxLength: 15,
                ),
              ),
              const SizedBox(height: 14),

              // 3. Address & Notes Card
              LeadFormCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 12.0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LeadLabeledRow(
                      label: 'Address',
                      controller: _addressController,
                      hintText: 'Address',
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12.0),
                      child: Divider(
                        height: 1,
                        thickness: 0.6,
                        color: isDark
                            ? AppDarkColors.divider
                            : const Color(0xFFF1F5F9),
                      ),
                    ),
                    Text(
                      'Customer Notes',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: primaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _notesController,
                      maxLines: 4,
                      style: TextStyle(
                        fontSize: 14,
                        color: isDark
                            ? AppDarkColors.textPrimary
                            : const Color(0xFF334155),
                      ),
                      decoration: InputDecoration(
                        hintText:
                            'Add client requirements, background, or preferred contact time...',
                        hintStyle: TextStyle(
                          color: placeholderColor,
                          fontSize: 13.5,
                          height: 1.4,
                        ),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              // 4. State & District Selector Cards (for Coordinator role)
              if (_isCoordinator) ...[
                ListenableBuilder(
                  listenable: _viewModel.stateViewModel,
                  builder: (context, _) {
                    final stateVm = _viewModel.stateViewModel;
                    final currentSelectedState =
                        _selectedState ??
                        stateVm.selectedStateName ??
                        stateVm.states.firstOrNull?.name;

                    return StateSelectorDropdown(
                      selectedState: currentSelectedState,
                      stateItems: stateVm.states,
                      isLoading: stateVm.isLoading,
                      onStateItemSelected: _onStateSelected,
                    );
                  },
                ),
                const SizedBox(height: 14),
                ListenableBuilder(
                  listenable: _viewModel.districtViewModel,
                  builder: (context, _) {
                    final districtVm = _viewModel.districtViewModel;
                    final currentSelected =
                        _selectedDistrict ??
                        districtVm.selectedDistrictName ??
                        districtVm.districts.firstOrNull?.name;

                    return DistrictSelectorDropdown(
                      selectedDistrict: currentSelected,
                      districtItems: districtVm.districts,
                      isLoading: districtVm.isLoading,
                      onDistrictSelected: (district) {
                        setState(() {
                          _selectedDistrict = district;
                        });
                        districtVm.selectDistrictByName(district);
                        final selectedItem = districtVm.selectedDistrict;
                        if (selectedItem != null && selectedItem.id > 0) {
                          _viewModel.areaViewModel.fetchAreas(
                            isCoordinator: true,
                            districtId: selectedItem.id,
                          );
                        }
                      },
                      onDistrictItemSelected: (item) {
                        setState(() {
                          _selectedDistrict = item.name;
                        });
                        districtVm.selectDistrict(item);
                        if (item.id > 0) {
                          _viewModel.areaViewModel.fetchAreas(
                            isCoordinator: true,
                            districtId: item.id,
                          );
                        }
                      },
                    );
                  },
                ),
                const SizedBox(height: 14),
              ],

              // 5. Area Selector Card
              AreaSelectorDropdown(viewModel: _viewModel.areaViewModel),
              const SizedBox(height: 14),

              // 5b. Location Link Card (Manual link, Current Location, or MapR Picker)
              LocationLinkCard(controller: _mapLinkController),
              const SizedBox(height: 14),

              // 6. Attach Documents Card
              LeadDocumentUploadCard(
                documents: _documents,
                isUploading: _isUploadingDocument,
                onTap: _isUploadingDocument ? null : _handlePickDocuments,
                onPreview: _handlePreviewDocument,
                onRemove: (doc) {
                  setState(() {
                    _documents.remove(doc);
                  });
                },
              ),
              const SizedBox(height: 22),

              // 6. Lead Stage Selector
              LeadStageSelector(
                stages: _stages,
                selectedIndex: _selectedStageIndex,
                onStageSelected: (index) {
                  setState(() {
                    _selectedStageIndex = index;
                  });
                },
              ),
              const SizedBox(height: 28),

              // 5. Save Lead Button
              ListenableBuilder(
                listenable: _viewModel,
                builder: (context, _) {
                  return SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _viewModel.isSubmitting ? null : _handleSave,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.whatsappGreen,
                        foregroundColor: isDark
                            ? const Color(0xFF0B141B)
                            : Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: _viewModel.isSubmitting
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            )
                          : const Text(
                              'Save',
                              style: TextStyle(
                                fontFamily: 'Helvetica Neue',
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 14),

              // 6. Cancel Button (pure text with no background)
              Center(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _handleCancel,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16.0,
                      vertical: 8.0,
                    ),
                    child: Text(
                      'Cancel',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: subtitleTextColor,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
