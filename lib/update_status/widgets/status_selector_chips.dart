import 'package:flutter/material.dart';
import '../../core/status_color_service.dart';
import '../../core/theme.dart';
import '../models/status_chip_model.dart';
import 'status_chips_skeleton.dart';

/// Reusable status chip selector for backend-driven status options.
/// Uses the established color scheme (Green for Completed, Amber for Scheduled,
/// Red for Cancelled, Blue for New) with skeleton shimmer loading support.
class StatusSelectorChips extends StatelessWidget {
  final String selectedStatus;
  final ValueChanged<String> onStatusSelected;
  final List<StatusChipModel>? chips;
  final List<String>? options;
  final bool isLoading;
  final bool hasError;

  const StatusSelectorChips({
    super.key,
    required this.selectedStatus,
    required this.onStatusSelected,
    this.chips,
    this.options,
    this.isLoading = false,
    this.hasError = false,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const StatusChipsSkeleton(count: 3);
    }

    // Extract chip list either from StatusChipModel or string options
    final List<_ChipData> displayList = [];
    if (chips != null && chips!.isNotEmpty) {
      for (final chip in chips!) {
        displayList.add(
          _ChipData(
            label: chip.label,
            code: chip.code,
            colorHex: chip.colorCode,
          ),
        );
      }
    } else if (options != null && options!.isNotEmpty) {
      for (final opt in options!) {
        displayList.add(_ChipData(label: opt, code: opt));
      }
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (displayList.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? AppDarkColors.surfaceCard : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark ? AppDarkColors.border : const Color(0xFFE2E8F0),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.info_outline_rounded,
              size: 18,
              color: isDark
                  ? AppDarkColors.textSubtitle
                  : const Color(0xFF64748B),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'No status available from server',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? AppDarkColors.textSubtitle
                      : const Color(0xFF64748B),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final screenWidth = MediaQuery.sizeOf(context).width;
    final availableWidth = (screenWidth - 32.0).clamp(200.0, double.infinity);
    final isScrollable = displayList.length > 3;
    final double visibleSlots = isScrollable
        ? 3.5
        : displayList.length.toDouble();
    const horizontalGap = 8.0;
    final chipWidth =
        ((availableWidth - (visibleSlots * horizontalGap)) / visibleSlots)
            .clamp(72.0, double.infinity);

    final chipWidgets = displayList.map((item) {
      final isSelected =
          selectedStatus.toLowerCase().trim() ==
              item.label.toLowerCase().trim() ||
          selectedStatus.toLowerCase().trim() == item.code.toLowerCase().trim();

      final unselectedBg = isDark ? AppDarkColors.surfaceCard : Colors.white;
      final unselectedBorder = isDark
          ? AppDarkColors.border
          : const Color(0xFFCBD5E1);

      final apiColor =
          StatusColorService.parseHexColor(item.colorHex) ??
          StatusColorService.getColor(item.label);

      final bgColor = isSelected ? apiColor : unselectedBg;
      final isBright = apiColor.computeLuminance() > 0.65;
      final textColor = isSelected
          ? (isBright ? const Color(0xFF0F172A) : Colors.white)
          : apiColor;
      final borderColor = isSelected ? apiColor : unselectedBorder;

      final chip = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4.0),
        child: GestureDetector(
          onTap: () => onStatusSelected(item.label),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderColor, width: 1.0),
            ),
            child: Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ),
        ),
      );

      if (isScrollable) {
        return SizedBox(width: chipWidth + horizontalGap, child: chip);
      }
      return Expanded(child: chip);
    }).toList();

    final Widget chipsRow = isScrollable
        ? SingleChildScrollView(
            key: const Key('status_chips_horizontal_scroll'),
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(children: chipWidgets),
          )
        : Row(children: chipWidgets);

    if (!hasError) {
      return chipsRow;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        chipsRow,
        const SizedBox(height: 8),
        Container(
          key: const Key('status_section_error_underline'),
          height: 1.5,
          width: double.infinity,
          color: const Color(0xFFEF4444),
        ),
        const SizedBox(height: 4),
        const Text(
          'Select status',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: Color(0xFFEF4444),
          ),
        ),
      ],
    );
  }
}

class _ChipData {
  final String label;
  final String code;
  final String? colorHex;

  const _ChipData({required this.label, required this.code, this.colorHex});
}
