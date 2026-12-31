import 'package:flutter/material.dart';
import '../../core/theme.dart';

/// Reusable Branch Manager dropdown selection card for Super Admin.
class BranchManagerFieldCard extends StatefulWidget {
  final String selectedManager;
  final ValueChanged<String> onManagerChanged;
  final List<String>? managers;
  final bool isLoading;
  final bool hasMore;
  final bool isLoadingMore;
  final VoidCallback? onLoadMore;
  final ValueChanged<String>? onSearchChanged;
  final EdgeInsetsGeometry? padding;

  const BranchManagerFieldCard({
    super.key,
    required this.selectedManager,
    required this.onManagerChanged,
    this.managers,
    this.isLoading = false,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.onLoadMore,
    this.onSearchChanged,
    this.padding,
  });

  @override
  State<BranchManagerFieldCard> createState() => _BranchManagerFieldCardState();
}

class _MenuData {
  final List<String> managers;
  final bool isLoading;
  final bool hasMore;
  final bool isLoadingMore;
  final String selectedManager;

  const _MenuData({
    required this.managers,
    required this.isLoading,
    required this.hasMore,
    required this.isLoadingMore,
    required this.selectedManager,
  });
}

class _BranchManagerFieldCardState extends State<BranchManagerFieldCard> {
  late final ValueNotifier<_MenuData> _menuDataNotifier;

  @override
  void initState() {
    super.initState();
    _menuDataNotifier = ValueNotifier<_MenuData>(
      _MenuData(
        managers: widget.managers ?? const [],
        isLoading: widget.isLoading,
        hasMore: widget.hasMore,
        isLoadingMore: widget.isLoadingMore,
        selectedManager: widget.selectedManager,
      ),
    );
  }

  @override
  void didUpdateWidget(BranchManagerFieldCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _menuDataNotifier.value = _MenuData(
          managers: widget.managers ?? const [],
          isLoading: widget.isLoading,
          hasMore: widget.hasMore,
          isLoadingMore: widget.isLoadingMore,
          selectedManager: widget.selectedManager,
        );
      }
    });
  }

  @override
  void dispose() {
    _menuDataNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Branch Manager',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: isDark ? AppDarkColors.textPrimary : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final cardWidth = constraints.maxWidth;
            final list = (widget.managers != null && widget.managers!.isNotEmpty)
                ? widget.managers!
                : const <String>[];
            final hasSelection =
                list.isNotEmpty && widget.selectedManager.isNotEmpty;
            final displayText = list.isEmpty
                ? 'No branch managers available'
                : (widget.selectedManager.isNotEmpty
                    ? widget.selectedManager
                    : 'Select Branch Manager');

            return Theme(
              data: Theme.of(context).copyWith(
                popupMenuTheme: PopupMenuThemeData(
                  color: isDark
                      ? AppDarkColors.surfaceCard
                      : AppColors.dropdownBackground,
                  surfaceTintColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: isDark ? AppDarkColors.border : AppColors.border,
                      width: 1,
                    ),
                  ),
                  elevation: 6,
                  shadowColor: Colors.black.withValues(alpha: 0.12),
                ),
              ),
              child: PopupMenuButton<String>(
                enabled: !widget.isLoading,
                position: PopupMenuPosition.under,
                offset: const Offset(0, 8),
                constraints: BoxConstraints(
                  minWidth: cardWidth,
                  maxWidth: cardWidth,
                  maxHeight: 280,
                ),
                padding: EdgeInsets.zero,
                tooltip: 'Select Branch Manager',
                onSelected: (val) {
                  widget.onManagerChanged(val);
                },
                itemBuilder: (context) {
                  return [
                    _DynamicBranchManagerMenuEntry(
                      menuDataNotifier: _menuDataNotifier,
                      onSelected: (val) {
                        Navigator.of(context).pop();
                        widget.onManagerChanged(val);
                      },
                      onLoadMore: widget.onLoadMore,
                      onSearchChanged: widget.onSearchChanged,
                    ),
                  ];
                },
                child: Container(
                  height: 60,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppDarkColors.surfaceCard
                        : AppColors.surfaceWhite,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark ? AppDarkColors.border : AppColors.border,
                      width: 1,
                    ),
                  ),
                  padding: widget.padding ??
                      const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppDarkColors.pillActiveBg
                              : const Color(0xFFE0F2FE),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.person_outline,
                          color: isDark
                              ? AppDarkColors.whatsappGreen
                              : AppColors.primaryGreen,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'BRANCH MANAGER',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? AppDarkColors.textSubtitle
                                    : AppColors.textSubtitle,
                                letterSpacing: 0.3,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              displayText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: hasSelection
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: hasSelection
                                    ? (isDark
                                        ? AppDarkColors.textPrimary
                                        : AppColors.textPrimary)
                                    : (isDark
                                        ? AppDarkColors.textSubtitle
                                        : AppColors.textSubtitle),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (widget.isLoading)
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primaryGreen,
                          ),
                        )
                      else
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: isDark
                              ? AppDarkColors.textSubtitle
                              : AppColors.textSubtitle,
                          size: 20,
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Dynamic popup menu entry that listens to the popup menu's scroll position
/// and automatically updates its list and triggers [onLoadMore] on scroll.
class _DynamicBranchManagerMenuEntry extends PopupMenuEntry<String> {
  final ValueNotifier<_MenuData> menuDataNotifier;
  final ValueChanged<String> onSelected;
  final VoidCallback? onLoadMore;
  final ValueChanged<String>? onSearchChanged;

