import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import '../core/theme.dart';
import '../dashboard/dashboard_model.dart';
import '../dashboard/dashboard_view.dart';
import '../dashboard/dashboard_view_model.dart';
import '../report_activity/main/report_activity.dart';
import '../login_page/login_model.dart';
import '../settings/settings_model.dart';
import '../settings/settings_view.dart';
import '../services/notification_service.dart';
import '../Coordinator/coordinator_view.dart';
import '../Coordinator/coordinator_view_model.dart';
import '../today/today_view.dart';
import '../today/today_view_model.dart';

/// Backwards-compatible alias for navigation routing.
typedef HomePage = BottomNavigator;

/// Main navigation shell holding the pages and floating bottom navigation bar.
class BottomNavigator extends StatefulWidget {
  final int initialIndex;
  final bool isCoordinator;
  final UserModel? user;
  final TodayViewModel? todayViewModel;
  final CoordinatorViewModel? coordinatorViewModel;
  final DashboardViewModel? dashboardViewModel;

  const BottomNavigator({
    super.key,
    this.initialIndex = 0,
    bool? isCoordinator,
    this.user,
    this.todayViewModel,
    this.coordinatorViewModel,
    this.dashboardViewModel,
  }) : isCoordinator = isCoordinator ?? false;

  @override
  State<BottomNavigator> createState() => _BottomNavigatorState();
}

class _BottomNavigatorState extends State<BottomNavigator> {
  late int _selectedIndex;
  late final List<Widget> _pages;
  late final TodayViewModel _todayViewModel;
  late final CoordinatorViewModel _coordinatorViewModel;
  late final DashboardViewModel _dashboardViewModel;
  bool _isLocalTodayViewModel = false;
  bool _isLocalCoordinatorViewModel = false;
  bool _isLocalDashboardViewModel = false;

  bool get _isDealer => widget.user?.isDealer ?? false;

  @override
  void initState() {
    super.initState();
    if (widget.todayViewModel != null) {
      _todayViewModel = widget.todayViewModel!;
      _isLocalTodayViewModel = false;
    } else {
      _todayViewModel = TodayViewModel();
      _isLocalTodayViewModel = true;
    }

    if (widget.coordinatorViewModel != null) {
      _coordinatorViewModel = widget.coordinatorViewModel!;
      _isLocalCoordinatorViewModel = false;
    } else {
      _coordinatorViewModel =
          CoordinatorViewModel(todayViewModel: _todayViewModel);
      _isLocalCoordinatorViewModel = true;
    }

    if (widget.dashboardViewModel != null) {
      _dashboardViewModel = widget.dashboardViewModel!;
      _isLocalDashboardViewModel = false;
    } else {
      _dashboardViewModel = DashboardViewModel();
      _isLocalDashboardViewModel = true;
    }

    final profile = widget.user != null
        ? UserProfileData.fromUserModel(widget.user!)
        : null;
    final homeTab = widget.isCoordinator
        ? CoordinatorPage(
            viewModel: _coordinatorViewModel,
            isCompanyAdmin: widget.user?.isCompanyAdmin,
          )
        : TodayPage(
            viewModel: _todayViewModel,
            isDealer: _isDealer,
          );
    _pages = _isDealer
        ? [
            homeTab,
            SettingsPage(profile: profile),
          ]
        : [
            homeTab,
            DashboardPage(
              onBack: () => _onItemTapped(0),
              onCardTap: _onDashboardCardTapped,
              viewModel: _dashboardViewModel,
            ),
            const ReportActivity(),
            SettingsPage(profile: profile),
          ];
    _selectedIndex = widget.initialIndex.clamp(0, _pages.length - 1);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        NotificationService.checkAndNavigatePending(context);
      }
    });
  }

  @override
  void dispose() {
    if (_isLocalTodayViewModel) {
      _todayViewModel.dispose();
    }
    if (_isLocalCoordinatorViewModel) {
      _coordinatorViewModel.dispose();
    }
    if (_isLocalDashboardViewModel) {
      _dashboardViewModel.dispose();
    }
    super.dispose();
  }

  void _onDashboardCardTapped({
    required String status,
    required bool isPending,
    required DashboardPeriod period,
    DateTimeRange? customDateRange,
  }) {
    final range = period.toApiDateRange(customRange: customDateRange);
    if (widget.isCoordinator) {
      _coordinatorViewModel.applyDashboardFilter(
        status: status,
        dateFrom: range.dateFrom,
        dateTo: range.dateTo,
        isFollowUp: isPending ? '1' : null,
      );
    } else {
      _todayViewModel.applyFilters(
        status: status,
        dateFrom: range.dateFrom,
        dateTo: range.dateTo,
        isFollowUp: isPending ? '1' : null,
        limit: '20',
      );
    }
    setState(() {
      _selectedIndex = 0;
    });
  }

  void _onItemTapped(int index) {
    if (index == 0) {
      if (widget.isCoordinator) {
        _coordinatorViewModel.fetchBookings();
      } else {
        _todayViewModel.fetchBookings();
      }
    } else if (!_isDealer && index == 1) {
      _dashboardViewModel.fetchDashboard();
    }
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentBgColor = Theme.of(context).scaffoldBackgroundColor;

    return Scaffold(
      backgroundColor: currentBgColor,
      extendBody: true,
      body: Stack(
        children: [
          IndexedStack(index: _selectedIndex, children: _pages),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: FloatingBottomBar(
              selectedIndex: _selectedIndex,
              onTap: _onItemTapped,
              isDealer: _isDealer,
            ),
          ),
        ],
      ),
    );
  }
}

