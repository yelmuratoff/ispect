import 'dart:async';

import 'package:flutter/services.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/services/network_timeline_service.dart';
import 'package:ispect/src/common/services/repeated_logs_service.dart';
import 'package:ispect/src/common/services/repeated_requests_service.dart';
import 'package:ispect/src/common/services/session_steps_service.dart';
import 'package:ispect/src/common/utils/screen_size.dart';
import 'package:ispect/src/common/widgets/gap/sliver_gap.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/controllers/log_rows.dart';
import 'package:ispect/src/features/log_viewer/controllers/logs_screen_controller.dart';
import 'package:ispect/src/features/log_viewer/controllers/logs_view_pipeline.dart';
import 'package:ispect/src/features/log_viewer/controllers/view_mode_places.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/app_bar.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/desktop_status_bar.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/empty_logs_widget.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/error_navigator.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/desktop_log_table_header.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/log_list_item.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_card.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_detail_view.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_scroll_indicators.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/repeated_logs_sheet.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/share_log_bottom_sheet.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/steps_view.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/time_gap_divider.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/timeline/network_timeline_view.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/timeline/repeated_requests_section.dart';
import 'package:ispect/src/features/tools/presentation/widgets/active_changes_bar.dart';
import 'package:ispect_list/ispect_list.dart';
import 'package:material_ui/material_ui.dart';

/// Main logs view widget that displays the scrollable list of logs.
class MainLogsView extends StatefulWidget {
  const MainLogsView({
    required this.logsData,
    required this.iSpectTheme,
    required this.searchFocusNode,
    required this.logsScrollController,
    required this.logsViewController,
    super.key,
    this.onShareTap,
    this.shareTooltip,
    this.onShareStepsTap,
    this.shareStepsTooltip,
    this.onMoreTap,
    this.appBarTitle,
  });

  final List<ISpectLogData> logsData;
  final ISpectScopeModel iSpectTheme;
  final FocusNode searchFocusNode;
  final ScrollController logsScrollController;
  final ISpectViewController logsViewController;
  final VoidCallback? onShareTap;
  final String? shareTooltip;

  /// Shares the steps while the steps view shows any, in place of
  /// [onShareTap].
  final ValueChanged<SessionStepList>? onShareStepsTap;
  final String? shareStepsTooltip;
  final VoidCallback? onMoreTap;
  final String? appBarTitle;

  @override
  State<MainLogsView> createState() => _MainLogsViewState();
}

