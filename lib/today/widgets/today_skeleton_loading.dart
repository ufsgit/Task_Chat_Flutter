import 'package:flutter/material.dart';
import '../../core/theme.dart';

/// Skeleton loading placeholder matching the ChatListItemTile layout.
class TodaySkeletonLoading extends StatefulWidget {
  final int itemCount;

  const TodaySkeletonLoading({super.key, this.itemCount = 6});

  @override
  State<TodaySkeletonLoading> createState() => _TodaySkeletonLoadingState();
}

class _TodaySkeletonLoadingState extends State<TodaySkeletonLoading>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _buildBox({
    required double width,
    required double height,
    double borderRadius = 6,
    BoxShape shape = BoxShape.rectangle,
    required Color color,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        shape: shape,
        borderRadius:
            shape == BoxShape.circle ? null : BorderRadius.circular(borderRadius),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor =
        isDark ? const Color(0xFF232830) : const Color(0xFFE2E8F0);
    final highlightColor =
        isDark ? const Color(0xFF343B46) : const Color(0xFFF8FAFC);
    final dividerColor =
        isDark ? AppDarkColors.divider : const Color(0xFFE2E8F0);

    final skeletonList = ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: widget.itemCount,
      separatorBuilder: (context, index) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Container(
          height: 1.0,
          color: dividerColor,
        ),
      ),
      itemBuilder: (context, index) {
        final titleWidth = (index % 3 == 0)
            ? 130.0
            : (index % 3 == 1)
                ? 100.0
                : 115.0;
        final locationWidth = (index % 2 == 0) ? 90.0 : 120.0;

        return Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Circular Avatar Skeleton
              _buildBox(
                width: 44,
                height: 44,
                shape: BoxShape.circle,
                color: baseColor,
              ),
              const SizedBox(width: 14),

              // Middle Content Skeleton
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Top row: Title + Date
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildBox(
                          width: titleWidth,
                          height: 15,
                          color: baseColor,
                        ),
                        _buildBox(
                          width: 55,
                          height: 12,
                          color: baseColor,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Bottom row: Tag + Location
                    Row(
                      children: [
                        _buildBox(
                          width: 65,
                          height: 18,
                          borderRadius: 10,
                          color: baseColor,
                        ),
                        const SizedBox(width: 8),
                        _buildBox(
                          width: locationWidth,
                          height: 13,
                          color: baseColor,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );

    if (MediaQuery.disableAnimationsOf(context)) {
      return skeletonList;
    }

    return AnimatedBuilder(
      animation: _controller,
      child: skeletonList,
      builder: (context, child) {
        final t = _controller.value;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(0, -1.5 + 3.0 * t),
            end: Alignment(0, -0.5 + 3.0 * t),
            colors: [baseColor, highlightColor, baseColor],
            stops: const [0.0, 0.5, 1.0],
          ).createShader(bounds),
          child: child,
        );
      },
    );
  }
}
