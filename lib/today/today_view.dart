import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:task_chat/new_booking/view/add_booking_view.dart';
import '../core/theme.dart';
import 'today_model.dart';
import 'today_view_model.dart';
import 'widgets/chat_list_item_tile.dart';
import 'widgets/search_input_field.dart';
import 'widgets/today_filter_bottom_sheet.dart';
import 'widgets/today_skeleton_loading.dart';
import '../core/page_transition/slide_up_route.dart';
import '../core/widgets/fitmate_app_bar_title.dart';
import '../dealers/view/dealers_view.dart';
import '../customer_details/customer_details_model.dart';
import '../customer_details/customer_details_view.dart';
import '../services/new_lead_service.dart';
import '../update_status/status_update_result.dart';

class TodayPage extends StatefulWidget {
  final TodayViewModel? viewModel;
  final bool isDealer;

  const TodayPage({super.key, this.viewModel, this.isDealer = false});

  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> {
  late final TodayViewModel _viewModel;
  final TextEditingController _searchController = TextEditingController();

  final List<String> _statusOptions = const [
    'All',
    'New',
    'Scheduled',
    'Completed',
    'Cancelled',
  ];

  late final ScrollController _scrollController;
  bool _showScrollToTop = false;
  bool _isAppBarVisible = true;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _scrollController.addListener(_onScroll);
    NewLeadService.instance.addRefreshListener(_onNewLeadRefresh);
    _viewModel = widget.viewModel ?? TodayViewModel();
    _viewModel.fetchBookings();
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
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;

    final shouldShow = position.pixels > 250;
    if (shouldShow != _showScrollToTop) {
      setState(() {
        _showScrollToTop = shouldShow;
      });
    }

    // Hide app bar when scrolling up (finger drag up / list scrolls down)
    // and reveal when scrolling down towards top or at top.
    if (position.pixels <= 0) {
      if (!_isAppBarVisible) {
        setState(() {
          _isAppBarVisible = true;
        });
      }
    } else if (position.userScrollDirection == ScrollDirection.reverse &&
        position.pixels > 20) {
      if (_isAppBarVisible) {
        setState(() {
          _isAppBarVisible = false;
        });
      }
    } else if (position.userScrollDirection == ScrollDirection.forward) {
      if (!_isAppBarVisible) {
        setState(() {
          _isAppBarVisible = true;
        });
      }
    }

    // Only fetch next page when actively scrolling downwards
    if (position.userScrollDirection != ScrollDirection.reverse) return;
    if (position.pixels <= 0) return;

    final maxScroll = position.maxScrollExtent;
    final currentScroll = position.pixels;

    if (maxScroll - currentScroll <= 250 &&
        !_viewModel.isLoading &&
        !_viewModel.isLoadingMore &&
        _viewModel.hasMore &&
        _viewModel.displayChatItems.isNotEmpty) {
      _viewModel.loadNextPage();
    }
  }

