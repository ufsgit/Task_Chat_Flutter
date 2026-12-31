import 'dart:async';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../core/widgets/app_pill_notification.dart';
import '../../customer_details/customer_details_model.dart';
import '../../login_page/token_storage.dart';
import '../models/status_chip_model.dart';
import '../services/status_update_helper.dart';
import '../branch_manager/branch_manager_update_status_logic.dart';
import 'coordinator_update_status_logic.dart';

/// ViewModel managing state, form validation, and submissions for Coordinator status updates.
class CoordinatorUpdateStatusViewModel extends ChangeNotifier {
  final CustomerDetailsData customer;
  final CoordinatorUpdateStatusLogic _logic;
  final bool _shouldCloseClient;

  late String _selectedStatus;
  late final TextEditingController _notesController;
  late String _scheduleDate;
  late String _selectedBranchManager;
  late bool _hasBeenScheduled;
  bool _isSaving = false;
  bool _isLoadingManagers = false;
  bool _isLoadingMoreManagers = false;
  bool _hasMoreManagers = false;
  int _managerPage = 1;
  final int _managerLimit = 20;
  int _managerTotalCount = 0;
  int _managerFetchGeneration = 0;
  String _managerSearchQuery = '';
  Timer? _managerSearchDebounce;
  bool _isLoadingChips = false;
  bool _isUploadingDocument = false;
  bool _hasStatusError = false;
  String? _errorMessage;
  List<BranchHeadUser> _branchManagers = [];
  List<StatusChipModel> _statusChips = [];
  late List<String> _documents;

  CoordinatorUpdateStatusViewModel({
    required this.customer,
    http.Client? client,
    TokenStorage? tokenStorage,
    CoordinatorUpdateStatusLogic? logic,
    bool autoLoadManagers = false,
    String? initialBranchManager,
  }) : _shouldCloseClient = client == null && logic == null,
       _logic =
           logic ??
           CoordinatorUpdateStatusLogic(
             client: client,
             tokenStorage: tokenStorage,
           ) {
    _hasBeenScheduled =
        customer.hasBeenScheduled ||
        customer.status.toLowerCase() == 'scheduled' ||
        customer.status.toLowerCase() == 'completed';

    _selectedStatus = '';

    _notesController = TextEditingController();
    _scheduleDate =
        (customer.scheduleDate != null && customer.scheduleDate!.isNotEmpty)
        ? customer.scheduleDate!
        : formatCurrentDate();
    _documents = List<String>.from(customer.documents);
    final resolvedInitialManager =
        (initialBranchManager != null && initialBranchManager.trim().isNotEmpty)
        ? initialBranchManager.trim()
        : ((customer.branchHeadName != null &&
                  customer.branchHeadName!.trim().isNotEmpty)
              ? customer.branchHeadName!.trim()
              : null);

    _selectedBranchManager = resolvedInitialManager ?? '';

    if (autoLoadManagers) {
      loadBranchManagers();
    }
  }

  // Getters
  String get selectedStatus => _selectedStatus;
  TextEditingController get notesController => _notesController;
  String get scheduleDate => _scheduleDate;
  String get selectedBranchManager => _selectedBranchManager;
  bool get hasBeenScheduled => _hasBeenScheduled;
  bool get isSaving => _isSaving;
  bool get isLoadingManagers => _isLoadingManagers;
  bool get isLoadingMoreManagers => _isLoadingMoreManagers;
  bool get hasMoreManagers => _hasMoreManagers;
  int get managerPage => _managerPage;
  int get managerLimit => _managerLimit;
  int get managerTotalCount => _managerTotalCount;
  bool get isLoadingChips => _isLoadingChips;
  bool get hasStatusError => _hasStatusError;
  bool get isUploadingDocument => _isUploadingDocument;
  String? get errorMessage => _errorMessage;
  List<BranchHeadUser> get branchManagers => _branchManagers;
  List<StatusChipModel> get statusChips {
    if (_hasBeenScheduled) {
      // After scheduled: remove 'New' filter chip, show 'Completed' (and Scheduled, Cancelled)
      return _statusChips.where((chip) {
        final label = chip.label.toLowerCase();
        final code = chip.code.toLowerCase();
        return label != 'new' && code != 'new';
      }).toList();
    } else {
      // When it's New: don't show 'Completed' filter chip
      return _statusChips.where((chip) {
        final label = chip.label.toLowerCase();
        final code = chip.code.toLowerCase();
        return label != 'completed' && code != 'completed';
      }).toList();
    }
  }

