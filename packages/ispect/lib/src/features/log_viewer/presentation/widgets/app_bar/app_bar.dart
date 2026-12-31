// ignore_for_file: implementation_imports, inference_failure_on_function_return_type, avoid_positional_boolean_parameters

import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/utils/screen_size.dart';
import 'package:ispect/src/common/utils/severity_bar.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/adaptive_sheet.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/app_bar/filter_button.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/app_bar/filter_sheet.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/app_bar/search_bar.dart';
import 'package:material_ui/material_ui.dart';

class ISpectAppBar extends StatefulWidget {
  const ISpectAppBar({
    required this.title,
    required this.controller,
    required this.counts,
    required this.uniqTitles,
    required this.onToggleTitle,
    required this.focusNode,
    this.onShareTap,
    this.shareTooltip,
    this.onMoreTap,
    this.backgroundColor,
    this.totalCount,
    this.errorCount,
    this.warningCount,
    this.onScrollToFocusedMatch,
    super.key,
  });

  final String? title;

  final ISpectViewController controller;

  final Map<String, int> counts;
  final List<String?> uniqTitles;

  final VoidCallback? onShareTap;

  final String? shareTooltip;

  final VoidCallback? onMoreTap;

  final FocusNode focusNode;

  final Function(String title, bool selected) onToggleTitle;

  final Color? backgroundColor;

  /// Number of logs that pass the active log type filters; the search query
  /// does not narrow it. Null hides the count.
  final int? totalCount;

  /// Number of logs counted in [totalCount] that the severity bar marks as
  /// errors: `error` or `critical` level, an error log key, or a trace with
  /// `success: false`. Pass `0` (not `null`) to indicate "computed, none
  /// found".
  final int? errorCount;

  /// Number of logs counted in [totalCount] with `warning` level or the
  /// warning log key.
  final int? warningCount;

  /// Called when the user taps ↑/↓ arrows to navigate search matches.
  final VoidCallback? onScrollToFocusedMatch;

  static const double _searchRowHeight = 50;

  /// Height of the bar without the system inset above it.
  static double heightOf(BuildContext context) =>
      (context.ispectAppBarToolbarHeight ?? kToolbarHeight) + _searchRowHeight;

  @override
  State<ISpectAppBar> createState() => _ISpectAppBarState();
}