  @override
  void dispose() {
    NewLeadService.instance.removeRefreshListener(_onNewLeadRefresh);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    if (widget.viewModel == null) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  void _openFilterBottomSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppDarkColors.surfaceCard : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => TodayFilterBottomSheet(
        selectedStatus: _viewModel.selectedStatusFilter,
        statusOptions: _statusOptions,
        selectedDateFrom: _viewModel.dateFrom,
        selectedDateTo: _viewModel.dateTo,
        onApply: (status) {
          _viewModel.setStatusFilter(status);
          if (_scrollController.hasClients) {
            _scrollController.jumpTo(0.0);
          }
        },
        onApplyAdvanced:
            ({
              required String status,
              String? districtId,
              String? dateFrom,
              String? dateTo,
              String? filterRole,
            }) {
              _viewModel.applyFilters(
                status: status,
                districtId: districtId,
                dateFrom: dateFrom,
                dateTo: dateTo,
                filterRole: filterRole,
                limit: '20',
              );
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

  Widget _buildActiveFilterChip({
    required String label,
    required VoidCallback onDeleted,
    required bool isDark,
  }) {
    final bg = isDark ? AppColors.whatsappGreen : AppColors.chipPendingBg;
    final fg = isDark ? Colors.white : AppColors.chipPendingText;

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
              fontFamily: 'Helvetica Neue',
              color: fg,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: onDeleted,
            child: Icon(Icons.close_rounded, size: 14, color: fg),
          ),
        ],
      ),
    );
  }

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    HapticFeedback.lightImpact();
    if (!_isAppBarVisible) {
      setState(() {
        _isAppBarVisible = true;
      });
    }
    _scrollController.animateTo(
      0.0,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  Widget _buildAppBar({
    required BuildContext context,
    required bool isDark,
    required Color scaffoldBg,
    required Color primaryTextColor,
    required Color iconBtnBg,
  }) {
    return AppBar(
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
          padding: const EdgeInsets.only(right: 16.0),
          child: Row(
            children: [
              if (!widget.isDealer) ...[
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const Key('today_dealer_button'),
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      Navigator.of(
                        context,
                        rootNavigator: true,
                      ).push(SlideUpRoute(page: const DealersView()));
                    },
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppDarkColors.primaryRed
                            : AppColors.primaryRed,
                        borderRadius: BorderRadius.circular(20),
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
                ),
                const SizedBox(width: 8),
              ],
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () async {
                    await Navigator.of(context, rootNavigator: true).push(
                      SlideUpRoute(
                        page: const AddBookingView(isCoordinator: true),
                      ),
                    );
                    if (mounted) {
                      _viewModel.fetchBookings();
                    }
                  },
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: iconBtnBg,
                      borderRadius: BorderRadius.circular(20),
                      border: isDark
                          ? Border.all(color: AppDarkColors.border, width: 1)
                          : null,
                    ),
                    child: Icon(
                      Icons.add_rounded,
                      color: primaryTextColor,
                      size: 22,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildScrollToTopButton(bool isDark) {
    final btnBg = isDark ? AppDarkColors.whatsappGreen : AppColors.primaryGreen;
    final iconColor = isDark ? AppDarkColors.offWhite : Colors.white;

    return AnimatedScale(
      key: const Key('today_scroll_to_top_button'),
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final primaryTextColor = isDark
        ? AppDarkColors.textPrimary
        : Colors.black87;
    final iconBtnBg = isDark
        ? AppDarkColors.surfaceGrey
        : const Color(0xFFF1F5F9);

    return Scaffold(
      backgroundColor: scaffoldBg,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top App Bar smoothly collapses when scrolling down the feed
                ClipRect(
                  child: AnimatedContainer(
                    key: const Key('today_animated_app_bar'),
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeInOut,
                    height: _isAppBarVisible ? 68.0 : 0.0,
                    child: OverflowBox(
                      minHeight: 0,
                      maxHeight: 68.0,
                      alignment: Alignment.bottomCenter,
                      child: _buildAppBar(
                        context: context,
                        isDark: isDark,
                        scaffoldBg: scaffoldBg,
                        primaryTextColor: primaryTextColor,
                        iconBtnBg: iconBtnBg,
                      ),
                    ),
                  ),
                ),
                // Search Input Field & Filter Option Row
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 6.0,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: SearchInputField(
                          controller: _searchController,
                          padding: EdgeInsets.zero,
                          onChanged: (val) {
                            _viewModel.setSearchQuery(val);
                            if (_scrollController.hasClients) {
                              _scrollController.animateTo(
                                0.0,
                                duration: const Duration(milliseconds: 200),
                                curve: Curves.easeOut,
                              );
                            }
                          },
                          onClear: () {
                            _viewModel.setSearchQuery('', immediate: true);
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
                        builder: (context, _) {
                          final hasActiveFilters = _viewModel.hasActiveFilters;
                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(24),
                              onTap: _openFilterBottomSheet,
                              child: Container(
                                width: 48,
                                height: 48,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: hasActiveFilters
                                      ? (isDark
                                            ? AppDarkColors.chipPendingBg
                                            : AppColors.chipPendingBg)
                                      : iconBtnBg,
                                  borderRadius: BorderRadius.circular(24),
                                  border: hasActiveFilters
                                      ? Border.all(
                                          color: isDark
                                              ? AppDarkColors.primaryGreen
                                              : AppColors.brandGreen,
                                          width: 1.5,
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
                                      color: hasActiveFilters
                                          ? (isDark
                                                ? AppDarkColors.primaryGreen
                                                : AppColors.brandGreen)
                                          : (isDark
                                                ? AppDarkColors.textSubtitle
                                                : AppColors.textSecondary),
                                    ),
                                    if (hasActiveFilters)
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
                          );
                        },
                      ),
                    ],
                  ),
                ),

                // Content Area (Active Filters, Chips Bar, and List) scoped with ListenableBuilder
                Expanded(
                  child: ListenableBuilder(
                    listenable: _viewModel,
                    builder: (context, _) {
                      final chatItems = _viewModel.displayChatItems;
                      final hasActiveFilters = _viewModel.hasActiveFilters;

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (hasActiveFilters)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                16.0,
                                4.0,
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
                                              isDark: isDark,
                                              onDeleted: () {
                                                _viewModel.setStatusFilter(
                                                  'All',
                                                );
                                              },
                                            ),
                                            const SizedBox(width: 8),
                                          ],
                                          if ((_viewModel.dateFrom != null &&
                                                  _viewModel
                                                      .dateFrom!
                                                      .isNotEmpty) ||
                                              (_viewModel.dateTo != null &&
                                                  _viewModel
                                                      .dateTo!
                                                      .isNotEmpty)) ...[
                                            _buildActiveFilterChip(
                                              label:
                                                  'Date: ${formatDateToDayMonthYear(_viewModel.dateFrom)} - ${formatDateToDayMonthYear(_viewModel.dateTo)}',
                                              isDark: isDark,
                                              onDeleted: () {
                                                _viewModel.setDateRange(
                                                  from: null,
                                                  to: null,
                                                );
                                              },
                                            ),
                                            const SizedBox(width: 8),
                                          ],
                                          if (_viewModel.districtId != null &&
                                              _viewModel
                                                  .districtId!
                                                  .isNotEmpty) ...[
                                            _buildActiveFilterChip(
                                              label:
                                                  'District: ${_viewModel.districtId}',
                                              isDark: isDark,
                                              onDeleted: () {
                                                _viewModel.setDistrictId(null);
                                              },
                                            ),
                                            const SizedBox(width: 8),
                                          ],
                                          if (_viewModel.filterRoleName !=
                                                  null &&
                                              _viewModel
                                                  .filterRoleName!
                                                  .isNotEmpty) ...[
                                            _buildActiveFilterChip(
                                              label:
                                                  'Role: ${_viewModel.filterRoleName}',
                                              isDark: isDark,
                                              onDeleted: () {
                                                _viewModel.setFilterRole(null);
                                              },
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

                          const SizedBox(height: 8),

                          // Leads / Task List with Pull-to-refresh
                          Expanded(
                            child: RefreshIndicator(
                              onRefresh: _viewModel.refreshBookings,
                              color: AppColors.primaryGreen,
                              child: _viewModel.isLoading && chatItems.isEmpty
                                  ? const TodaySkeletonLoading()
                                  : chatItems.isEmpty
                                  ? ListView(
                                      physics:
                                          const AlwaysScrollableScrollPhysics(),
                                      children: const [
                                        SizedBox(height: 120),
                                        Center(
                                          child: Text(
                                            'No tasks or leads found',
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
                                          chatItems.length +
                                          (_viewModel.isLoadingMore ? 1 : 0),
                                      separatorBuilder: (context, index) {
                                        if (index >= chatItems.length - 1 &&
                                            _viewModel.isLoadingMore) {
                                          return const SizedBox.shrink();
                                        }
                                        return Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16.0,
                                          ),
                                          child: Container(
                                            height: 1.0,
                                            color: isDark
                                                ? AppDarkColors.divider
                                                : const Color(0xFFE2E8F0),
                                          ),
                                        );
                                      },
                                      itemBuilder: (context, index) {
                                        if (index >= chatItems.length) {
                                          return const Padding(
                                            padding: EdgeInsets.symmetric(
                                              vertical: 20,
                                            ),
                                            child: Center(
                                              child: SizedBox(
                                                width: 22,
                                                height: 22,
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

                                        if (index >= 14 &&
                                            index >= chatItems.length - 2 &&
                                            !_viewModel.isLoading &&
                                            !_viewModel.isLoadingMore &&
                                            _viewModel.hasMore) {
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

                                        final item = chatItems[index];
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
                                                    mapLink: item['mapLink']
                                                        ?.toString(),
                                                  );

                                            final updatedStatus =
                                                await Navigator.of(
                                                  context,
                                                ).push(
                                                  SlideRightRoute(
                                                    page: CustomerDetailsPage(
                                                      customer: customer,
                                                      isDealer: widget.isDealer,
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
            // Floating pop-up scroll to top button
            Positioned(
              right: 18,
              bottom: 96,
              child: _buildScrollToTopButton(isDark),
            ),
          ],
        ),
      ),
    );
  }
}

/// Backward compatibility / MVVM alias for TodayPage.
typedef TodayView = TodayPage;
