import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../core/widgets/apple_press_scale.dart';
import '../../core/widgets/user_circle_avatar.dart';
import '../../login_page/token_storage.dart';

/// Reusable list tile widget for rendering a redesigned lead or task item.
/// Decoupled from data models and styling logic.
class ChatListItemTile extends StatelessWidget {
  final String title;
  final String avatarLetter;
  final Color avatarBgColor;
  final Color avatarTextColor;
  final Color? avatarBorderColor;
  final bool hasVerifiedBadge;
  final String date;
  final String tagText;
  final Color tagBgColor;
  final Color tagTextColor;
  final String location;
  final String? extraBadgeText;
  final Color? extraBadgeBgColor;
  final Color? extraBadgeTextColor;
  final VoidCallback? onTap;

  const ChatListItemTile({
    super.key,
    required this.title,
    this.avatarLetter = '',
    this.avatarBgColor = AppColors.surfaceGrey,
    this.avatarTextColor = AppColors.textSecondary,
    this.avatarBorderColor,
    this.hasVerifiedBadge = false,
    required this.date,
    required this.tagText,
    this.tagBgColor = AppColors.completedBg,
    this.tagTextColor = AppColors.completedText,
    required this.location,
    this.extraBadgeText,
    this.extraBadgeBgColor,
    this.extraBadgeTextColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryTextColor = isDark
        ? AppDarkColors.textPrimary
        : AppColors.textPrimary;
    final subtextColor = isDark
        ? AppDarkColors.textSubtitle
        : AppColors.textSubtitle;

    return RepaintBoundary(
      child: ApplePressScale(
        enabled: onTap != null,
        pressedScale: 0.985,
        child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          highlightColor: Colors.transparent,
          splashColor: Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 12.0,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Avatar
                _buildAvatar(isDark),
                const SizedBox(width: 14),

                // Middle: Title + Date (Row) and Tag + Location (Row)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Top Row: Title + Date
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Helvetica Neue',
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: primaryTextColor,
                                letterSpacing: -0.1,
                              ),
                            ),
                          ),
                          if (date.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Text(
                              date,
                              style: TextStyle(
                                fontFamily: 'Helvetica Neue',
                                fontSize: 12,
                                fontWeight: FontWeight.w400,
                                color: subtextColor,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 5),

                      // Bottom Row: Tag + Location
                      Row(
                        children: [
                          // Tag pill
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? (tagText.toLowerCase() == 'completed'
                                        ? AppDarkColors.completedBg
                                        : (tagText.toLowerCase() == 'cancelled'
                                              ? AppDarkColors.cancelledBg
                                              : (tagText.toLowerCase() == 'new'
                                                    ? AppDarkColors.newBg
                                                    : AppDarkColors
                                                          .surfaceSecondary)))
                                  : tagBgColor,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              tagText,
                              style: TextStyle(
                                fontFamily: 'Helvetica Neue',
                                color: isDark
                                    ? (tagText.toLowerCase() == 'completed'
                                          ? AppDarkColors.completedText
                                          : (tagText.toLowerCase() ==
                                                    'cancelled'
                                                ? AppDarkColors.cancelledText
                                                : (tagText.toLowerCase() ==
                                                          'new'
                                                      ? AppDarkColors.newText
                                                      : AppDarkColors
                                                            .textPrimary)))
                                    : tagTextColor,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),

                          // Location pin icon
                          Icon(
                            Icons.location_on_outlined,
                            size: 14,
                            color: subtextColor,
                          ),
                          const SizedBox(width: 3),

                          // Location name
                          Expanded(
                            child: Text(
                              location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Helvetica Neue',
                                fontSize: 13,
                                fontWeight: FontWeight.w400,
                                color: subtextColor,
                              ),
                            ),
                          ),

                          // Optional extra badge (e.g. 'Branch Manager' for Super Admin)
                          if (extraBadgeText != null &&
                              extraBadgeText!.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            SizedBox(
                              width: (MediaQuery.sizeOf(context).width * 0.28)
                                  .clamp(90.0, 150.0),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2.5,
                                ),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color:
                                      extraBadgeBgColor ??
                                      const Color(0xFFDCFCE7),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: _FlashingChipText(
                                  text: extraBadgeText!,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color:
                                        extraBadgeTextColor ??
                                        AppColors.primaryGreen,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildAvatar(bool isDark) {
    final colors = getAvatarColorsForStatus(
      tagText.isNotEmpty ? tagText : title,
      isDark: isDark,
    );
    final bg =
        (avatarBgColor != AppColors.surfaceGrey &&
            avatarBgColor != Colors.transparent)
        ? avatarBgColor
        : colors.background;
    final fg = (avatarTextColor != AppColors.textSecondary)
        ? avatarTextColor
        : colors.icon;

    return UserCircleAvatar(
      size: 48,
      backgroundColor: bg,
      iconColor: fg,
      status: tagText,
      name: title.isNotEmpty ? title : avatarLetter,
    );
  }
}

/// Shared clock so all 2-part chips flash between branch head and district in sync.
class _ChipFlashSyncClock {
  static final ValueNotifier<int> phase = ValueNotifier<int>(0);
  static Timer? _timer;
  static int _subscribers = 0;

  static void attach() {
    if (TokenStorage.isTestEnvironment) return;
    _subscribers++;
    _timer ??= Timer.periodic(const Duration(milliseconds: 1800), (_) {
      phase.value = (phase.value + 1) % 2;
    });
  }

  static void detach() {
    if (_subscribers <= 0) return;
    _subscribers--;
    if (_subscribers == 0) {
      _timer?.cancel();
      _timer = null;
      phase.value = 0;
    }
  }
}

/// Flashes between two parts (branch head name and district name) in sync.
class _FlashingChipText extends StatefulWidget {
  final String text;
  final TextStyle style;

  const _FlashingChipText({required this.text, required this.style});

  @override
  State<_FlashingChipText> createState() => _FlashingChipTextState();
}

class _FlashingChipTextState extends State<_FlashingChipText> {
  static const List<String> _separators = [' - ', ' – ', ' — ', ' / ', ' | ', ', '];
  bool _attached = false;

  (String, String?) _splitParts(String raw) {
    final trimmed = raw.trim();
    for (final sep in _separators) {
      final idx = trimmed.indexOf(sep);
      if (idx > 0) {
        final first = trimmed.substring(0, idx).trim();
        final second = trimmed.substring(idx + sep.length).trim();
        if (first.isNotEmpty && second.isNotEmpty) {
          return (first, second);
        }
      }
    }
    return (trimmed, null);
  }

  void _ensureAttached() {
    if (!_attached && !TokenStorage.isTestEnvironment) {
      _attached = true;
      _ChipFlashSyncClock.attach();
    }
  }

  void _ensureDetached() {
    if (_attached) {
      _attached = false;
      _ChipFlashSyncClock.detach();
    }
  }

  @override
  void dispose() {
    _ensureDetached();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = DefaultTextStyle.of(
      context,
    ).style.merge(widget.style);
    final (branchHead, district) = _splitParts(widget.text);

    if (district == null) {
      _ensureDetached();
      return Text(
        branchHead,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: effectiveStyle,
      );
    }

    _ensureAttached();

    return ValueListenableBuilder<int>(
      valueListenable: _ChipFlashSyncClock.phase,
      builder: (context, phase, _) {
        final displayText = phase == 0 ? branchHead : district;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          transitionBuilder: (child, animation) =>
              FadeTransition(opacity: animation, child: child),
          child: Text(
            displayText,
            key: ValueKey<String>('$phase:$displayText'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: effectiveStyle,
          ),
        );
      },
    );
  }
}
