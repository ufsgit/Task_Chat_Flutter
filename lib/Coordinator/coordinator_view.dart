import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:task_chat/new_booking/view/add_booking_view.dart';
import '../core/page_transition/slide_up_route.dart';
import '../core/theme.dart';
import '../core/widgets/fitmate_app_bar_title.dart';
import '../dealers/view/dealers_view.dart';
import '../settings/settings_model.dart';
import '../customer_details/customer_details_model.dart';
import '../customer_details/customer_details_view.dart';
import '../services/new_lead_service.dart';
import '../today/today_model.dart';
import '../update_status/status_update_result.dart';
import '../today/widgets/chat_list_item_tile.dart';
import '../today/widgets/search_input_field.dart';
import '../today/widgets/today_skeleton_loading.dart';
import 'coordinator_view_model.dart';
import 'widgets/super_admin_filter_bottom_sheet.dart';

/// Coordinator (formerly Super Admin) screen built with MVVM/MVVC architecture.
/// Displays filtered leads with assigned Branch Manager badges and status filtering.
class CoordinatorView extends StatefulWidget {
  final CoordinatorViewModel? viewModel;
  final bool? isCompanyAdmin;

  const CoordinatorView({super.key, this.viewModel, this.isCompanyAdmin});

  @override
  State<CoordinatorView> createState() => _CoordinatorViewState();
}

/// Backward compatibility alias for CoordinatorView.
typedef CoordinatorPage = CoordinatorView;

class _CoordinatorViewState extends State<CoordinatorView> {
  late final CoordinatorViewModel _viewModel;
  late final bool _internalViewModel;
  late final ScrollController _scrollController;
  bool _showScrollToTop = false;
  late bool _isCompanyAdmin;

  @override
  void initState() {
    super.initState();
    _isCompanyAdmin = widget.isCompanyAdmin ?? false;
    if (widget.isCompanyAdmin == null) {
      _loadCompanyAdminRole();
    }
    _scrollController = ScrollController();
    _scrollController.addListener(_onScroll);
    NewLeadService.instance.addRefreshListener(_onNewLeadRefresh);
    if (widget.viewModel != null) {
      _viewModel = widget.viewModel!;
      _internalViewModel = false;
    } else {
      _viewModel = CoordinatorViewModel();
      _internalViewModel = true;
    }
    _viewModel.fetchBookings();
  }

  Future<void> _loadCompanyAdminRole() async {
    final user = await UserProfileData.loadUser();
    if (mounted && user != null && user.isCompanyAdmin) {
      setState(() {
        _isCompanyAdmin = true;
      });
    }
  }