class _MainLogsViewState extends State<MainLogsView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _viewFade = AnimationController(
    vsync: this,
    duration: ISpectMotion.quick,
    value: 1,
  );
  late final LogsScreenController _controller;
  late final LogsViewPipeline _pipeline;
  late LogsViewState _state;
  late bool _hasCustomRows;
  final _timelineService = NetworkTimelineService();
  final _timelineListController = ListController();
  NetworkTimeline? _timeline;
  final _repeatedRequestsService = RepeatedRequestsService();
  List<RepeatedRequestFinding> _findings = const [];
  RepeatedRequestFinding? _narrowedTo;
  List<ISpectLogData>? _searchMatches;
  Set<String> _expandedRuns = const {};
  Set<String> _collapsedGroups = const {};
  final _stepsService = SessionStepsService();
  final _stepsListController = ListController();
  SessionStepList? _steps;
  bool _isTapsNoticeDismissed = false;
  final _places = ViewModePlaces();
  LogsViewMode? _shownMode;
  InitialRow? _initialRow;

  bool get _isList => widget.logsViewController.viewMode == LogsViewMode.list;

  void _focusSearchField() {
    if (!mounted) return;
    final node = widget.searchFocusNode;
    if (node.canRequestFocus) node.requestFocus();
  }

  @override
  void initState() {
    super.initState();
    _controller = LogsScreenController(
      logsViewController: widget.logsViewController,
      logsScrollController: widget.logsScrollController,
      searchFocusNode: widget.searchFocusNode,
      rowOf: (logId) => _pipeline.visualIndexOf(logId),
      onStateChanged: () {
        if (mounted) setState(_refreshState);
      },
    );
    _pipeline = LogsViewPipeline(screen: _controller);
    _refreshState();
    HardwareKeyboard.instance.addHandler(_globalKeyHandler);
  }

  @override
  void didUpdateWidget(MainLogsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.logsData, widget.logsData) ||
        _hasCustomRows != (widget.iSpectTheme.options.logBuilder != null)) {
      _refreshState();
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_globalKeyHandler);
    _viewFade.dispose();
    _controller.dispose();
    _timelineListController.dispose();
    _stepsListController.dispose();
    super.dispose();
  }

  void _refreshState() {
    _hasCustomRows = widget.iSpectTheme.options.logBuilder != null;
    final viewMode = widget.logsViewController.viewMode;
    final previousMode = _shownMode;
    final isModeChanged = previousMode != null && previousMode != viewMode;
    if (isModeChanged) {
      _savePlace(previousMode);
      if (!context.ispectReducesMotion) _viewFade.forward(from: 0);
    }
    final state = _pipeline.compute(
      widget.logsData,
      hasCustomRows: _hasCustomRows,
    );
    _state = state;
    NetworkTimeline? timeline;
    var findings = const <RepeatedRequestFinding>[];
    RepeatedRequestFinding? narrowedTo;
    if (viewMode == LogsViewMode.timeline) {
      final generation = widget.logsViewController.outputGeneration;
      findings = _repeatedRequestsService.find(
        state.filtered,
        source: widget.logsData,
        generation: generation,
      );
      if (_narrowedTo case final previous?) {
        narrowedTo = _repeatedRequestsService.continuationOf(
          previous,
          findings,
        );
      }
      timeline = _timelineService.build(
        narrowedTo == null
            ? state.filtered
            : _repeatedRequestsService.logsOf(narrowedTo, state.filtered),
        source: widget.logsData,
        expanded: _expandedRuns,
        collapsed: _collapsedGroups,
        isNewestFirst: widget.logsViewController.isLogOrderReversed,
        generation: generation,
      );
    }
    _timeline = timeline;
    _findings = findings;
    _narrowedTo = narrowedTo;
    final steps = viewMode == LogsViewMode.steps
        ? _stepsService.build(
            state.filtered,
            source: widget.logsData,
            generation: widget.logsViewController.outputGeneration,
          )
        : null;
    _steps = steps;
    _shownMode = viewMode;
    if (isModeChanged) _restorePlace(viewMode);
    var matches = state.searchMatches;
    if (timeline != null && matches != null) {
      matches = timeline.matchesInRowOrder(
        widget.logsViewController.findSearchMatches(state.sorted),
      );
    } else if (steps != null && matches != null) {
      matches = steps.matchesInRowOrder(
        widget.logsViewController.findSearchMatches(state.sorted),
      );
    }
    _searchMatches = matches;
    final matchesChanged =
        matches != null &&
        widget.logsViewController.needsSearchMatchUpdate(matches);
    if (!matchesChanged &&
        widget.logsData.lastOrNull?.id == _controller.newestLogId) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_searchMatches case final latestMatches?) {
        widget.logsViewController.updateSearchMatches(latestMatches);
      }
      _controller.checkForNewLogs(
        widget.logsData,
        onMount: () {
          if (mounted && _isList) _controller.scrollToNewest();
        },
      );
    });
  }

  ListController _listControllerOf(LogsViewMode mode) => switch (mode) {
    LogsViewMode.list => _controller.listController,
    LogsViewMode.timeline => _timelineListController,
    LogsViewMode.steps => _stepsListController,
  };

  void _savePlace(LogsViewMode mode) => _places.save(
    mode,
    scrollController: widget.logsScrollController,
    listController: _listControllerOf(mode),
    keyOf: (row) => switch (mode) {
      LogsViewMode.list => logsInRow(_state.rowAt(row)).first.id,
      LogsViewMode.timeline => _timeline!.rows[row].key,
      LogsViewMode.steps => _steps!.rows[row].key,
    },
  );

  void _restorePlace(LogsViewMode mode) {
    _initialRow = _places.restore(
      mode,
      scrollController: widget.logsScrollController,
      rowOf: switch (mode) {
        LogsViewMode.list => _pipeline.visualIndexOf,
        LogsViewMode.timeline => _timeline!.rowOfKey,
        LogsViewMode.steps => _steps!.rowOfKey,
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initialRow = null;
      if (mounted) _controller.updateScrollState();
    });
  }

  bool _globalKeyHandler(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    if (event.logicalKey != LogicalKeyboardKey.keyK) return false;
    final hk = HardwareKeyboard.instance;
    if (!hk.isMetaPressed && !hk.isControlPressed) return false;
    if (!mounted || !(ModalRoute.isCurrentOf(context) ?? true)) return false;
    if (!(widget.searchFocusNode.enclosingScope?.hasFocus ?? false)) {
      return false;
    }
    _focusSearchField();
    return true;
  }

  void _scrollToFocusedMatch() {
    final focusedId = widget.logsViewController.focusedMatchId;
    if (focusedId == null) return;

    if (_timeline != null) {
      _scrollToViewRow(
        _timelineListController,
        () => _timeline?.rowOf(focusedId),
      );
      return;
    }

    if (_steps != null) {
      _scrollToViewRow(_stepsListController, () => _steps?.rowOf(focusedId));
      return;
    }

    if (_pipeline.visualIndexOf(focusedId) == null) return;

    _controller
      ..clearFocusedError()
      ..scrollToLog(focusedId);
  }

  void _scrollToViewRow(
    ListController listController,
    ValueGetter<int?> currentRow,
  ) {
    final row = currentRow();
    if (row == null) return;
    if (context.ispectReducesMotion) {
      listController.jumpToItem(
        index: row,
        scrollController: widget.logsScrollController,
        alignment: 0.3,
      );
      return;
    }
    unawaited(
      listController.animateToItem(
        index: currentRow,
        scrollController: widget.logsScrollController,
        alignment: 0.3,
        duration: (_) => ISpectMotion.scroll,
        curve: (_) => ISpectMotion.standardCurve,
      ),
    );
  }

  static final _listOnlyKeys = {
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.keyE,
  };

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (!_isList && _listOnlyKeys.contains(event.logicalKey)) {
      return KeyEventResult.ignored;
    }
    return _controller.handleKeyEvent(node, event, _state, context);
  }

  void _narrowTo(RepeatedRequestFinding? finding) {
    setState(() {
      _narrowedTo = finding;
      _refreshState();
    });
  }

  static Set<String> _toggled(Set<String> keys, String key) =>
      keys.contains(key) ? keys.difference({key}) : {...keys, key};

  void _toggleTimelineRun(String key) {
    setState(() {
      _expandedRuns = _toggled(_expandedRuns, key);
      _refreshState();
    });
  }

  void _toggleTimelineGroup(String key) {
    setState(() {
      _collapsedGroups = _toggled(_collapsedGroups, key);
      _refreshState();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    final timeline = _timeline;
    final steps = _steps;
    final isList = timeline == null && steps == null;
    final shareSteps = steps != null && steps.steps.isNotEmpty
        ? widget.onShareStepsTap
        : null;
    final canJumpBetweenErrors = isList && state.canJumpBetweenErrors;
    final background =
        widget.iSpectTheme.theme.background?.resolve(context) ??
        context.appTheme.scaffoldBackgroundColor;
    final options = ISpect.read(context).options;
    final isDesktop = context.screenSize.isDesktop;
    final viewController = widget.logsViewController;
    final bottomInset = isDesktop ? 0.0 : MediaQuery.paddingOf(context).bottom;
    final navigatorInset = canJumpBetweenErrors ? ErrorNavigator.height : 0.0;
    final newLogsTop = isDesktop
        ? 90.0
        : MediaQuery.paddingOf(context).top +
              ISpectAppBar.heightOf(context) +
              4;

    // Sort column/direction as ints for the header
    final sortColumnIdx = viewController.sortColumn.index;
    final sortDirIdx = viewController.sortColumn == LogSortColumn.time
        ? (viewController.isNewestFirst ? 1 : 0)
        : viewController.sortDirection.index;

    Widget body = Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              RepaintBoundary(
                child: CustomScrollView(
                  controller: widget.logsScrollController,
                  // ignore: deprecated_member_use
                  cacheExtent: 1000,
                  slivers: [
                    ISpectAppBar(
                      focusNode: widget.searchFocusNode,
                      title: widget.appBarTitle,
                      counts: state.logTypeKeys.counts,
                      uniqTitles: state.logTypeKeys.unique,
                      controller: viewController,
                      onShareTap: shareSteps == null
                          ? widget.onShareTap
                          : () => shareSteps(steps!),
                      shareTooltip: shareSteps == null
                          ? widget.shareTooltip
                          : widget.shareStepsTooltip,
                      onMoreTap: widget.onMoreTap,
                      onToggleTitle: (key, selected) =>
                          viewController.handleLogTypeKeyFilterToggle(
                            key,
                            isSelected: selected,
                          ),
                      backgroundColor: widget.iSpectTheme.theme.background
                          ?.resolve(context),
                      totalCount: steps == null
                          ? state.headerCounts.total
                          : null,
                      errorCount: state.headerCounts.errors,
                      warningCount: state.headerCounts.warnings,
                      onScrollToFocusedMatch: _scrollToFocusedMatch,
                    ),
                    const PinnedHeaderSliver(child: ActiveChangesBar()),
                    if (timeline != null)
                      ..._buildTimeline(state, timeline, isDesktop),
                    if (steps != null)
                      ..._buildSteps(state, steps, isDesktop, background),
                    if (isList && isDesktop)
                      SliverPersistentHeader(
                        pinned: true,
                        delegate: _StickyHeaderDelegate(
                          child: DesktopLogTableHeader(
                            backgroundColor:
                                widget.iSpectTheme.theme.background?.resolve(
                                  context,
                                ) ??
                                context.appTheme.scaffoldBackgroundColor,
                            sortColumn: sortColumnIdx,
                            sortDirection: sortDirIdx,
                            onSortTap: (colIdx) {
                              final col = LogSortColumn.values[colIdx];
                              if (col == LogSortColumn.time) {
                                viewController.toggleLogOrder();
                                if (viewController.sortColumn !=
                                    LogSortColumn.time) {
                                  viewController.toggleSort(col);
                                }
                              } else {
                                viewController.toggleSort(col);
                              }
                            },
                            typeColumnWidth: _controller.typeColumnWidth,
                            timeColumnWidth: _controller.timeColumnWidth,
                            onColumnResize: _controller.handleColumnResize,
                          ),
                        ),
                      ),
                    if (!isDesktop) const SliverGap(4),
                    if (isList && state.sorted.isEmpty)
                      SliverToBoxAdapter(
                        child:
                            state.isFiltered &&
                                viewController.hasClearableFilters
                            ? EmptyLogsWidget(
                                reason: EmptyLogsReason.noMatches,
                                onClearFilters:
                                    viewController.clearSearchAndFilters,
                              )
                            : const EmptyLogsWidget(
                                reason: EmptyLogsReason.noLogs,
                              ),
                      ),
                    if (isList)
                      SliverFadeTransition(
                        key: const ValueKey('list-rows'),
                        opacity: _viewFade,
                        sliver: _buildList(state, isDesktop, options),
                      ),
                    SliverGap(8 + bottomInset + navigatorInset),
                  ],
                ),
              ),
              // New logs indicator - near the newest-logs edge
              if (isList)
                ValueListenableBuilder(
                  valueListenable: _controller.hasNewLogs,
                  builder: (context, hasNew, _) {
                    final newestAtTop = viewController.isNewestFirst;
                    return AnimatedPositioned(
                      duration: context.ispectMotion(ISpectMotion.short),
                      curve: ISpectMotion.standardCurve,
                      left: 12,
                      right: 12,
                      top: newestAtTop
                          ? (hasNew ? newLogsTop : -2 * NewLogsIndicator.height)
                          : null,
                      bottom: newestAtTop
                          ? null
                          : !hasNew
                          ? -2 * NewLogsIndicator.height
                          : 2 +
                                bottomInset +
                                (state.canJumpBetweenErrors
                                    ? ErrorNavigator.height
                                    : 0),
                      child: _OffscreenControl(
                        isOffscreen: !hasNew,
                        child: NewLogsIndicator(
                          onTap: _controller.scrollToNewest,
                          pointUp: newestAtTop,
                        ),
                      ),
                    );
                  },
                ),
              ValueListenableBuilder(
                valueListenable: _controller.scrollDirection,
                builder: (context, direction, _) => AnimatedPositioned(
                  duration: context.ispectMotion(ISpectMotion.short),
                  curve: ISpectMotion.standardCurve,
                  right: 12,
                  bottom: direction != null ? 12 + bottomInset : -56,
                  child: _OffscreenControl(
                    isOffscreen: direction == null,
                    child: ScrollToEdgeFab(
                      isAtBottom: direction ?? false,
                      onPressed: _controller.onFabPressed,
                    ),
                  ),
                ),
              ),
              if (canJumpBetweenErrors)
                ValueListenableBuilder(
                  valueListenable: _controller.scrollDirection,
                  builder: (context, direction, child) => AnimatedPositioned(
                    duration: context.ispectMotion(ISpectMotion.short),
                    curve: ISpectMotion.standardCurve,
                    right: direction != null ? 12 + ErrorNavigator.height : 12,
                    bottom: 12 + bottomInset,
                    child: child!,
                  ),
                  child: ErrorNavigator(
                    position: _controller.focusedErrorPosition(state),
                    total: state.errorRows.length,
                    onPrevious: () =>
                        _focusError(forward: false, isDesktop: isDesktop),
                    onNext: () =>
                        _focusError(forward: true, isDesktop: isDesktop),
                  ),
                ),
            ],
          ),
        ),
        if (isDesktop)
          ValueListenableBuilder(
            valueListenable: _controller.liveTailActive,
            builder: (context, isLiveTailActive, _) => DesktopStatusBar(
              filteredCount: state.filtered.length,
              totalCount: state.totalCount,
              isFiltered: state.isFiltered,
              selectedLog: viewController.activeData,
              isLiveTailActive: isLiveTailActive,
              isLiveTailPaused: _controller.isLiveTailPaused,
              onToggleLiveTail: _controller.toggleLiveTailPause,
              useRelativeTime: viewController.useRelativeTime,
              onToggleTimestamp: viewController.toggleTimestampFormat,
              canJumpBetweenErrors: canJumpBetweenErrors,
            ),
          ),
      ],
    );

    // Keyboard navigation on desktop
    if (isDesktop) {
      body = Focus(
        focusNode: _controller.keyboardFocusNode,
        autofocus: true,
        onKeyEvent: _handleKeyEvent,
        child: body,
      );
    }

    return body;
  }

  List<Widget> _buildTimeline(
    LogsViewState state,
    NetworkTimeline timeline,
    bool isDesktop,
  ) {
    final viewController = widget.logsViewController;
    return [
      if (_findings.isNotEmpty)
        SliverToBoxAdapter(
          key: const ValueKey('timeline-frequent-calls'),
          child: RepeatedRequestsSection(
            findings: _findings,
            selected: _narrowedTo,
            onSelect: _narrowTo,
            onShowAll: () => _narrowTo(null),
          ),
        ),
      if (timeline.rows.isEmpty)
        SliverToBoxAdapter(
          child: state.isFiltered && viewController.hasClearableFilters
              ? EmptyLogsWidget(
                  reason: EmptyLogsReason.noMatches,
                  onClearFilters: viewController.clearSearchAndFilters,
                )
              : const EmptyLogsWidget(reason: EmptyLogsReason.noRequests),
        ),
      SliverFadeTransition(
        key: const ValueKey('timeline-rows'),
        opacity: _viewFade,
        sliver: NetworkTimelineList(
          timeline: timeline,
          listController: _timelineListController,
          initialRow: _initialRow,
          viewController: viewController,
          onOpenRequest: (transaction) => _openTransactionLog(
            transaction,
            primaryLogOf(transaction) ?? transaction.request,
            isDesktop: isDesktop,
          ),
          onOpenLog: (log) => _openLog(log, isDesktop: isDesktop),
          onToggleRun: _toggleTimelineRun,
          onToggleGroup: _toggleTimelineGroup,
        ),
      ),
    ];
  }

  List<Widget> _buildSteps(
    LogsViewState state,
    SessionStepList steps,
    bool isDesktop,
    Color background,
  ) {
    final viewController = widget.logsViewController;
    final recordsTaps = widget.iSpectTheme.options.recordUserActions;
    final isFilteredOut =
        steps.steps.isEmpty &&
        state.isFiltered &&
        viewController.hasClearableFilters;
    return [
      if (steps.steps.isNotEmpty) ...[
        PinnedHeaderSliver(
          key: const ValueKey('steps-summary'),
          child: StepsSummary(steps: steps, backgroundColor: background),
        ),
        if (!recordsTaps && !_isTapsNoticeDismissed)
          SliverToBoxAdapter(
            key: const ValueKey('steps-notice'),
            child: StepsTapsOffNotice(
              onDismiss: () => setState(() => _isTapsNoticeDismissed = true),
            ),
          ),
      ] else
        SliverToBoxAdapter(
          child: isFilteredOut
              ? EmptyLogsWidget(
                  reason: EmptyLogsReason.noMatches,
                  onClearFilters: viewController.clearSearchAndFilters,
                )
              : recordsTaps
              ? const EmptyLogsWidget(reason: EmptyLogsReason.noSteps)
              : const EmptyLogsWidget(
                  reason: EmptyLogsReason.tapsNotRecorded,
                  action: StepsSetupLine(),
                ),
        ),
      SliverFadeTransition(
        key: const ValueKey('steps-rows'),
        opacity: _viewFade,
        sliver: StepsList(
          steps: steps,
          listController: _stepsListController,
          initialRow: _initialRow,
          viewController: viewController,
          onOpen: (log) => _openLog(log, isDesktop: isDesktop),
        ),
      ),
    ];
  }

  void _openLog(ISpectLogData log, {required bool isDesktop}) {
    if (isDesktop) {
      widget.logsViewController.selectAndFollowDetail(log);
      return;
    }
    LogDetailView(
      activeData: log,
      onShowRelated: widget.logsViewController.searchByCorrelationId,
    ).push(context);
  }

  Widget _buildLogListItem({
    required BuildContext context,
    required ISpectLogData logEntry,
    required int index,
    required bool isDesktop,
    required ISpectOptions options,
    RepeatedLogs? repeats,
  }) {
    final activeData = widget.logsViewController.activeData;
    final isSelected = repeats == null
        ? activeData == logEntry
        : _isRowSelected(index);
    final observer = options.observer is ISpectNavigatorObserver
        ? options.observer as ISpectNavigatorObserver?
        : null;

    return LogListItem(
      logData: logEntry,
      itemIndex: index,
      statusIcon: widget.iSpectTheme.theme.getTypeIcon(
        context,
        key: logEntry.key,
      ),
      statusColor:
          widget.iSpectTheme.theme.getTypeColor(context, key: logEntry.key) ??
          Colors.grey,
      isExpanded: isSelected || widget.logsViewController.expandedLogs,
      searchMatchState: _matchStateFor(repeats ?? logEntry, index),
      observer: observer,
      onSharePressed: () => ISpectShareLogBottomSheet(
        data: logEntry.toExportJson(redactionActive: true),
        truncatedData: logEntry.toExportJson(
          redactionActive: true,
          truncated: true,
        ),
      ).show(context),
      onItemTapped: isDesktop
          ? () => widget.logsViewController.selectLog(logEntry)
          : () => widget.logsViewController.handleLogItemTap(
              isSelected ? activeData! : logEntry,
            ),
      onOpenDetail: isDesktop
          ? () => widget.logsViewController.openLogDetail(logEntry)
          : null,
      onShowRelated: isDesktop
          ? null
          : (id) => widget.logsViewController.searchByCorrelationId(id),
      onTypeFilterTap: isDesktop ? _controller.handleTypeFilter : null,
      useRelativeTime: widget.logsViewController.useRelativeTime,
      typeColumnWidth: _controller.typeColumnWidth,
      timeColumnWidth: _controller.timeColumnWidth,
      logBuilder: options.logBuilder,
      timeTicker: _controller.relativeTimeTick,
      repeats: repeats,
      onShowRepeats: repeats == null
          ? null
          : () => _showRepeats(repeats, isDesktop: isDesktop),
    );
  }

  Future<void> _showRepeats(
    RepeatedLogs repeats, {
    required bool isDesktop,
  }) async {
    final entry = await showRepeatedLogsSheet(
      context,
      repeats: repeats,
      isNewestFirst: widget.logsViewController.isNewestFirst,
    );
    if (entry == null || !mounted) return;
    if (isDesktop) {
      widget.logsViewController.selectAndFollowDetail(entry);
      return;
    }
    LogDetailView(
      activeData: entry,
      onShowRelated: widget.logsViewController.searchByCorrelationId,
    ).push(context);
  }

  bool _isRowSelected(int index) {
    final activeData = widget.logsViewController.activeData;
    return activeData != null &&
        _pipeline.visualIndexOf(activeData.id) == index;
  }

  SearchMatchState _matchStateFor(Object row, int index) =>
      _controller.rowMatchState(
        widget.logsViewController.matchStateForRow(row),
        row: index,
        state: _state,
      );

  Key _rowKey(Object row) => ValueKey(logsInRow(row).first.id);

  int? _visualIndexForKey(Key key) {
    if (key is! ValueKey<String>) return null;
    final index = _pipeline.visualIndexOf(key.value);
    return index != null && _rowKey(_state.rowAt(index)) == key ? index : null;
  }

  Widget _buildList(
    LogsViewState state,
    bool isDesktop,
    ISpectOptions options,
  ) => SuperSliverList.builder(
    listController: _controller.listController,
    keepVisibleItem: true,
    initialIndex: _initialRow?.index,
    initialOffset: _initialRow?.offset ?? 0,
    itemCount: state.rowCount,
    findChildIndexCallback: _visualIndexForKey,
    itemBuilder: (context, index) {
      final row = state.rowAt(index);
      return Column(
        key: _rowKey(row),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.timeGaps[index] case final gap?) TimeGapDivider(gap: gap),
          KeyedSubtree(
            key: const ValueKey('log-row'),
            child: switch (row) {
              final NetworkTransaction transaction => _buildTransactionCard(
                transaction,
                index: index,
                isDesktop: isDesktop,
              ),
              final RepeatedRequests repeats => _buildTransactionCard(
                repeats.latest,
                index: index,
                isDesktop: isDesktop,
                repeats: repeats,
              ),
              final RepeatedLogs repeats => _buildLogListItem(
                context: context,
                logEntry: repeats.latest,
                index: index,
                isDesktop: isDesktop,
                options: options,
                repeats: repeats,
              ),
              _ => _buildLogListItem(
                context: context,
                logEntry: row as ISpectLogData,
                index: index,
                isDesktop: isDesktop,
                options: options,
              ),
            },
          ),
        ],
      );
    },
  );

  Widget _buildTransactionCard(
    NetworkTransaction entry, {
    required int index,
    required bool isDesktop,
    RepeatedRequests? repeats,
  }) {
    final responseOrError = entry.response ?? entry.error;
    final useRelativeTime = widget.logsViewController.useRelativeTime;
    final transactions = repeats?.transactions ?? [entry];
    NetworkTransactionCard buildCard() => NetworkTransactionCard(
      transaction: entry,
      isSelected: _isRowSelected(index),
      isExpanded: _controller.isRequestExpanded(transactions),
      onExpansionChanged: (isExpanded) =>
          _controller.setRequestExpanded(transactions, isExpanded: isExpanded),
      searchMatchState: _matchStateFor(repeats ?? entry, index),
      typeColumnWidth: _controller.typeColumnWidth,
      timeColumnWidth: _controller.timeColumnWidth,
      compactUrl: widget.logsViewController.compactNetworkUrls,
      useRelativeTime: useRelativeTime,
      onTap: isDesktop
          ? () => widget.logsViewController.selectLog(
              responseOrError ?? entry.request,
            )
          : null,
      onOpenRequestDetail: () =>
          _openTransactionLog(entry, entry.request, isDesktop: isDesktop),
      onOpenResponseDetail: responseOrError == null
          ? null
          : () => _openTransactionLog(
              entry,
              responseOrError,
              isDesktop: isDesktop,
            ),
      repeats: repeats,
      onShowRepeats: repeats == null
          ? null
          : () => _showRepeatedRequests(repeats, isDesktop: isDesktop),
    );
    if (!useRelativeTime) return buildCard();
    return ListenableBuilder(
      listenable: _controller.relativeTimeTick,
      builder: (context, _) => buildCard(),
    );
  }

  void _openTransactionLog(
    NetworkTransaction transaction,
    ISpectLogData log, {
    required bool isDesktop,
  }) {
    if (isDesktop) {
      widget.logsViewController.selectAndFollowDetail(log);
      return;
    }
    final request = transaction.request;
    LogDetailView(
      activeData: log,
      correlatedLog: identical(log, request)
          ? transaction.response ?? transaction.error
          : request,
      correlationDuration: transaction.duration,
      onShowRelated: widget.logsViewController.searchByCorrelationId,
    ).push(context);
  }

  Future<void> _showRepeatedRequests(
    RepeatedRequests repeats, {
    required bool isDesktop,
  }) async {
    final transaction = await showRepeatedRequestsSheet(
      context,
      repeats: repeats,
      isNewestFirst: widget.logsViewController.isNewestFirst,
    );
    if (transaction == null || !mounted) return;
    _openTransactionLog(
      transaction,
      primaryLogOf(transaction) ?? transaction.request,
      isDesktop: isDesktop,
    );
  }

  void _focusError({required bool forward, required bool isDesktop}) =>
      _controller.focusError(_state, forward: forward, select: isDesktop);
}

/// Delegate that pins the [DesktopLogTableHeader] below the [SliverAppBar].
class _StickyHeaderDelegate extends SliverPersistentHeaderDelegate {
  _StickyHeaderDelegate({required this.child});

  final Widget child;

  static const _height = 36.0;

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => SizedBox(height: _height, child: child);

  @override
  bool shouldRebuild(covariant _StickyHeaderDelegate oldDelegate) =>
      child != oldDelegate.child;
}

class _OffscreenControl extends StatelessWidget {
  const _OffscreenControl({required this.isOffscreen, required this.child});

  final bool isOffscreen;
  final Widget child;

  @override
  Widget build(BuildContext context) => ExcludeFocus(
    excluding: isOffscreen,
    child: ExcludeSemantics(excluding: isOffscreen, child: child),
  );
}
