import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/utils/copy_clipboard.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/controllers/log_rows.dart';
import 'package:ispect/src/features/log_viewer/controllers/logs_view_pipeline.dart';
import 'package:ispect_list/ispect_list.dart';
import 'package:material_ui/material_ui.dart';

enum LogTypeFilterAction { toggle, showOnly, hide }

typedef LogTypeFilterCallback =
    void Function(String key, LogTypeFilterAction action);

/// Controller that encapsulates scroll tracking, keyboard navigation,
/// column resizing, type filtering, and relative time timer management
/// for the logs screen.
class LogsScreenController {
  LogsScreenController({
    required this.logsViewController,
    required this.logsScrollController,
    required this.searchFocusNode,
    required this.rowOf,
    required VoidCallback onStateChanged,
  }) : _onStateChanged = onStateChanged,
       _lastActiveId = logsViewController.activeData?.id,
       _lastSearchQuery = logsViewController.filter.searchQuery {
    keyboardFocusNode = FocusNode(debugLabel: 'DesktopLogKeyboard');
    listController = ListController();
    scrollDirection = ValueNotifier<bool?>(null);
    hasNewLogs = ValueNotifier<bool>(false);
    liveTailActive = ValueNotifier<bool>(false);

    logsScrollController.addListener(updateScrollState);
    searchFocusNode.addListener(_onSearchFocusChanged);
    logsViewController.addListener(_onControllerChanged);
  }

  final ISpectViewController logsViewController;
  final ScrollController logsScrollController;
  final FocusNode searchFocusNode;

  /// The row that shows a log now, or null when no row does.
  final int? Function(String logId) rowOf;
  final VoidCallback _onStateChanged;

  late final FocusNode keyboardFocusNode;
  late final ListController listController;
  late final ValueNotifier<bool?> scrollDirection;
  late final ValueNotifier<bool> hasNewLogs;

  late final ValueNotifier<bool> liveTailActive;

  double typeColumnWidth = 100;
  double timeColumnWidth = 140;

  bool isLiveTailPaused = false;
  String? newestLogId;

  Timer? _relativeTimeTimer;
  Timer? _errorJumpTimer;

  void dispose() {
    logsScrollController.removeListener(updateScrollState);
    searchFocusNode.removeListener(_onSearchFocusChanged);
    logsViewController.removeListener(_onControllerChanged);
    scrollDirection.dispose();
    keyboardFocusNode.dispose();
    listController.dispose();
    hasNewLogs.dispose();
    liveTailActive.dispose();
    _relativeTimeTimer?.cancel();
    _relativeTimeTimer = null;
    _errorJumpTimer?.cancel();
    relativeTimeTick.dispose();
  }

  // --- Scroll tracking ---

  void updateScrollState() {
    final sc = logsScrollController;
    if (!sc.hasClients) return;
    final offset = sc.offset;
    final maxExtent = sc.position.maxScrollExtent;

    if (offset < 300) {
      scrollDirection.value = null;
    } else if (offset >= maxExtent - 50) {
      scrollDirection.value = true;
    } else {
      scrollDirection.value = false;
    }

    const activateThreshold = 50.0;
    const deactivateThreshold = 120.0;

    if (!isLiveTailPaused) {
      if (logsViewController.isNewestFirst) {
        if (offset <= activateThreshold) {
          liveTailActive.value = true;
          hasNewLogs.value = false;
        } else if (offset > deactivateThreshold) {
          liveTailActive.value = false;
        }
      } else {
        if (offset >= maxExtent - activateThreshold) {
          liveTailActive.value = true;
          hasNewLogs.value = false;
        } else if (offset < maxExtent - deactivateThreshold) {
          liveTailActive.value = false;
        }
      }
    }
  }

  void toggleLiveTailPause() {
    isLiveTailPaused = !isLiveTailPaused;
    if (isLiveTailPaused) {
      liveTailActive.value = false;
    }
    _onStateChanged();
  }

  void onFabPressed() {
    final sc = logsScrollController;
    _scrollToOffset(
      (scrollDirection.value ?? false) ? 0.0 : sc.position.maxScrollExtent,
    );
  }