  void _onNewLeadRefresh() {
    if (mounted &&
        _scrollController.hasClients &&
        _scrollController.offset > 0) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  void _onScroll() {
    final position = _scrollController.position;

    final shouldShow = position.pixels > 250;
    if (shouldShow != _showScrollToTop) {
      setState(() {
        _showScrollToTop = shouldShow;
      });
    }

    if (position.userScrollDirection != ScrollDirection.reverse) return;
    if (position.pixels <= 0) return;

    final maxScroll = position.maxScrollExtent;
    final currentScroll = position.pixels;

    if (maxScroll - currentScroll <= 250 &&
        !_viewModel.isLoading &&
        !_viewModel.isLoadingMore &&
        _viewModel.hasMore) {
      _viewModel.loadNextPage();
    }
  }

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    HapticFeedback.lightImpact();
    _scrollController.animateTo(
      0.0,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    NewLeadService.instance.removeRefreshListener(_onNewLeadRefresh);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    if (_internalViewModel) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  void _openFilterBottomSheet() {
    _viewModel.fetchBranchHeads();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => CoordinatorFilterBottomSheet(
        selectedStatus: _viewModel.selectedStatusFilter,
        selectedBranchManager: _viewModel.selectedManagerFilter,
        statusOptions: _viewModel.statusOptions,
        branchManagerOptions: _viewModel.branchManagerOptions,
        onApply: (status, branchManager) {
          _viewModel.applyFilters(status, branchManager);
          if (_scrollController.hasClients) {
            _scrollController.jumpTo(0.0);
          }
        },
        onReset: () {
          _viewModel.resetFilters();
          if (_scrollController.hasClients) {
            _scrollController.jumpTo(0.0);
          }
        },
      ),
    );
  }

  Widget _buildScrollToTopButton(bool isDark) {
    final btnBg = isDark ? AppDarkColors.whatsappGreen : AppColors.primaryGreen;
    final iconColor = isDark ? AppDarkColors.offWhite : Colors.white;

    return AnimatedScale(
      key: const Key('coordinator_scroll_to_top_button'),
      scale: _showScrollToTop ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutBack,
      child: AnimatedOpacity(
        opacity: _showScrollToTop ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 200),
        child: IgnorePointer(
          ignoring: !_showScrollToTop,
          child: Tooltip(
            message: 'Scroll to top',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: _scrollToTop,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: btnBg,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.22),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.arrow_upward_rounded,
                    color: iconColor,
                    size: 22,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActiveFilterChip({
    required String label,
    required VoidCallback onDeleted,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppDarkColors.chipPendingBg : AppColors.chipPendingBg;
    final fg = isDark ? AppDarkColors.chipPendingText : AppColors.chipPendingText;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: onDeleted,
            child: Icon(
              Icons.close_rounded,
              size: 14,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;

    return Stack(
      children: [
        Scaffold(
          backgroundColor: scaffoldBg,
          appBar: AppBar(
            backgroundColor: scaffoldBg,
            elevation: 0,
            scrolledUnderElevation: 0,
            titleSpacing: 20,
            toolbarHeight: 68,
            title: const FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: FitmateAppBarTitle(),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 18.0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isCompanyAdmin) ...[
                      GestureDetector(
                        key: const Key('company_admin_dealer_button'),
                        onTap: () {
                          Navigator.of(context, rootNavigator: true).push(
                            SlideUpRoute(page: const DealersView()),
                          );
                        },
                        child: Container(
                          height: 38,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(100),
                            color: isDark
                                ? AppDarkColors.primaryRed
                                : AppColors.primaryRed,
                          ),
                          child: const Text(
                            'Dealer',
                            style: TextStyle(
                              fontFamily: 'Helvetica Neue',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    GestureDetector(
                      onTap: () async {
                        await Navigator.of(context).push(
                          SlideUpRoute(
                            page: const AddBookingView(isCoordinator: true),
                          ),
                        );
                        if (mounted) {
                          _viewModel.fetchBookings();
                        }
                      },
                      child: Container(
                        width: 38,
                        height: 38,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(100),
                          color: AppColors.surfaceGrey,
                        ),
                        child: const Icon(
                          Icons.add,
                          color: Colors.black87,
                          size: 22,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                // Search Input Field & Filter Option Row (Not rebuilt on list updates)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 6.0,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: SearchInputField(
                          controller: _viewModel.searchController,
                          padding: EdgeInsets.zero,
                          onChanged: (val) {
                            _viewModel.onSearchChanged(val);
                            if (_scrollController.hasClients) {
                              _scrollController.animateTo(
                                0.0,
                                duration: const Duration(milliseconds: 200),
                                curve: Curves.easeOut,
                              );
                            }
                          },
                          onClear: () {
                            _viewModel.clearSearch();
                            if (_scrollController.hasClients) {
                              _scrollController.animateTo(
                                0.0,
                                duration: const Duration(milliseconds: 200),
                                curve: Curves.easeOut,
                              );
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      ListenableBuilder(
                        listenable: _viewModel,
                        builder: (context, _) => Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(24),
                            onTap: _openFilterBottomSheet,
                            child: Container(
                              width: 48,
                              height: 48,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _viewModel.hasActiveFilters
                                    ? (isDark
                                          ? AppDarkColors.chipPendingBg
                                          : AppColors.chipPendingBg)
                                    : (isDark
                                          ? AppDarkColors.surfaceCard
                                          : AppColors.surfaceGrey),
                                borderRadius: BorderRadius.circular(24),
                                border: _viewModel.hasActiveFilters
                                    ? Border.all(
                                        color: (isDark
                                                ? AppDarkColors.primaryRed
                                                : AppColors.primaryRed)
                                            .withValues(
                                              alpha: isDark ? 0.40 : 0.30,
                                            ),
                                        width: 1.2,
                                      )
                                    : (isDark
                                          ? Border.all(
                                              color: AppDarkColors.border,
                                              width: 1,
                                            )
                                          : null),
                              ),
                              child: Stack(
                                clipBehavior: Clip.none,
                                alignment: Alignment.center,
                                children: [
                                  Icon(
                                    Icons.tune_rounded,
                                    size: 22,
                                    color: _viewModel.hasActiveFilters
                                        ? AppColors.brandGreen
                                        : AppColors.textSecondary,
                                  ),
                                  if (_viewModel.hasActiveFilters)
                                    Positioned(
                                      top: 2,
                                      right: 2,
                                      child: Container(
                                        width: 7,
                                        height: 7,
                                        decoration: const BoxDecoration(
                                          color: AppColors.brandGreen,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Scoped Content Area (Filter badges, tabs, list)
                Expanded(
                  child: ListenableBuilder(
                    listenable: _viewModel,
                    builder: (context, _) {
                      final filtered = _viewModel.filteredChatItems;

                      return Column(
                        children: [
                          // Active Filter Badges
                          if (_viewModel.hasActiveFilters)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                16.0,
                                0,
                                16.0,
                                6.0,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: Row(
                                        children: [
                                          if (_viewModel.selectedStatusFilter !=
                                              'All') ...[
                                            _buildActiveFilterChip(
                                              label:
                                                  'Status: ${_viewModel.selectedStatusFilter}',
                                              onDeleted: () =>
                                                  _viewModel.setStatusFilter('All'),
                                            ),
                                            const SizedBox(width: 8),
                                          ],
                                          if (_viewModel.selectedManagerFilter !=
                                              'All') ...[
                                            _buildActiveFilterChip(
                                              label:
                                                  'Manager: ${_viewModel.selectedManagerFilter}',
                                              onDeleted: () =>
                                                  _viewModel.setManagerFilter('All'),
                                            ),
                                            const SizedBox(width: 8),
                                          ],
                                          if ((_viewModel.dateFrom != null &&
                                                  _viewModel
                                                      .dateFrom!.isNotEmpty) ||
                                              (_viewModel.dateTo != null &&
                                                  _viewModel
                                                      .dateTo!.isNotEmpty)) ...[
                                            _buildActiveFilterChip(
                                              label:
                                                  'Date: ${formatDateToDayMonthYear(_viewModel.dateFrom)} - ${formatDateToDayMonthYear(_viewModel.dateTo)}',
                                              onDeleted: () =>
                                                  _viewModel.clearDateRange(),
                                            ),
                                            const SizedBox(width: 8),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  GestureDetector(
                                    onTap: () => _viewModel.resetFilters(),
                                    child: const Text(
                                      'Clear all',
                                      style: TextStyle(
                                        color: AppColors.brandGreen,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          // Lead Chat Items List with extra 'Branch Manager' badge & Pull-to-refresh
                          Expanded(
                            child: RefreshIndicator(
                              onRefresh: _viewModel.fetchBookings,
                              color: AppColors.primaryGreen,
                              child: _viewModel.isLoading && filtered.isEmpty
                                  ? const TodaySkeletonLoading()
                                  : filtered.isEmpty
                                  ? ListView(
                                      physics:
                                          const AlwaysScrollableScrollPhysics(),
                                      children: const [
                                        SizedBox(height: 120),
                                        Center(
                                          child: Text(
                                            'No tasks found',
                                            style: TextStyle(
                                              color: AppColors.textSubtitle,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                      ],
                                    )
                                  : ListView.separated(
                                      controller: _scrollController,
                                      scrollCacheExtent:
                                          const ScrollCacheExtent.pixels(600),
                                      physics: const BouncingScrollPhysics(
                                        parent: AlwaysScrollableScrollPhysics(),
                                      ),
                                      padding: const EdgeInsets.only(
                                        bottom: 100,
                                      ),
                                      itemCount:
                                          filtered.length +
                                          (_viewModel.isLoadingMore ? 1 : 0),
                                      separatorBuilder: (context, index) =>
                                          const Divider(
                                            height: 1,
                                            thickness: 1,
                                            color: AppColors.divider,
                                            indent: 78,
                                          ),
                                      itemBuilder: (context, index) {
                                        if (index == filtered.length) {
                                          return const Padding(
                                            padding: EdgeInsets.symmetric(
                                              vertical: 20,
                                            ),
                                            child: Center(
                                              child: SizedBox(
                                                width: 24,
                                                height: 24,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: AppColors
                                                          .primaryGreen,
                                                    ),
                                              ),
                                            ),
                                          );
                                        }

                                        if (filtered.length >= 10 &&
                                            index >= filtered.length - 2 &&
                                            !_viewModel.isLoading &&
                                            !_viewModel.isLoadingMore &&
                                            _viewModel.hasMore &&
                                            _scrollController.hasClients &&
                                            _scrollController
                                                    .position
                                                    .userScrollDirection ==
                                                ScrollDirection.reverse) {
                                          WidgetsBinding.instance
                                              .addPostFrameCallback((_) {
                                                if (mounted &&
                                                    !_viewModel.isLoading &&
                                                    !_viewModel.isLoadingMore &&
                                                    _viewModel.hasMore) {
                                                  _viewModel.loadNextPage();
                                                }
                                              });
                                        }

                                        final item = filtered[index];
                                        return ChatListItemTile(
                                          title: item['title'] ?? '',
                                          avatarLetter:
                                              item['avatarLetter'] ?? '',
                                          avatarBgColor:
                                              item['avatarBgColor'] ??
                                              AppColors.surfaceGrey,
                                          avatarTextColor:
                                              item['avatarTextColor'] ??
                                              AppColors.textSecondary,
                                          avatarBorderColor:
                                              item['avatarBorderColor'],
                                          hasVerifiedBadge:
                                              item['hasVerifiedBadge'] ?? false,
                                          date: formatDateToDayMonthYear(
                                            item['date']?.toString() ?? '',
                                          ),
                                          tagText: item['tagText'] ?? '',
                                          tagBgColor:
                                              item['tagBgColor'] ??
                                              AppColors.completedBg,
                                          tagTextColor:
                                              item['tagTextColor'] ??
                                              AppColors.completedText,
                                          location: item['location'] ?? '',
                                          extraBadgeText:
                                              item['branchManager'] ??
                                              item['role'] ??
                                              'Branch Manager',
                                          extraBadgeBgColor:
                                              AppColors.cancelledBg,
                                          extraBadgeTextColor: Colors.black,
                                          onTap: () async {
                                            final booking =
                                                item['booking']
                                                    as BookingModel?;
                                            final customer = booking != null
                                                ? CustomerDetailsData(
                                                    id: booking.id.toString(),
                                                    name: booking.name,
                                                    inquiry:
                                                        booking.inquiry ?? '',
                                                    status:
                                                        booking
                                                            .status
                                                            .isNotEmpty
                                                        ? '${booking.status[0].toUpperCase()}${booking.status.substring(1).toLowerCase()}'
                                                        : 'New',
                                                    phoneNumber: booking.mobile,
                                                    addressLine1:
                                                        booking.address,
                                                    addressLine2:
                                                        [
                                                              booking.areaName,
                                                              booking
                                                                  .districtName,
                                                              booking.stateName,
                                                            ]
                                                            .where(
                                                              (s) =>
                                                                  s.isNotEmpty,
                                                            )
                                                            .join(', '),
                                                    notes: booking.notes,
                                                    staffNotes:
                                                        booking.staffNotes,
                                                    documents:
                                                        booking.documents,
                                                    hasBeenScheduled:
                                                        booking.status
                                                                .toLowerCase() ==
                                                            'scheduled' ||
                                                        booking.status
                                                                .toLowerCase() ==
                                                            'completed',
                                                    branchHeadId:
                                                        booking.branchHeadId,
                                                    branchHeadName:
                                                        booking
                                                            .branchHeadName ??
                                                        item['branchManager']
                                                            ?.toString(),
                                                    scheduleDate:
                                                        booking.scheduleDate,
                                                    statusColorCode:
                                                        booking.statusColorCode,
                                                        mapLink: booking.mapLink,
                                                  )
                                                : CustomerDetailsData.fromChatInfo(
                                                    name:
                                                        item['title']
                                                            ?.toString() ??
                                                        'Customer',
                                                    location: item['location']
                                                        ?.toString(),
                                                    tagText: item['tagText']
                                                        ?.toString(),
                                                    id: item['id']?.toString(),
                                                    scheduleDate:
                                                        item['scheduleDate']
                                                            ?.toString() ??
                                                        item['date']
                                                            ?.toString(),
                                                    phoneNumber:
                                                        item['mobile']
                                                            ?.toString() ??
                                                        item['phoneNumber']
                                                            ?.toString(),
                                                    notes: item['notes']
                                                        ?.toString(),
                                                    documents:
                                                        item['documents']
                                                            is List
                                                        ? (item['documents']
                                                                  as List)
                                                              .map(
                                                                (e) => e
                                                                    .toString(),
                                                              )
                                                              .toList()
                                                        : null,
                                                    branchHeadId:
                                                        item['branchHeadId']
                                                            is int
                                                        ? item['branchHeadId']
                                                              as int
                                                        : null,
                                                    branchHeadName:
                                                        item['branchManager']
                                                            ?.toString() ??
                                                        item['branchHeadName']
                                                            ?.toString(),
                                                        mapLink: item['mapLink']?.toString(),
                                                  );
                                            final updatedStatus =
                                                await Navigator.of(
                                                  context,
                                                ).push(
                                                  SlideRightRoute(
                                                    page: CustomerDetailsPage(
                                                      customer: customer,
                                                      isCoordinator: true,
                                                    ),
                                                  ),
                                                );
                                            if (mounted) {
                                              if (updatedStatus
                                                  is StatusUpdateResult) {
                                                _viewModel.updateStatus(
                                                  item['title'] ?? '',
                                                  updatedStatus.status,
                                                  newDate: updatedStatus
                                                      .scheduleDate,
                                                );
                                              } else if (updatedStatus
                                                  is String) {
                                                if (updatedStatus !=
                                                    'DELETED') {
                                                  _viewModel.updateStatus(
                                                    item['title'] ?? '',
                                                    updatedStatus,
                                                  );
                                                }
                                              }
                                              _viewModel.fetchBookings();
                                            }
                                          },
                                        );
                                      },
                                    ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        // Floating pop-up scroll to top button
        Positioned(
          right: 18,
          bottom: 96,
          child: _buildScrollToTopButton(isDark),
        ),
      ],
    );
  }
}