  const _DynamicBranchManagerMenuEntry({
    required this.menuDataNotifier,
    required this.onSelected,
    this.onLoadMore,
    this.onSearchChanged,
  });

  @override
  double get height => 48.0;

  @override
  bool represents(String? value) => false;

  @override
  State<_DynamicBranchManagerMenuEntry> createState() =>
      _DynamicBranchManagerMenuEntryState();
}

class _DynamicBranchManagerMenuEntryState
    extends State<_DynamicBranchManagerMenuEntry> {
  final ScrollController _listScrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _listScrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_listScrollController.hasClients) return;
    final pos = _listScrollController.position;
    // When user scrolls within 180 pixels of the bottom, trigger onLoadMore automatically
    if (pos.pixels >= pos.maxScrollExtent - 180) {
      final data = widget.menuDataNotifier.value;
      if (data.hasMore && !data.isLoadingMore) {
        widget.onLoadMore?.call();
      }
    }
  }

  @override
  void dispose() {
    _listScrollController.removeListener(_onScroll);
    _listScrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Widget _buildSearchField(bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      child: TextField(
        key: const Key('branch_manager_search_field'),
        controller: _searchController,
        onChanged: (val) {
          setState(() {});
          widget.onSearchChanged?.call(val);
        },
        style: TextStyle(
          fontSize: 13.5,
          color: isDark ? AppDarkColors.textPrimary : AppColors.textPrimary,
        ),
        decoration: InputDecoration(
          hintText: 'Search branch manager...',
          hintStyle: TextStyle(
            fontSize: 13,
            color: isDark
                ? AppDarkColors.textPlaceholder
                : AppColors.textPlaceholder,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 18,
            color: isDark ? AppDarkColors.textSubtitle : AppColors.textSubtitle,
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close_rounded, size: 16),
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                    widget.onSearchChanged?.call('');
                  },
                )
              : null,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 8,
          ),
          filled: true,
          fillColor: isDark
              ? AppDarkColors.surfaceSecondary
              : AppColors.scaffoldBackground,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: isDark ? AppDarkColors.border : AppColors.border,
              width: 1,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: isDark ? AppDarkColors.border : AppColors.border,
              width: 1,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(
              color: AppColors.primaryGreen,
              width: 1.2,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ValueListenableBuilder<_MenuData>(
      valueListenable: widget.menuDataNotifier,
      builder: (context, data, _) {
        final list = data.managers;

        return ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 260),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.onSearchChanged != null) _buildSearchField(isDark),
              if (data.isLoading && list.isEmpty)
                const SizedBox(
                  height: 48,
                  child: Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primaryGreen,
                      ),
                    ),
                  ),
                )
              else if (list.isEmpty)
                const SizedBox(
                  height: 48,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14),
                      child: Text(
                        'No branch managers available',
                        style: TextStyle(fontSize: 13.5),
                      ),
                    ),
                  ),
                )
              else
                Flexible(
                  child: SingleChildScrollView(
                    controller: _listScrollController,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final name in list)
                          _buildItem(
                            context: context,
                            name: name,
                            isSelected: name == data.selectedManager,
                            isDark: isDark,
                          ),
                        if (data.hasMore || data.isLoadingMore)
                          _buildLoader(
                            isDark: isDark,
                            isLoading: data.isLoadingMore,
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildItem({
    required BuildContext context,
    required String name,
    required bool isSelected,
    required bool isDark,
  }) {
    return InkWell(
      onTap: () => widget.onSelected(name),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            Expanded(
              child: Text(
                name,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight:
                      isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? (isDark
                            ? AppDarkColors.whatsappGreen
                            : AppColors.primaryGreen)
                      : (isDark
                            ? AppDarkColors.textPrimary
                            : AppColors.textPrimary),
                ),
              ),
            ),
            if (isSelected)
              Icon(
                Icons.check_rounded,
                size: 18,
                color: isDark
                    ? AppDarkColors.whatsappGreen
                    : AppColors.primaryGreen,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoader({required bool isDark, required bool isLoading}) {
    return Container(
      height: 44,
      alignment: Alignment.center,
      child: isLoading
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primaryGreen,
              ),
            )
          : InkWell(
              onTap: widget.onLoadMore,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.arrow_downward_rounded,
                      size: 14,
                      color: isDark
                          ? AppDarkColors.whatsappGreen
                          : AppColors.primaryGreen,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Load more...',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppDarkColors.whatsappGreen
                            : AppColors.primaryGreen,
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