/// Floating pill bottom navigation bar widget with WhatsApp-style draggable scrubbing.
/// You can drag/slide the active pill across the bar, and when released, whichever page
/// it lands on loads.
class FloatingBottomBar extends StatefulWidget {
  final int selectedIndex;
  final ValueChanged<int> onTap;
  final Color? backgroundColor;
  final bool isDealer;

  const FloatingBottomBar({
    super.key,
    required this.selectedIndex,
    required this.onTap,
    this.backgroundColor,
    this.isDealer = false,
  });

  @override
  State<FloatingBottomBar> createState() => _FloatingBottomBarState();
}

class _FloatingBottomBarState extends State<FloatingBottomBar>
    with SingleTickerProviderStateMixin {
  int? _hoveredIndex;
  int? _pressedIndex;
  bool _isDragging = false;
  double _dragGrabOffset = 0.0;
  double _lastSlotWidth = 0.0;
  late final AnimationController _pillController;

  static const SpringDescription _tapSpring = SpringDescription(
    mass: 1.0,
    stiffness: 480.0,
    damping: 44.0, // Critically damped (~1.0): smooth settle, no overshoot
  );
  static const SpringDescription _flickSpring = SpringDescription(
    mass: 1.0,
    stiffness: 420.0,
    damping: 32.0, // Slightly underdamped (~0.78): physical bounce on flick
  );

  @override
  void initState() {
    super.initState();
    _pillController = AnimationController.unbounded(vsync: this);
  }

  @override
  void dispose() {
    _pillController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant FloatingBottomBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex &&
        !_isDragging &&
        _lastSlotWidth > 0) {
      final targetLeft = widget.selectedIndex * _lastSlotWidth + 4.0;
      _animatePillTo(targetLeft);
    }
  }

  void _animatePillTo(
    double targetLeft, {
    double velocity = 0.0,
    bool fromGesture = false,
  }) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _pillController.value = targetLeft;
      return;
    }
    final spring = fromGesture ? _flickSpring : _tapSpring;
    final initialVelocity = fromGesture
        ? velocity
        : (_pillController.isAnimating ? _pillController.velocity : 0.0);
    final sim = SpringSimulation(
      spring,
      _pillController.value,
      targetLeft,
      initialVelocity,
    );
    _pillController.animateWith(sim);
  }

  double _rubberBand(double overshoot, double dimension) {
    if (overshoot == 0 || dimension <= 0) return 0;
    const c = 0.28;
    return (overshoot * dimension * c) / (dimension + c * overshoot.abs());
  }

  List<({IconData icon, String label})> get _items => widget.isDealer
      ? const [
          (icon: Icons.calendar_today_outlined, label: 'Today'),
          (icon: Icons.settings, label: 'Settings'),
        ]
      : const [
          (icon: Icons.calendar_today_outlined, label: 'Today'),
          (icon: Icons.chat_bubble_outline_rounded, label: 'Dashboard'),
          (icon: Icons.bar_chart_rounded, label: 'Report'),
          (icon: Icons.settings, label: 'Settings'),
        ];

  int get _activeDisplayIndex => _isDragging
      ? (_hoveredIndex ?? widget.selectedIndex)
      : widget.selectedIndex;

  void _handleDragUpdate(Offset localPosition, double totalWidth) {
    if (totalWidth <= 0) return;
    final itemCount = _items.length;
    final slotWidth = totalWidth / itemCount;
    const minLeft = 4.0;
    final maxLeft = (totalWidth - slotWidth + 4.0).clamp(minLeft, totalWidth);

    final unclampedLeft = localPosition.dx - _dragGrabOffset;
    final double rubberBandedLeft;
    if (unclampedLeft < minLeft) {
      rubberBandedLeft = minLeft + _rubberBand(unclampedLeft - minLeft, slotWidth);
    } else if (unclampedLeft > maxLeft) {
      rubberBandedLeft = maxLeft + _rubberBand(unclampedLeft - maxLeft, slotWidth);
    } else {
      rubberBandedLeft = unclampedLeft;
    }

    // Track 1:1 directly on the controller without calling setState per move.
    _pillController.value = rubberBandedLeft;

    final pillCenter = rubberBandedLeft.clamp(minLeft, maxLeft) + (slotWidth - 8) / 2;
    final targetIndex = (pillCenter / slotWidth)
        .clamp(0.0, itemCount - 0.001)
        .floor();

    if (targetIndex != _hoveredIndex) {
      HapticFeedback.selectionClick();
      setState(() {
        _hoveredIndex = targetIndex;
      });
    }
  }

  void _handleDragEnd(double totalWidth, {double velocityX = 0.0}) {
    if (!_isDragging) return;
    final itemCount = _items.length;
    final slotWidth = totalWidth > 0 ? totalWidth / itemCount : _lastSlotWidth;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    int targetIndex = _hoveredIndex ?? widget.selectedIndex;
    if (!reduceMotion && slotWidth > 0 && velocityX.abs() > 150) {
      // Exponential momentum projection (Apple Designing Fluid Interfaces)
      const decel = 0.99;
      final projectedOffset = (velocityX / 1000.0) * decel / (1.0 - decel) * 0.14;
      final pillCenter = _pillController.value + (slotWidth - 8) / 2 + projectedOffset;
      targetIndex = (pillCenter / slotWidth)
          .clamp(0.0, itemCount - 0.001)
          .floor();
    }

    setState(() {
      _isDragging = false;
      _hoveredIndex = null;
    });

    if (slotWidth > 0) {
      final targetLeft = targetIndex * slotWidth + 4.0;
      _animatePillTo(
        targetLeft,
        velocity: reduceMotion ? 0.0 : velocityX,
        fromGesture: true,
      );
    }

    HapticFeedback.lightImpact();
    widget.onTap(targetIndex);
  }

  void _handleTapItem(int index) {
    HapticFeedback.lightImpact();
    widget.onTap(index);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final barBg = (isDark ? AppDarkColors.surfaceCard : AppColors.surfaceWhite)
        .withValues(alpha: reduceMotion ? 0.96 : (isDark ? 0.78 : 0.82));
    final barBorder = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.white.withValues(alpha: 0.65);
    final pillColor = isDark ? AppDarkColors.primaryRed : AppColors.primaryRed;
    final activePillDecoration = BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          pillColor.withValues(alpha: isDark ? 0.20 : 0.14),
          pillColor.withValues(alpha: isDark ? 0.08 : 0.06),
        ],
      ),
      border: Border.all(
        color: pillColor.withValues(alpha: isDark ? 0.30 : 0.22),
        width: 1.0,
      ),
      boxShadow: [
        BoxShadow(
          color: pillColor.withValues(alpha: isDark ? 0.12 : 0.06),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
    );

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
        child: Container(
          height: 68,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(34),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.09),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.15 : 0.04),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(34),
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: reduceMotion ? 0 : 20,
                sigmaY: reduceMotion ? 0 : 20,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: barBg,
                  borderRadius: BorderRadius.circular(34),
                  border: Border.all(color: barBorder, width: 1),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final items = _items;
                    final itemCount = items.length;
                    final totalWidth = constraints.maxWidth;
                    final slotWidth = totalWidth / itemCount;
                    final restingLeft = _activeDisplayIndex * slotWidth + 4.0;
                    if (_lastSlotWidth == 0.0 && slotWidth > 0) {
                      _pillController.value = restingLeft;
                    }
                    _lastSlotWidth = slotWidth;

                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onHorizontalDragStart: (details) {
                        _pillController.stop();
                        final liveLeft = _pillController.value;
                        final pillSpan = slotWidth - 8;
                        final touchInsidePill =
                            details.localPosition.dx >= liveLeft &&
                            details.localPosition.dx <= liveLeft + pillSpan;
                        _dragGrabOffset = touchInsidePill
                            ? (details.localPosition.dx - liveLeft)
                            : pillSpan / 2;
                        setState(() {
                          _isDragging = true;
                          _pressedIndex = null;
                          _hoveredIndex = widget.selectedIndex;
                        });
                        _handleDragUpdate(details.localPosition, totalWidth);
                      },
                      onHorizontalDragUpdate: (details) {
                        _handleDragUpdate(details.localPosition, totalWidth);
                      },
                      onHorizontalDragEnd: (details) => _handleDragEnd(
                        totalWidth,
                        velocityX: details.velocity.pixelsPerSecond.dx,
                      ),
                      onHorizontalDragCancel: () => _handleDragEnd(totalWidth),
                      onTapDown: (details) {
                        final index = (details.localPosition.dx / slotWidth)
                            .clamp(0.0, itemCount - 0.001)
                            .floor();
                        if (_pressedIndex != index) {
                          setState(() => _pressedIndex = index);
                        }
                      },
                      onTapCancel: () {
                        if (_pressedIndex != null) {
                          setState(() => _pressedIndex = null);
                        }
                      },
                      onTapUp: (details) {
                        if (_pressedIndex != null) {
                          setState(() => _pressedIndex = null);
                        }
                        final index = (details.localPosition.dx / slotWidth)
                            .clamp(0.0, itemCount - 0.001)
                            .floor();
                        _handleTapItem(index);
                      },
                      child: Stack(
                        children: [
                          // Sliding glass pill driven directly by spring/drag controller
                          AnimatedBuilder(
                            animation: _pillController,
                            builder: (context, child) {
                              return Positioned(
                                left: _pillController.value,
                                top: 4,
                                bottom: 4,
                                width: slotWidth - 8,
                                child: child!,
                              );
                            },
                            child: Container(decoration: activePillDecoration),
                          ),

                          // Items layer: Icon on top, Label underneath
                          Row(
                            children: [
                              for (var i = 0; i < items.length; i++)
                                Expanded(
                                  child: Center(
                                    child: _buildNavItem(
                                      index: i,
                                      icon: items[i].icon,
                                      label: items[i].label,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isSelected = _activeDisplayIndex == index;
    final isPressed = _pressedIndex == index && !reduceMotion;
    final selectedColor = isDark
        ? AppDarkColors.offWhite
        : AppDarkColors.darkGrey;
    final inactiveColor = isDark
        ? AppDarkColors.textSubtitle
        : AppColors.textSubtitle;

    return AnimatedScale(
      scale: isPressed ? 0.92 : 1.0,
      duration: reduceMotion
          ? Duration.zero
          : Duration(milliseconds: isPressed ? 80 : 180),
      curve: isPressed ? Curves.easeOut : Curves.easeOutCubic,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 21,
              color: isSelected ? selectedColor : inactiveColor,
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 180),
              style: TextStyle(
                fontFamily: 'Helvetica Neue',
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? selectedColor : inactiveColor,
                letterSpacing: -0.2,
              ),
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }
}