  void scrollToNewest() {
    final sc = logsScrollController;
    if (!sc.hasClients) return;
    _scrollToOffset(
      logsViewController.isNewestFirst ? 0.0 : sc.position.maxScrollExtent,
    );
    hasNewLogs.value = false;
  }

  void _scrollToOffset(double target) {
    if (SemanticsBinding.instance.disableAnimations) {
      logsScrollController.jumpTo(target);
      return;
    }
    logsScrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  // --- Column resizing ---

  void handleColumnResize(int column, double delta) {
    if (column == 0) {
      typeColumnWidth = (typeColumnWidth + delta).clamp(80, 200);
    } else if (column == 1) {
      timeColumnWidth = (timeColumnWidth + delta).clamp(80, 250);
    }
    _onStateChanged();
  }

  // --- Type filtering ---

  void handleTypeFilter(String key, LogTypeFilterAction action) {
    switch (action) {
      case LogTypeFilterAction.showOnly:
        logsViewController.setOnlyLogTypeKey(key);
      case LogTypeFilterAction.hide:
        logsViewController.hideLogTypeKey(key);
      case LogTypeFilterAction.toggle:
        final currentKeys = logsViewController.filter.logTypeKeys;
        if (currentKeys.length == 1 && currentKeys.first == key) {
          logsViewController.filter = logsViewController.filter.copyWith(
            logTypeKeys: <String>[],
          );
        } else {
          logsViewController.setOnlyLogTypeKey(key);
        }
    }
  }

  List<ISpectLogData>? _cachedSortedEntries;
  List<ISpectLogData>? _lastSortInput;
  int _sortedEntriesGeneration = -1;
  LogSortColumn? _lastSortColumn;
  LogSortDirection? _lastSortDirection;

  KeyEventResult handleKeyEvent(
    FocusNode node,
    KeyEvent event,
    LogsViewState state,
    BuildContext context,
  ) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    final isMetaOrCtrl =
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isControlPressed;

    // Ctrl/Cmd+K or "/" to focus search
    if ((isMetaOrCtrl && event.logicalKey == LogicalKeyboardKey.keyK) ||
        (!searchFocusNode.hasFocus &&
            event.logicalKey == LogicalKeyboardKey.slash)) {
      searchFocusNode.requestFocus();
      return KeyEventResult.handled;
    }

    // Cmd/Ctrl+C: copy selected log message
    if (isMetaOrCtrl && event.logicalKey == LogicalKeyboardKey.keyC) {
      final activeData = logsViewController.activeData;
      if (activeData != null) {
        final text = activeData.toExportMessageText();
        if (text.isNotEmpty) {
          copyClipboard(context, value: text);
          return KeyEventResult.handled;
        }
      }
      return KeyEventResult.ignored;
    }

    // Don't handle arrow/escape when search is focused
    if (searchFocusNode.hasFocus) {
      return KeyEventResult.ignored;
    }

    if (state.rowCount == 0) return KeyEventResult.ignored;

    final activeData = logsViewController.activeData;

    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (logsViewController.detailData != null) {
        logsViewController.closeDetail();
        return KeyEventResult.handled;
      }
      if (activeData != null) {
        logsViewController.activeData = null;
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    // Enter: open detail panel for selected log
    if (event.logicalKey == LogicalKeyboardKey.enter) {
      if (activeData != null && node.hasPrimaryFocus) {
        logsViewController.openLogDetail(activeData);
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    // E / Shift+E: next or previous error
    if (event.logicalKey == LogicalKeyboardKey.keyE &&
        !isMetaOrCtrl &&
        !HardwareKeyboard.instance.isAltPressed) {
      if (!state.canJumpBetweenErrors) return KeyEventResult.ignored;
      focusError(
        state,
        forward: !HardwareKeyboard.instance.isShiftPressed,
        select: true,
      );
      return KeyEventResult.handled;
    }

    if (event.logicalKey == LogicalKeyboardKey.arrowDown ||
        event.logicalKey == LogicalKeyboardKey.arrowUp) {
      final isDown = event.logicalKey == LogicalKeyboardKey.arrowDown;
      int targetVisualIndex;

      if (activeData == null) {
        targetVisualIndex = isDown ? 0 : state.rowCount - 1;
      } else {
        final currentVisualIndex = state.idToVisualIndex[activeData.id];
        if (currentVisualIndex == null) return KeyEventResult.ignored;

        targetVisualIndex = isDown
            ? currentVisualIndex + 1
            : currentVisualIndex - 1;
        if (targetVisualIndex < 0 || targetVisualIndex >= state.rowCount) {
          return KeyEventResult.handled;
        }
      }

      final nextEntry = primaryLogOf(state.rowAt(targetVisualIndex));
      if (nextEntry == null) return KeyEventResult.ignored;

      _select(nextEntry);

      _scrollToLog(
        nextEntry.id,
        alignment: 0.5,
        duration: const Duration(milliseconds: 200),
      );

      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  void _select(ISpectLogData entry) {
    if (logsViewController.detailData != null) {
      logsViewController.selectAndFollowDetail(entry);
    } else {
      logsViewController.activeData = entry;
    }
  }

  // --- Error navigation ---

  static const _rowScrollDuration = Duration(milliseconds: 250);

  String? _focusedErrorId;
  String? _lastActiveId;
  String? _lastSearchQuery;

  /// Lets search mark the current row again.
  void clearFocusedError() => _focusedErrorId = null;

  /// Scrolls to the next error below, or above when not [forward], and marks
  /// its row. With [select] the row also becomes the selected log.
  ///
  /// The search starts from the marked or selected row while it is on screen
  /// or still being scrolled to, and from the top of the viewport otherwise.
  void focusError(
    LogsViewState state, {
    required bool forward,
    required bool select,
  }) {
    final row = state.errorRowFrom(
      _errorSearchStart(state, forward: forward),
      forward: forward,
    );
    final entry = row == null ? null : primaryLogOf(state.rowAt(row));
    if (row == null || entry == null) return;
    _focusedErrorId = entry.id;
    if (select) _select(entry);
    _onStateChanged();
    scrollToLog(entry.id);
    _errorJumpTimer?.cancel();
    _errorJumpTimer = Timer(_rowScrollDuration, () => _errorJumpTimer = null);
  }

  /// Place of the focused error among the error rows of [state], counted from
  /// one, or null when no error is focused.
  int? focusedErrorPosition(LogsViewState state) {
    final row = state.idToVisualIndex[_focusedErrorId];
    if (row == null) return null;
    final index = binarySearch(state.errorRows, row);
    return index < 0 ? null : index + 1;
  }

  int _errorSearchStart(LogsViewState state, {required bool forward}) {
    final visible = listController.isAttached
        ? listController.unobstructedVisibleRange
        : null;
    final top = visible?.first ?? 0;
    final bottom = visible?.last ?? state.rowCount - 1;
    final currentId = _focusedErrorId ?? logsViewController.activeData?.id;
    final current = state.idToVisualIndex[currentId];
    if (current != null &&
        (_errorJumpTimer != null || (current >= top && current <= bottom))) {
      return current;
    }
    return forward ? top - 1 : top;
  }

  /// Marks [row] as the current one when it holds the focused error, and keeps
  /// search from marking a second one.
  SearchMatchState rowMatchState(
    SearchMatchState searchState, {
    required int row,
    required LogsViewState state,
  }) {
    final errorRow = state.idToVisualIndex[_focusedErrorId];
    if (errorRow == null) return searchState;
    if (errorRow == row) return SearchMatchState.focused;
    return searchState == SearchMatchState.focused
        ? SearchMatchState.match
        : searchState;
  }

  void scrollToLog(String logId) {
    try {
      _scrollToLog(logId, alignment: 0.3, duration: _rowScrollDuration);
    } on Object catch (error, stackTrace) {
      ISpect.logger.handle(exception: error, stackTrace: stackTrace);
    }
  }

  void _scrollToLog(
    String logId, {
    required double alignment,
    required Duration duration,
  }) {
    final row = rowOf(logId);
    if (row == null) return;
    if (SemanticsBinding.instance.disableAnimations) {
      listController.jumpToItem(
        index: row,
        scrollController: logsScrollController,
        alignment: alignment,
      );
      return;
    }
    unawaited(
      listController.animateToItem(
        index: () => rowOf(logId),
        scrollController: logsScrollController,
        alignment: alignment,
        duration: (_) => duration,
        curve: (_) => Curves.easeOutCubic,
      ),
    );
  }

  // --- Expanded requests ---

  final _expandedRequestIds = <String>{};

  /// Whether the row standing for [transactions] shows its details, which it
  /// does when any of them was expanded.
  bool isRequestExpanded(List<NetworkTransaction> transactions) =>
      transactions.any((tx) => _expandedRequestIds.contains(tx.request.id));

  /// Remembers whether the row standing for [transactions] shows its details.
  void setRequestExpanded(
    List<NetworkTransaction> transactions, {
    required bool isExpanded,
  }) {
    if (isExpanded) {
      _expandedRequestIds.add(transactions.last.request.id);
    } else {
      _expandedRequestIds.removeAll(transactions.map((tx) => tx.request.id));
    }
  }

  // --- Helper methods ---

  /// Applies column sorting if needed. Cached by input identity, generation,
  /// column, and direction.
  List<ISpectLogData> applySortingIfNeeded(List<ISpectLogData> entries) {
    final column = logsViewController.sortColumn;
    if (column == LogSortColumn.time) return entries;

    final generation = logsViewController.outputGeneration;
    final direction = logsViewController.sortDirection;

    if (identical(_lastSortInput, entries) &&
        _sortedEntriesGeneration == generation &&
        _lastSortColumn == column &&
        _lastSortDirection == direction &&
        _cachedSortedEntries != null) {
      return _cachedSortedEntries!;
    }

    final sorted = logsViewController.applySorting(entries);
    _cachedSortedEntries = sorted;
    _lastSortInput = entries;
    _sortedEntriesGeneration = generation;
    _lastSortColumn = column;
    _lastSortDirection = direction;
    return sorted;
  }

  // --- Relative time timer ---

  /// Advances every five seconds while relative timestamps are shown, so
  /// only the rows listening to it re-render instead of the whole screen.
  final ValueNotifier<int> relativeTimeTick = ValueNotifier<int>(0);

  void _onControllerChanged() {
    final activeId = logsViewController.activeData?.id;
    if (activeId != _lastActiveId) {
      _lastActiveId = activeId;
      if (activeId != _focusedErrorId) _focusedErrorId = null;
    }
    final searchQuery = logsViewController.filter.searchQuery;
    if (searchQuery != _lastSearchQuery) {
      _lastSearchQuery = searchQuery;
      _focusedErrorId = null;
    }
    if (logsViewController.useRelativeTime) {
      _relativeTimeTimer ??= Timer.periodic(
        const Duration(seconds: 5),
        (_) => relativeTimeTick.value++,
      );
    } else {
      _relativeTimeTimer?.cancel();
      _relativeTimeTimer = null;
    }
    _onStateChanged();
  }

  void _onSearchFocusChanged() {
    if (searchFocusNode.hasFocus || !keyboardFocusNode.canRequestFocus) return;
    final scope = keyboardFocusNode.enclosingScope;
    final focusFellBackToScope =
        scope != null && identical(FocusManager.instance.primaryFocus, scope);
    if (focusFellBackToScope) keyboardFocusNode.requestFocus();
  }

  // --- Live tail ---

  bool get _isUserScrolling =>
      logsScrollController.hasClients &&
      logsScrollController.position.userScrollDirection != ScrollDirection.idle;

  /// Follows the newest log, or reports it when the user reads another part of
  /// the list. Logs that the active filters hide are ignored.
  void checkForNewLogs(
    List<ISpectLogData> logs, {
    required VoidCallback onMount,
  }) {
    final newestId = logs.lastOrNull?.id;
    final previousId = newestLogId;
    if (newestId == previousId) return;
    newestLogId = newestId;
    if (newestId == null || previousId == null) {
      updateScrollState();
      return;
    }
    final isAnyShown = logs.reversed
        .takeWhile((log) => log.id != previousId)
        .any((log) => rowOf(log.id) != null);
    if (!isAnyShown) return;
    if (liveTailActive.value && !_isUserScrolling) {
      WidgetsBinding.instance.addPostFrameCallback((_) => onMount());
    } else {
      hasNewLogs.value = true;
    }
  }
}