  List<String> get documents => _documents;

  void addDocument(String docUrl) {
    if (!_documents.contains(docUrl)) {
      _documents.add(docUrl);
      notifyListeners();
    }
  }

  void removeDocument(String docUrl) {
    if (_documents.remove(docUrl)) {
      notifyListeners();
    }
  }

  void setUploadingDocument(bool uploading) {
    _isUploadingDocument = uploading;
    notifyListeners();
  }

  List<String> get availableManagers {
    if (_branchManagers.isEmpty) {
      return const [];
    }
    final list = _branchManagers.map((m) => m.listingLabel).toList();

    if (_managerSearchQuery.isEmpty &&
        _selectedBranchManager.isNotEmpty &&
        !list.contains(_selectedBranchManager)) {
      list.insert(0, _selectedBranchManager);
    }
    return list;
  }

  /// Debounced handler for searching branch managers via `ApiConfig.branch_head_search`.
  void onBranchManagerSearchChanged(String query) {
    _managerSearchDebounce?.cancel();
    _managerSearchQuery = query.trim();
    if (TokenStorage.isTestEnvironment) {
      loadBranchManagers(search: _managerSearchQuery);
      return;
    }
    _managerSearchDebounce = Timer(const Duration(milliseconds: 300), () {
      loadBranchManagers(search: _managerSearchQuery);
    });
  }

  /// Fetches branch head managers from API and updates available options.
  Future<void> loadBranchManagers({
    bool refresh = false,
    String? search,
  }) async {
    if (search != null) {
      _managerSearchQuery = search.trim();
    }
    final generation = ++_managerFetchGeneration;
    _isLoadingManagers = true;
    _managerPage = 1;
    notifyListeners();

    try {
      final activeSearch = _managerSearchQuery;
      final result = await _logic.fetchBranchManagersPaginated(
        page: _managerPage,
        limit: _managerLimit,
        search: activeSearch,
      );
      if (generation != _managerFetchGeneration) return;

      final managers = result.users.isNotEmpty
          ? result.users
          : await _logic.fetchBranchManagers(
              page: _managerPage,
              limit: _managerLimit,
              search: activeSearch,
            );
      if (generation != _managerFetchGeneration) return;

      if (managers.isNotEmpty) {
        _branchManagers = managers;
        _managerTotalCount = result.count > 0 ? result.count : managers.length;
        _hasMoreManagers = result.hasMore;

        if (activeSearch.isEmpty) {
          final labels = _branchManagers.map((m) => m.listingLabel).toList();

          // If customer has an assigned branch head, match it
          BranchHeadUser? matched;
          if (customer.branchHeadId != null) {
            matched = _branchManagers
                .where((m) => m.id == customer.branchHeadId)
                .firstOrNull;
          }

          final targetName =
              (customer.branchHeadName != null &&
                  customer.branchHeadName!.trim().isNotEmpty)
              ? customer.branchHeadName!.trim()
              : (_selectedBranchManager.isNotEmpty
                    ? _selectedBranchManager
                    : null);

          if (matched == null && targetName != null) {
            matched = _branchManagers
                .where(
                  (m) =>
                      m.listingLabel.toLowerCase().trim() ==
                          targetName.toLowerCase().trim() ||
                      m.name.toLowerCase().trim() ==
                          targetName.toLowerCase().trim() ||
                      (m.displayLabel != null &&
                          m.displayLabel!.toLowerCase().trim() ==
                              targetName.toLowerCase().trim()) ||
                      m.username.toLowerCase().trim() ==
                          targetName.toLowerCase().trim(),
                )
                .firstOrNull;
          }

          if (matched != null) {
            _selectedBranchManager = matched.listingLabel;
          } else if (targetName != null && labels.contains(targetName)) {
            _selectedBranchManager = targetName;
          } else if ((_selectedBranchManager.isEmpty ||
                  !labels.contains(_selectedBranchManager)) &&
              labels.isNotEmpty) {
            _selectedBranchManager = labels.first;
          }
        }
      } else {
        _branchManagers = [];
        _hasMoreManagers = false;
        _managerTotalCount = 0;
      }
    } catch (_) {
      // Ignored - fallback to availableBranchManagers
    } finally {
      if (generation == _managerFetchGeneration) {
        _isLoadingManagers = false;
        notifyListeners();
      }
    }
  }

