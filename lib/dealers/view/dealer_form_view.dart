import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme.dart';
import '../../core/widgets/app_pill_notification.dart';
import '../../core/widgets/circular_back_button.dart';
import '../../new_booking/model/state_model.dart';
import '../../new_booking/viewmodel/district_view_model.dart';
import '../../new_booking/viewmodel/state_view_model.dart';
import '../../new_booking/widgets/district_selector_dropdown.dart';
import '../../new_booking/widgets/lead_form_card.dart';
import '../../new_booking/widgets/lead_labeled_row.dart';
import '../../new_booking/widgets/state_selector_dropdown.dart';
import '../model/dealer_model.dart';
import '../viewmodel/dealers_view_model.dart';

/// Form page for creating a new Dealer (POST /api/users) or editing one (PUT /api/users/:id).
class DealerFormView extends StatefulWidget {
  final DealersViewModel viewModel;
  final DealerModel? dealer;
  final StateViewModel? stateViewModel;
  final DistrictViewModel? districtViewModel;

  const DealerFormView({
    super.key,
    required this.viewModel,
    this.dealer,
    this.stateViewModel,
    this.districtViewModel,
  });

  @override
  State<DealerFormView> createState() => _DealerFormViewState();
}

class _DealerFormViewState extends State<DealerFormView> {
  late final TextEditingController _nameController;
  late final TextEditingController _usernameController;
  late final TextEditingController _passwordController;
  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;
  late final TextEditingController _addressController;

  late final StateViewModel _stateViewModel;
  late final DistrictViewModel _districtViewModel;
  late final bool _isLocalStateVm;
  late final bool _isLocalDistrictVm;

  String? _selectedState;
  String? _selectedDistrict;

  bool get _isEditing => widget.dealer != null;

  @override
  void initState() {
    super.initState();
    final d = widget.dealer;
    _nameController = TextEditingController(text: d?.name ?? '');
    _usernameController = TextEditingController(text: d?.username ?? '');
    _passwordController = TextEditingController();
    _phoneController = TextEditingController(text: d?.phone ?? '');
    _emailController = TextEditingController(text: d?.email ?? '');
    _addressController = TextEditingController(text: d?.address ?? '');

    if (widget.stateViewModel != null) {
      _stateViewModel = widget.stateViewModel!;
      _isLocalStateVm = false;
    } else {
      _stateViewModel = StateViewModel();
      _isLocalStateVm = true;
    }

    if (widget.districtViewModel != null) {
      _districtViewModel = widget.districtViewModel!;
      _isLocalDistrictVm = false;
    } else {
      _districtViewModel = DistrictViewModel();
      _isLocalDistrictVm = true;
    }

    _initLocationDropdowns();
  }

  Future<void> _initLocationDropdowns() async {
    final d = widget.dealer;
    if (d != null) {
      if (d.stateId != null && d.stateId! > 0) {
        _stateViewModel.selectStateById(d.stateId);
      } else if (d.stateName != null && d.stateName!.isNotEmpty) {
        _stateViewModel.selectStateByName(d.stateName);
      }
      if (d.districtId != null && d.districtId! > 0) {
        _districtViewModel.selectDistrictById(d.districtId);
      } else if (d.districtName != null && d.districtName!.isNotEmpty) {
        _districtViewModel.selectDistrictByName(d.districtName);
      }
    }

    await _stateViewModel.fetchStates();
    if (!mounted) return;

    final resolvedState = _stateViewModel.selectedStateName;
    if (resolvedState != null && resolvedState.isNotEmpty) {
      setState(() => _selectedState = resolvedState);
    }

    await _districtViewModel.fetchDistricts(
      stateId: _stateViewModel.selectedStateId,
    );
    if (!mounted) return;

    final resolvedDistrict = _districtViewModel.selectedDistrictName;
    if (resolvedDistrict != null && resolvedDistrict.isNotEmpty) {
      setState(() => _selectedDistrict = resolvedDistrict);
    }
  }

