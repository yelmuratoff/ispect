import 'dart:collection';

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/managers/filter_manager.dart';
import 'package:ispect/src/common/services/network_transaction_service.dart';
import 'package:ispect/src/common/services/repeated_logs_service.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/controllers/log_rows.dart';
import 'package:ispect/src/features/log_viewer/controllers/log_tallies.dart';
import 'package:ispect/src/features/log_viewer/controllers/logs_screen_controller.dart';

/// Everything the logs list needs to render one frame, derived from the raw
/// history snapshot by [LogsViewPipeline.compute].
final class LogsViewState {
  const LogsViewState({
    required this.totalCount,
    required this.filtered,
    required this.sorted,
    required this.grouped,
    required this.isReversed,
    required this.isHighlightMode,
    required this.searchMatches,
    required this.headerCounts,
    required this.logTypeKeys,
    required this.idToVisualIndex,
    required this.timeGaps,
    required this.canJumpBetweenErrors,
  });

  /// Size of the raw snapshot the state was derived from.
  final int totalCount;

  /// Entries that pass the active filters (search excluded in highlight mode).
  final List<ISpectLogData> filtered;

  /// [filtered] in the order the desktop table sorts by; identical to
  /// [filtered] when the time column is active.
  final List<ISpectLogData> sorted;

  /// [sorted] with HTTP request/response/error triples folded into
  /// [NetworkTransaction] rows, runs of identical logs into [RepeatedLogs]
  /// rows and runs of identical requests into [RepeatedRequests] rows, or null
  /// when every row is a single log of [sorted].
  /// A transaction stays whole when only some of its entries pass the active
  /// filter.
  final List<Object>? grouped;

  /// Whether the list renders newest-first through index inversion.
  final bool isReversed;

  /// Whether search highlights matches instead of filtering them.
  final bool isHighlightMode;

  /// Matches in visual order, one per row, or null outside highlight mode.
  final List<ISpectLogData>? searchMatches;

  final LogHeaderCounts headerCounts;
  final LogTypeKeysResult logTypeKeys;

  /// Log id to the index of the row that displays it, for both flat and
  /// grouped layouts.
  final Map<String, int> idToVisualIndex;

  /// Time between a row and the row above it, keyed by the index of the lower
  /// row. Empty unless the list is ordered by time.
  final Map<int, Duration> timeGaps;

  /// Whether the list shows an error among logs of other severities.
  final bool canJumpBetweenErrors;

  bool get isFiltered => filtered.length != totalCount;

  int get rowCount => grouped?.length ?? sorted.length;

  Object rowAt(int visualIndex) {
    final rows = grouped ?? sorted;
    return rows[isReversed ? rows.length - 1 - visualIndex : visualIndex];
  }

  /// The closest error row after [start], or before it when not [forward].
  ///
  /// The search continues from the other end of the list and reaches [start]
  /// last, so null means that no row is an error.
  int? errorRowFrom(int start, {required bool forward}) {
    for (var step = 1; step <= rowCount; step++) {
      final index = (forward ? start + step : start - step) % rowCount;
      if (isErrorRow(rowAt(index))) return index;
    }
    return null;
  }
}

/// Turns the raw history snapshot into a [LogsViewState].
///
/// Owns the caches that make repeated builds cheap: the ordered-matches list
/// and the id-to-row index are rebuilt only when their inputs change identity
/// or the filter generation advances.
final class LogsViewPipeline {
  LogsViewPipeline({
    required LogsScreenController screen,
    NetworkTransactionService? transactionService,
  }) : _screen = screen,
       _transactionService = transactionService ?? NetworkTransactionService();

  /// The shortest time between two rows that [LogsViewState.timeGaps] reports.
  static const minTimeGap = Duration(seconds: 10);

  final LogsScreenController _screen;
  final NetworkTransactionService _transactionService;
  final _repeatedLogsService = RepeatedLogsService();
  final _logTypeKeyTally = LogTypeKeyTally();
  final _headerTally = LogHeaderTally();

  Map<String, int> _idToVisualIndex = const {};
  Map<int, Duration> _timeGaps = const {};
  List<ISpectLogData>? _lastVisualIndexInput;
  int _lastVisualIndexGeneration = -1;
  List<Object>? _lastVisualIndexGrouped;
  bool _lastVisualIndexReversed = false;

  List<ISpectLogData>? _lastRawMatches;
  Map<String, int>? _lastMatchesVisualIndex;
  List<ISpectLogData> _orderedMatchesCache = const [];

  ISpectViewController get _view => _screen.logsViewController;

  /// Row index currently displaying [id], or null when it is not on screen.
  int? visualIndexOf(String id) => _idToVisualIndex[id];