  /// Fetches the next page of branch managers and appends them to the current list.
  Future<void> loadNextBranchManagersPage() async {
    if (_isLoadingManagers || _isLoadingMoreManagers || !_hasMoreManagers) {
      return;
    }

    final generation = _managerFetchGeneration;
    _isLoadingMoreManagers = true;
    notifyListeners();

    try {
      final nextPage = _managerPage + 1;
      final activeSearch = _managerSearchQuery;
      final result = await _logic.fetchBranchManagersPaginated(
        page: nextPage,
        limit: _managerLimit,
        search: activeSearch,
      );
      if (generation != _managerFetchGeneration) return;

      final newManagers = result.users.isNotEmpty
          ? result.users
          : await _logic.fetchBranchManagers(
              page: nextPage,
              limit: _managerLimit,
              search: activeSearch,
            );
      if (generation != _managerFetchGeneration) return;

      if (newManagers.isNotEmpty) {
        _managerPage = nextPage;
        final existingIds = _branchManagers.map((m) => m.id).toSet();
        final uniqueNew = newManagers
            .where((m) => !existingIds.contains(m.id))
            .toList();
        _branchManagers.addAll(uniqueNew);

        if (result.count > 0) {
          _managerTotalCount = result.count;
        }
        _hasMoreManagers = result.hasMore;
      } else {
        _hasMoreManagers = false;
      }
    } catch (_) {
      // Ignored
    } finally {
      _isLoadingMoreManagers = false;
      notifyListeners();
    }
  }

  List<String> get availableOptions => statusChips.map((c) => c.label).toList();

  /// Loads status filter chips from GET /api/status.
  Future<void> loadStatusChips() async {
    _isLoadingChips = true;
    notifyListeners();

    try {
      final chips = await _logic.fetchStatusChips();
      if (chips.isNotEmpty) {
        _statusChips = chips;
      }
    } catch (_) {
      // Ignored
    } finally {
      _isLoadingChips = false;
      notifyListeners();
    }
  }

  StatusChipModel? get selectedStatusChip =>
      findStatusChip(_selectedStatus, statusChips);

  CoordinatorUpdateStatusVisibility get visibility =>
      CoordinatorUpdateStatusVisibility(
        _selectedStatus,
        selectedChip: selectedStatusChip,
      );

  bool get showSchedule => visibility.showSchedule;
  bool get showBranchManager => visibility.showBranchManager;

  void setStatus(String status) {
    _hasStatusError = false;
    final matchingChip = statusChips
        .where(
          (c) =>
              c.label.toLowerCase().trim() == status.toLowerCase().trim() ||
              c.code.toLowerCase().trim() == status.toLowerCase().trim(),
        )
        .firstOrNull;
    final resolvedStatus = matchingChip != null ? matchingChip.label : status;

    if (_selectedStatus != resolvedStatus) {
      _selectedStatus = resolvedStatus;
      if (resolvedStatus.toLowerCase() == 'completed') {
        _scheduleDate = formatCurrentDate();
      }
      notifyListeners();
    }
  }

  void setScheduleDate(String date) {
    if (_scheduleDate != date) {
      _scheduleDate = date;
      notifyListeners();
    }
  }

  void setBranchManager(String manager) {
    if (_selectedBranchManager != manager) {
      _selectedBranchManager = manager;
      notifyListeners();
    }
  }

