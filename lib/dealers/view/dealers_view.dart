import 'package:flutter/material.dart';
import '../../core/page_transition/slide_up_route.dart';
import '../../core/theme.dart';
import '../../core/widgets/app_pill_notification.dart';
import '../../core/widgets/circular_back_button.dart';
import '../../today/widgets/search_input_field.dart';
import '../model/dealer_model.dart';
import '../viewmodel/dealers_view_model.dart';
import 'dealer_form_view.dart';

/// Page listing Dealers with search, pagination, New Dealer creation, editing, and status toggle.
class DealersView extends StatefulWidget {
  final DealersViewModel? viewModel;

  const DealersView({super.key, this.viewModel});

  @override
  State<DealersView> createState() => _DealersViewState();
}

class _DealersViewState extends State<DealersView> {
  late final DealersViewModel _viewModel;
  late final bool _isLocalViewModel;
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    if (widget.viewModel != null) {
      _viewModel = widget.viewModel!;
      _isLocalViewModel = false;
    } else {
      _viewModel = DealersViewModel();
      _isLocalViewModel = true;
    }
    _scrollController = ScrollController()..addListener(_onScroll);
    _viewModel.fetchDealers();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 200) {
      _viewModel.fetchDealers(loadMore: true);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    if (_isLocalViewModel) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  Future<void> _openDealerForm([DealerModel? dealer]) async {
    await Navigator.of(context).push(
      SlideUpRoute(
        page: DealerFormView(viewModel: _viewModel, dealer: dealer),
      ),
    );
  }

  Future<void> _handleToggleStatus(DealerModel dealer) async {
    final result = await _viewModel.toggleDealerStatus(dealer);
    if (!mounted) return;
    if (result.isSuccess) {
      AppNotification.show(
        context,
        dealer.isActive ? 'Dealer deactivated' : 'Dealer activated',
        icon: Icons.check_circle_rounded,
        iconColor: AppColors.completedText,
      );
    } else {
      AppNotification.showError(
        context,
        result.errorMessage ?? 'Failed to update dealer status',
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
    final subtitleColor = isDark
        ? AppDarkColors.textSubtitle
        : AppColors.textSubtitle;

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
          'Dealers',
          style: TextStyle(
            fontFamily: 'Helvetica Neue',
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: primaryTextColor,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: TextButton.icon(
                key: const Key('new_dealer_button'),
                onPressed: () => _openDealerForm(),
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.primaryRed,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text(
                  'New Dealer',
                  style: TextStyle(
                    fontFamily: 'Helvetica Neue',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
              child: SearchInputField(
                controller: _viewModel.searchController,
                hintText: 'Search dealers...',
                padding: EdgeInsets.zero,
                onChanged: _viewModel.onSearchChanged,
              ),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: _viewModel,
                builder: (context, _) {
                  if (_viewModel.isLoading && _viewModel.dealers.isEmpty) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primaryRed,
                      ),
                    );
                  }

                  if (_viewModel.errorMessage != null &&
                      _viewModel.dealers.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _viewModel.errorMessage!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: subtitleColor,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: () => _viewModel.fetchDealers(),
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  if (_viewModel.dealers.isEmpty) {
                    return Center(
                      child: Text(
                        'No dealers found',
                        style: TextStyle(
                          fontFamily: 'Helvetica Neue',
                          color: subtitleColor,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    );
                  }

                  return RefreshIndicator(
                    onRefresh: () => _viewModel.fetchDealers(),
                    color: AppColors.primaryRed,
                    child: ListView.separated(
                      controller: _scrollController,
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                      itemCount:
                          _viewModel.dealers.length +
                          (_viewModel.isLoadingMore ? 1 : 0),
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        if (index >= _viewModel.dealers.length) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Center(
                              child: CircularProgressIndicator(
                                color: AppColors.primaryRed,
                              ),
                            ),
                          );
                        }
                        final dealer = _viewModel.dealers[index];
                        return _DealerCard(
                          dealer: dealer,
                          isToggling: _viewModel.togglingDealerId == dealer.id,
                          onEdit: () => _openDealerForm(dealer),
                          onToggleStatus: () => _handleToggleStatus(dealer),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DealerCard extends StatelessWidget {
  final DealerModel dealer;
  final bool isToggling;
  final VoidCallback onEdit;
  final VoidCallback onToggleStatus;

  const _DealerCard({
    required this.dealer,
    required this.isToggling,
    required this.onEdit,
    required this.onToggleStatus,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppDarkColors.surfaceCard : AppColors.surfaceWhite;
    final borderColor = isDark ? AppDarkColors.border : AppColors.border;
    final primaryText = isDark
        ? AppDarkColors.textPrimary
        : AppColors.textPrimary;
    final subtitleText = isDark
        ? AppDarkColors.textSubtitle
        : AppColors.textSubtitle;

    final statusBg = dealer.isActive
        ? (isDark ? AppDarkColors.completedBg : AppColors.completedBg)
        : (isDark ? AppDarkColors.cancelledBg : AppColors.cancelledBg);
    final statusFg = dealer.isActive
        ? (isDark ? AppDarkColors.completedText : AppColors.completedText)
        : (isDark ? AppDarkColors.cancelledText : AppColors.cancelledText);

    final locationParts = [
      dealer.districtName,
      dealer.stateName,
    ].where((s) => s != null && s.trim().isNotEmpty).cast<String>().toList();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dealer.name,
                      style: TextStyle(
                        fontFamily: 'Helvetica Neue',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: primaryText,
                      ),
                    ),
                    if (dealer.username.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        '@${dealer.username}',
                        style: TextStyle(
                          fontFamily: 'Helvetica Neue',
                          fontSize: 13,
                          color: subtitleText,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  dealer.isActive ? 'Active' : 'Inactive',
                  style: TextStyle(
                    fontFamily: 'Helvetica Neue',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: statusFg,
                  ),
                ),
              ),
            ],
          ),
          if (dealer.phone != null && dealer.phone!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              dealer.phone!,
              style: TextStyle(
                fontFamily: 'Helvetica Neue',
                fontSize: 13.5,
                color: primaryText,
              ),
            ),
          ],
          if (locationParts.isNotEmpty ||
              (dealer.address != null && dealer.address!.isNotEmpty)) ...[
            const SizedBox(height: 4),
            Text(
              [
                if (dealer.address != null && dealer.address!.isNotEmpty)
                  dealer.address!,
                ...locationParts,
              ].join(' • '),
              style: TextStyle(
                fontFamily: 'Helvetica Neue',
                fontSize: 12.5,
                color: subtitleText,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Edit'),
                style: TextButton.styleFrom(
                  foregroundColor: primaryText,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
              ),
              const SizedBox(width: 6),
              TextButton(
                onPressed: isToggling ? null : onToggleStatus,
                style: TextButton.styleFrom(
                  foregroundColor: dealer.isActive
                      ? (isDark
                            ? AppDarkColors.cancelledText
                            : AppColors.cancelledText)
                      : (isDark
                            ? AppDarkColors.completedText
                            : AppColors.completedText),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: isToggling
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(dealer.isActive ? 'Deactivate' : 'Activate'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