  /// Derives the state for [logs].
  ///
  /// With [hasCustomRows] repeated logs stay separate and time gaps are left
  /// out, because a host `logBuilder` receives a single log and owns the look
  /// of the list.
  LogsViewState compute(
    List<ISpectLogData> logs, {
    bool hasCustomRows = false,
  }) {
    final isHighlightMode = _view.searchMode == SearchMode.highlight;
    final filtered = isHighlightMode
        ? _view.applyFiltersWithoutSearch(logs)
        : _view.applyCurrentFilters(logs);
    final sorted = _screen.applySortingIfNeeded(filtered);
    final isReversed = _view.isNewestFirst;
    final transactions = _view.groupHttpLogs
        ? _transactionService
              .getGroupedEntries(sorted, _view.outputGeneration, source: logs)
              .entries
        : null;
    final isTimeline = !hasCustomRows && _view.sortColumn == LogSortColumn.time;
    final groupRepeats = _view.groupRepeatedLogs && isTimeline;
    final grouped = groupRepeats
        ? _groupRepeats(sorted, transactions)
        : transactions;

    _updateVisualIndexes(sorted, grouped: grouped, isReversed: isReversed);
    final headerCounts = _headerTally.update(logs, filter: _view.filter);

    return LogsViewState(
      totalCount: logs.length,
      filtered: filtered,
      sorted: sorted,
      grouped: grouped,
      isReversed: isReversed,
      isHighlightMode: isHighlightMode,
      searchMatches: isHighlightMode
          ? _searchMatches(
              sorted,
              isReversed: isReversed,
              isGrouped: grouped != null,
            )
          : null,
      headerCounts: headerCounts,
      logTypeKeys: _logTypeKeyTally.update(
        logs,
        excludedKeys: _view.settings.disabledLogTypes,
      ),
      idToVisualIndex: _idToVisualIndex,
      timeGaps: isTimeline ? _timeGaps : const {},
      canJumpBetweenErrors:
          headerCounts.errors > 0 &&
          _view.severityFilter == null &&
          (isHighlightMode || filtered.any(isErrorRow)),
    );
  }

  List<Object>? _groupRepeats(
    List<ISpectLogData> sorted,
    List<Object>? transactions,
  ) {
    final rows = _repeatedLogsService.group(
      transactions ?? sorted,
      _view.outputGeneration,
    );
    return identical(rows, sorted) ? null : rows;
  }

  List<ISpectLogData> _searchMatches(
    List<ISpectLogData> sorted, {
    required bool isReversed,
    required bool isGrouped,
  }) {
    final matches = _view.findSearchMatches(sorted);
    if ((!isReversed && !isGrouped) || matches.isEmpty) return matches;
    if (!identical(matches, _lastRawMatches) ||
        !identical(_idToVisualIndex, _lastMatchesVisualIndex)) {
      _orderedMatchesCache = isGrouped
          ? _oneMatchPerRow(matches)
          : matches.reversed.toList();
      _lastRawMatches = matches;
      _lastMatchesVisualIndex = _idToVisualIndex;
    }
    return _orderedMatchesCache;
  }

  List<ISpectLogData> _oneMatchPerRow(List<ISpectLogData> matches) {
    final matchByRow = SplayTreeMap<int, ISpectLogData>();
    for (final match in matches) {
      final row = _idToVisualIndex[match.id];
      if (row != null) matchByRow.putIfAbsent(row, () => match);
    }
    return matchByRow.values.toList(growable: false);
  }

  void _updateVisualIndexes(
    List<ISpectLogData> sorted, {
    required List<Object>? grouped,
    required bool isReversed,
  }) {
    final generation = _view.outputGeneration;
    if (identical(sorted, _lastVisualIndexInput) &&
        generation == _lastVisualIndexGeneration &&
        identical(grouped, _lastVisualIndexGrouped) &&
        isReversed == _lastVisualIndexReversed) {
      return;
    }

    final visualIndexes = <String, int>{};
    if (grouped case final entries?) {
      for (var visualIndex = 0; visualIndex < entries.length; visualIndex++) {
        final dataIndex = isReversed
            ? entries.length - 1 - visualIndex
            : visualIndex;
        for (final log in logsInRow(entries[dataIndex])) {
          visualIndexes[log.id] = visualIndex;
        }
      }
    } else {
      for (var visualIndex = 0; visualIndex < sorted.length; visualIndex++) {
        final entry = _screen.getEntryAtVisualIndex(sorted, visualIndex);
        visualIndexes[entry.id] = visualIndex;
      }
    }

    _idToVisualIndex = visualIndexes;
    _timeGaps = _findTimeGaps(grouped ?? sorted, isReversed: isReversed);
    _lastVisualIndexInput = sorted;
    _lastVisualIndexGeneration = generation;
    _lastVisualIndexGrouped = grouped;
    _lastVisualIndexReversed = isReversed;
  }

  static Map<int, Duration> _findTimeGaps(
    List<Object> rows, {
    required bool isReversed,
  }) {
    final gaps = <int, Duration>{};
    DateTime? lastLogTime;
    for (final (index, row) in rows.indexed) {
      final logs = logsInRow(row);
      final gap = lastLogTime == null
          ? Duration.zero
          : logs.first.time.difference(lastLogTime);
      if (gap >= minTimeGap) {
        gaps[isReversed ? rows.length - index : index] = gap;
      }
      for (final log in logs) {
        if (lastLogTime == null || log.time.isAfter(lastLogTime)) {
          lastLogTime = log.time;
        }
      }
    }
    return gaps;
  }
}