  BranchHeadUser? get selectedBranchHead {
    if (_branchManagers.isEmpty) return null;
    final selectedTrimmed = _selectedBranchManager.toLowerCase().trim();
    if (customer.branchHeadId != null) {
      final byId = _branchManagers
          .where((m) => m.id == customer.branchHeadId)
          .firstOrNull;
      if (byId != null &&
          (byId.listingLabel.toLowerCase().trim() == selectedTrimmed ||
              byId.name.toLowerCase().trim() == selectedTrimmed ||
              (byId.displayLabel != null &&
                  byId.displayLabel!.toLowerCase().trim() ==
                      selectedTrimmed))) {
        return byId;
      }
    }
    return _branchManagers
        .where(
          (m) =>
              m.listingLabel.toLowerCase().trim() == selectedTrimmed ||
              m.name.toLowerCase().trim() == selectedTrimmed ||
              (m.displayLabel != null &&
                  m.displayLabel!.toLowerCase().trim() == selectedTrimmed) ||
              m.username.toLowerCase().trim() == selectedTrimmed,
        )
        .firstOrNull;
  }

  /// Saves the status update to the backend API and shows user feedback.
  Future<bool> saveStatus(BuildContext context) async {
    if (_isSaving) return false;

    if (availableOptions.isEmpty) {
      _errorMessage = 'No status available from server';
      if (context.mounted) {
        AppNotification.showError(context, _errorMessage!);
      }
      notifyListeners();
      return false;
    }

    if (_selectedStatus.trim().isEmpty) {
      _hasStatusError = true;
      _errorMessage = 'Select status';
      if (context.mounted) {
        AppNotification.showError(context, 'Select status');
      }
      notifyListeners();
      return false;
    }

    if (_selectedStatus.toLowerCase() == 'completed') {
      _scheduleDate = formatCurrentDate();
    } else if (showSchedule && _scheduleDate.trim().isEmpty) {
      _errorMessage = 'Please select a date';
      if (context.mounted) {
        AppNotification.showError(context, _errorMessage!);
      }
      notifyListeners();
      return false;
    } else if (showSchedule && isScheduleDateInPast(_scheduleDate)) {
      _errorMessage = 'Schedule date cannot be in the past';
      if (context.mounted) {
        AppNotification.showError(context, _errorMessage!);
      }
      notifyListeners();
      return false;
    }

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    bool? documentsSyncOk;
    try {
      final selectedBm = selectedBranchHead;
      final bmId = selectedBm?.id ?? customer.branchHeadId;
      final bmName = selectedBm?.name ?? _selectedBranchManager;
      final districtId = selectedBm?.districtId;
      final districtName = selectedBm?.districtName;
      final success = await _logic.submitStatusUpdate(
        customer: customer,
        status: _selectedStatus,
        scheduleDate: _scheduleDate,
        notes: _notesController.text,
        branchManager: _selectedBranchManager,
        branchManagerId: bmId,
        branchManagerName: bmName,
        districtId: districtId,
        districtName: districtName,
        isFollowUp: selectedStatusChip?.isFollowUp,
        documents: _documents,
        onDocumentsSyncResult: (ok) => documentsSyncOk = ok,
      );

      if (success) {
        if (context.mounted) {
          AppNotification.showStatusChange(
            context,
            status: _selectedStatus,
            customerName: customer.name,
            assignment: _selectedBranchManager,
          );
          if (documentsSyncOk == true) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Documents updated successfully'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }
        _isSaving = false;
        notifyListeners();
        return true;
      } else {
        _errorMessage = documentsSyncOk == false
            ? 'Failed to save documents on server'
            : 'Failed to update status on server';
        if (context.mounted) {
          AppNotification.showError(context, _errorMessage!);
        }
        _isSaving = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _errorMessage = 'Connection error';
      if (context.mounted) {
        AppNotification.showError(context, _errorMessage!);
      }
      _isSaving = false;
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    _managerSearchDebounce?.cancel();
    _notesController.dispose();
    if (_shouldCloseClient) {
      _logic.client.close();
    }
    super.dispose();
  }
}