class _ISpectAppBarState extends State<ISpectAppBar> {
  TextEditingController get _searchController =>
      widget.controller.searchController;
  final _hasSearchText = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    _hasSearchText.value = _searchController.text.isNotEmpty;
    _searchController.addListener(_syncSearchText);
  }

  @override
  void dispose() {
    _searchController.removeListener(_syncSearchText);
    _hasSearchText.dispose();
    super.dispose();
  }

  void _syncSearchText() {
    final hasText = _searchController.text.isNotEmpty;
    if (_hasSearchText.value != hasText) {
      _hasSearchText.value = hasText;
    }
  }

  bool get _hasAnyActiveState =>
      widget.controller.activeLogTypeFilterCount > 0 ||
      widget.controller.searchMode == SearchMode.filter;

  @override
  Widget build(BuildContext context) {
    final toolbarHeight = context.ispectAppBarToolbarHeight;
    final horizontalPadding = context.screenSizeWhen(
      phone: () => 16.0,
      tablet: () => 16.0,
      desktop: () => 20.0,
    );

    return ValueListenableBuilder(
      valueListenable: _hasSearchText,
      builder: (context, hasText, _) => SliverAppBar(
        elevation: 0,
        pinned: true,
        toolbarHeight: toolbarHeight ?? kToolbarHeight,
        leadingWidth: (toolbarHeight ?? kToolbarHeight) - 4,
        automaticallyImplyLeading: false,
        leading: Navigator.of(context).canPop()
            ? Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Center(
                  child: ISpectAppBarIconButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: context.ispectL10n.back,
                    onPressed: () => context.iSpect.options.pop(context),
                  ),
                ),
              )
            : null,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        backgroundColor:
            widget.backgroundColor ??
            context.ispectThemeBackground ??
            context.appTheme.scaffoldBackgroundColor,
        actions: [
          _ViewModeButton(controller: widget.controller),
          if (widget.onShareTap != null)
            ISpectAppBarIconButton(
              icon: Icons.share_rounded,
              tooltip: widget.shareTooltip ?? context.ispectL10n.shareLogsFile,
              onPressed: widget.onShareTap,
            ),
          if (widget.onMoreTap != null)
            ISpectAppBarIconButton(
              icon: Icons.more_horiz_rounded,
              tooltip: context.ispectL10n.moreOptions,
              onPressed: widget.onMoreTap,
            ),
          Gap(horizontalPadding - _toolbarButtonOutset(context)),
        ],
        title: _AppBarTitle(
          title: widget.title,
          totalCount: widget.totalCount,
          errorCount: widget.errorCount,
          warningCount: widget.warningCount,
          selectedSeverity: widget.controller.severityFilter,
          onSeverityPressed: widget.controller.toggleSeverityFilter,
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(ISpectAppBar._searchRowHeight),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              0,
              horizontalPadding,
              4,
            ),
            child: Row(
              children: [
                Expanded(
                  child: ISpectSearchBar(
                    focusNode: widget.focusNode,
                    searchController: _searchController,
                    hasSearchText: hasText,
                    isHighlightMode:
                        widget.controller.searchMode == SearchMode.highlight,
                    focusedMatchPosition:
                        widget.controller.focusedMatchPosition,
                    searchMatchCount: widget.controller.searchMatchCount,
                    onChanged: _onSearchChanged,
                    onClear: _onSearchClear,
                    onNextMatch: () {
                      widget.controller.focusNextMatch();
                      widget.onScrollToFocusedMatch?.call();
                    },
                    onPreviousMatch: () {
                      widget.controller.focusPreviousMatch();
                      widget.onScrollToFocusedMatch?.call();
                    },
                  ),
                ),
                const Gap(8),
                ISpectFilterButton(
                  hasActiveState: _hasAnyActiveState,
                  activeFilterCount: widget.controller.activeLogTypeFilterCount,
                  onPressed: () => _showFilterSheet(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _onSearchChanged(String query) {
    _hasSearchText.value = query.isNotEmpty;
    widget.controller.updateFilterSearchQuery(query);
  }

  void _onSearchClear() {
    _searchController.clear();
    _hasSearchText.value = false;
    widget.controller.updateFilterSearchQuery('');
  }

  void _showFilterSheet(BuildContext context) {
    showISpectSheet<void>(
      context,
      topOnlyRadius: true,
      routeSettings: const RouteSettings(name: 'ISpect Filter Sheet'),
      builder: (context, scrollController) => ISpectFilterSheet(
        controller: widget.controller,
        counts: widget.counts,
        uniqTitles: widget.uniqTitles,
        onToggleTitle: widget.onToggleTitle,
        scrollController: scrollController,
        onClearAllFilters: widget.controller.clearSearchAndFilters,
      ),
    );
  }
}

/// How far the touch area of a toolbar button reaches past its square.
double _toolbarButtonOutset(BuildContext context) =>
    switch (context.ispectTapTargetSize) {
      MaterialTapTargetSize.padded =>
        (kMinInteractiveDimension - context.ispectSquareControlSize) / 2,
      MaterialTapTargetSize.shrinkWrap => 0,
    };

class _ViewModeButton extends StatelessWidget {
  const _ViewModeButton({required this.controller});

  final ISpectViewController controller;

  static IconData _icon(LogsViewMode mode) => switch (mode) {
    LogsViewMode.list => Icons.view_list_rounded,
    LogsViewMode.timeline => Icons.view_timeline_rounded,
    LogsViewMode.steps => Icons.format_list_numbered_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final current = controller.viewMode;
    String name(LogsViewMode mode) => switch (mode) {
      LogsViewMode.list => l10n.logsViewList,
      LogsViewMode.timeline => l10n.logsViewTimeline,
      LogsViewMode.steps => l10n.logsViewSteps,
    };
    return Semantics(
      identifier: 'ispect-logs-view-menu',
      child: PopupMenuButton<LogsViewMode>(
        style: ispectToolbarButtonStyle(context),
        icon: Icon(_icon(current)),
        tooltip: l10n.logsViewCurrent(name(current)),
        position: PopupMenuPosition.under,
        onSelected: controller.setViewMode,
        itemBuilder: (context) => [
          for (final mode in LogsViewMode.values)
            PopupMenuItem(
              value: mode,
              child: Semantics(
                identifier: 'ispect-logs-view-${mode.name}',
                selected: mode == current,
                child: Row(
                  children: [
                    Icon(_icon(mode), size: 20),
                    const Gap(12),
                    Expanded(child: Text(name(mode))),
                    const Gap(12),
                    Visibility.maintain(
                      visible: mode == current,
                      child: const Icon(Icons.check_rounded, size: 20),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AppBarTitle extends StatelessWidget {
  const _AppBarTitle({
    required this.title,
    required this.selectedSeverity,
    required this.onSeverityPressed,
    this.totalCount,
    this.errorCount,
    this.warningCount,
  });

  final String? title;
  final int? totalCount;
  final int? errorCount;
  final int? warningCount;
  final LogSeverity? selectedSeverity;
  final ValueChanged<LogSeverity> onSeverityPressed;

  @override
  Widget build(BuildContext context) {
    final hasCounter =
        (totalCount ?? 0) > 0 ||
        (errorCount ?? 0) > 0 ||
        (warningCount ?? 0) > 0 ||
        selectedSeverity != null;
    return Semantics(
      label: title ?? 'ISpect',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasCounter) const Gap(4),
          Flexible(
            child: ISpectAppBarTitle(
              child: Text(
                title ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: ISpectFontSize.screen,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0,
                  height: 1.1,
                ),
              ),
            ),
          ),
          if (hasCounter)
            _AppBarCounter(
              total: totalCount,
              errors: errorCount,
              warnings: warningCount,
              selectedSeverity: selectedSeverity,
              onSeverityPressed: onSeverityPressed,
            ),
        ],
      ),
    );
  }
}

class _AppBarCounter extends StatelessWidget {
  const _AppBarCounter({
    required this.selectedSeverity,
    required this.onSeverityPressed,
    this.total,
    this.errors,
    this.warnings,
  });

  final int? total;
  final int? errors;
  final int? warnings;
  final LogSeverity? selectedSeverity;
  final ValueChanged<LogSeverity> onSeverityPressed;

  @override
  Widget build(BuildContext context) {
    final neutral = context.appTheme.colorScheme.onSurfaceVariant;
    final errorColor = context.appTheme.colorScheme.error;
    final warningColor = JsonColors.statusTextColorFor(
      JsonColors.statusWarning,
      Theme.of(context).brightness,
    );

    final l10n = context.ispectL10n;

    final totalValue = total ?? 0;
    final warningValue = warnings ?? 0;
    final errorValue = errors ?? 0;

    final severityButtons = <Widget>[
      if (warningValue > 0 || selectedSeverity == LogSeverity.warning)
        _SeverityCountButton(
          identifier: 'ispect-logs-warning-filter',
          label: l10n.warningCount(warningValue),
          color: warningColor,
          isLeading: totalValue == 0,
          isSelected: selectedSeverity == LogSeverity.warning,
          onPressed: () => onSeverityPressed(LogSeverity.warning),
        ),
      if (errorValue > 0 || selectedSeverity == LogSeverity.error)
        _SeverityCountButton(
          identifier: 'ispect-logs-error-filter',
          label: l10n.errorCount(errorValue),
          color: errorColor,
          isLeading: totalValue == 0 && warningValue == 0,
          isSelected: selectedSeverity == LogSeverity.error,
          onPressed: () => onSeverityPressed(LogSeverity.error),
        ),
    ];

    return DefaultTextStyle.merge(
      style: TextStyle(
        fontSize: ISpectFontSize.meta,
        fontWeight: FontWeight.w500,
        color: neutral,
        height: 1.2,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (totalValue > 0) Text(l10n.logCount(totalValue)),
            for (final (index, button) in severityButtons.indexed) ...[
              if (index == 0 && totalValue > 0) const Gap(4),
              if (index > 0 || totalValue > 0) const Text('·'),
              button,
            ],
          ],
        ),
      ),
    );
  }
}

class _SeverityCountButton extends StatelessWidget {
  const _SeverityCountButton({
    required this.identifier,
    required this.label,
    required this.color,
    required this.isSelected,
    required this.isLeading,
    required this.onPressed,
  });

  final String identifier;
  final String label;
  final Color color;
  final bool isSelected;

  /// Whether the text lines up with the title above it.
  final bool isLeading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final hitPadding = context.isIspectCompact ? 4.0 : 8.0;

    return Semantics(
      identifier: identifier,
      toggled: isSelected,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: InkWell(
        excludeFromSemantics: true,
        customBorder: ISpectSquircle.border(
          radius: ISpectConstants.smallBorderRadius,
        ),
        onTap: onPressed,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: hitPadding),
          child: AnimatedContainer(
            duration: context.ispectMotion(ISpectMotion.short),
            curve: ISpectMotion.standardCurve,
            decoration: ISpectSquircle.decoration(
              color: isSelected
                  ? color.withValues(alpha: 0.1)
                  : Colors.transparent,
              radius: ISpectConstants.smallBorderRadius,
              side: BorderSide(
                color: isSelected
                    ? color.withValues(alpha: 0.4)
                    : Colors.transparent,
              ),
            ),
            padding: EdgeInsetsDirectional.fromSTEB(
              isLeading && !isSelected ? 0 : 4,
              1,
              4,
              1,
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: FontWeight.w700, color: color),
            ),
          ),
        ),
      ),
    );
  }
}