  Future<void> _onStateSelected(StateItem item) async {
    setState(() {
      _selectedState = item.name;
      _selectedDistrict = null;
    });
    _stateViewModel.selectState(item);
    _districtViewModel.clearSelection();
    await _districtViewModel.fetchDistricts(stateId: item.id);
    if (!mounted) return;
    final newDistrict = _districtViewModel.selectedDistrict;
    if (newDistrict != null) {
      setState(() => _selectedDistrict = newDistrict.name);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    if (_isLocalStateVm) _stateViewModel.dispose();
    if (_isLocalDistrictVm) _districtViewModel.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    final name = _nameController.text.trim();
    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    final phone = _phoneController.text.trim();
    final email = _emailController.text.trim();
    final address = _addressController.text.trim();
    final stateId = _stateViewModel.selectedStateId;
    final districtId = _districtViewModel.selectedDistrictId;

    if (name.isEmpty) {
      AppNotification.showError(context, 'Please enter dealer name');
      return;
    }
    if (username.isEmpty) {
      AppNotification.showError(context, 'Please enter username');
      return;
    }
    if (!_isEditing && password.trim().isEmpty) {
      AppNotification.showError(context, 'Please enter password');
      return;
    }
    if (phone.length < 10) {
      AppNotification.showError(context, 'Please enter a valid phone number');
      return;
    }
    if (email.isEmpty || !email.contains('@')) {
      AppNotification.showError(context, 'Please enter a valid email');
      return;
    }
    if (address.isEmpty) {
      AppNotification.showError(context, 'Please enter shop address');
      return;
    }
    if (stateId == null || stateId <= 0) {
      AppNotification.showError(context, 'Please select a state');
      return;
    }
    if (districtId == null || districtId <= 0) {
      AppNotification.showError(context, 'Please select a district');
      return;
    }

    final result = _isEditing
        ? await widget.viewModel.updateDealer(
            widget.dealer!.id,
            UpdateDealerRequest(
              name: name,
              username: username,
              password: password.trim().isNotEmpty ? password.trim() : null,
              phone: phone,
              email: email,
              address: address,
              stateId: stateId,
              districtId: districtId,
            ),
          )
        : await widget.viewModel.createDealer(
            CreateDealerRequest(
              name: name,
              username: username,
              password: password.trim(),
              phone: phone,
              email: email,
              address: address,
              stateId: stateId,
              districtId: districtId,
            ),
          );

    if (!mounted) return;

    if (result.isSuccess) {
      AppNotification.show(
        context,
        _isEditing ? 'Dealer updated' : 'Dealer created',
        icon: Icons.check_circle_rounded,
        iconColor: AppColors.completedText,
      );
      Navigator.of(context).pop(true);
    } else {
      AppNotification.showError(
        context,
        result.errorMessage ?? 'Operation failed',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final primaryTextColor = isDark
        ? AppDarkColors.textPrimary
        : AppColors.textPrimary;
    final dividerColor = isDark
        ? AppDarkColors.divider
        : const Color(0xFFF1F5F9);

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: scaffoldBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 68,
        leadingWidth: 56,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Center(
            child: CircularBackButton(
              onBack: () => Navigator.of(context).pop(),
            ),
          ),
        ),
        titleSpacing: 12,
        title: Text(
          _isEditing ? 'Edit Dealer' : 'New Dealer',
          style: TextStyle(
            fontFamily: 'Helvetica Neue',
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: primaryTextColor,
            letterSpacing: -0.3,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Account Details Card
              LeadFormCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Column(
                  children: [
                    LeadLabeledRow(
                      label: 'Name',
                      controller: _nameController,
                      hintText: 'Dealer Name',
                      labelWidth: 92,
                    ),
                    Divider(height: 22, thickness: 0.6, color: dividerColor),
                    LeadLabeledRow(
                      label: 'Username',
                      controller: _usernameController,
                      hintText: 'dealer_username',
                      labelWidth: 92,
                    ),
                    Divider(height: 22, thickness: 0.6, color: dividerColor),
                    LeadLabeledRow(
                      label: 'Password',
                      controller: _passwordController,
                      hintText: _isEditing
                          ? 'Leave blank to keep'
                          : '* * * * *',
                      labelWidth: 92,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 2. Contact & Address Card
              LeadFormCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Column(
                  children: [
                    LeadLabeledRow(
                      label: 'Phone',
                      controller: _phoneController,
                      hintText: 'Mobile number',
                      keyboardType: TextInputType.phone,
                      labelWidth: 92,
                      maxLength: 10,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    ),
                    Divider(height: 22, thickness: 0.6, color: dividerColor),
                    LeadLabeledRow(
                      label: 'Email',
                      controller: _emailController,
                      hintText: 'dealer@example.com',
                      keyboardType: TextInputType.emailAddress,
                      labelWidth: 92,
                    ),
                    Divider(height: 22, thickness: 0.6, color: dividerColor),
                    LeadLabeledRow(
                      label: 'Address',
                      controller: _addressController,
                      hintText: 'Shop Address',
                      labelWidth: 92,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 3. State Selector Card
              ListenableBuilder(
                listenable: _stateViewModel,
                builder: (context, _) {
                  return StateSelectorDropdown(
                    labelWidth: 92,
                    selectedState:
                        _selectedState ?? _stateViewModel.selectedStateName,
                    stateItems: _stateViewModel.states,
                    isLoading: _stateViewModel.isLoading,
                    onStateItemSelected: _onStateSelected,
                  );
                },
              ),
              const SizedBox(height: 14),

              // 4. District Selector Card
              ListenableBuilder(
                listenable: _districtViewModel,
                builder: (context, _) {
                  return DistrictSelectorDropdown(
                    labelWidth: 92,
                    selectedDistrict:
                        _selectedDistrict ??
                        _districtViewModel.selectedDistrictName,
                    districtItems: _districtViewModel.districts,
                    isLoading: _districtViewModel.isLoading,
                    onDistrictSelected: (district) {
                      setState(() => _selectedDistrict = district);
                      _districtViewModel.selectDistrictByName(district);
                    },
                    onDistrictItemSelected: (item) {
                      setState(() => _selectedDistrict = item.name);
                      _districtViewModel.selectDistrict(item);
                    },
                  );
                },
              ),
              const SizedBox(height: 24),

              // 5. Submit Button
              ListenableBuilder(
                listenable: widget.viewModel,
                builder: (context, _) {
                  final isBusy = widget.viewModel.isSubmitting;
                  return SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      key: const Key('save_dealer_button'),
                      onPressed: isBusy ? null : _handleSubmit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryRed,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: isBusy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _isEditing ? 'Save Changes' : 'Create Dealer',
                              style: const TextStyle(
                                fontFamily: 'Helvetica Neue',
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
