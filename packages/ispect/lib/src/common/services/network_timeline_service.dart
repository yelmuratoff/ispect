import 'dart:collection';
import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:ispect/src/common/services/network_transaction_service.dart';
import 'package:ispect/src/common/utils/severity_bar.dart';
import 'package:ispectify/ispectify.dart';

/// Requests, WebSocket frames and database queries on one compressed scale.
final class NetworkTimeline {
  NetworkTimeline._({
    required this.requests,
    required this.webSocket,
    required this.database,
    required this.webSocketErrors,
    required this.databaseErrors,
    required this.gaps,
    required List<(int, double)> knots,
    this.origin,
    this.end,
  }) : _knots = knots;

  /// Requests in start order.
  final List<TimelineRequest> requests;
  final List<TimelineMark> webSocket;
  final List<TimelineMark> database;

  /// How many marks of [webSocket] are errors.
  final int webSocketErrors;

  /// How many marks of [database] are errors.
  final int databaseErrors;

  /// Idle spans that are collapsed on the scale, in time order.
  final List<TimelineGap> gaps;

  /// The time at position 0, or null when the timeline is empty.
  final DateTime? origin;

  /// The latest time on the scale, or null when the timeline is empty.
  final DateTime? end;

  final List<(int, double)> _knots;

  late final Map<String, int> _rowById = {
    for (final (index, request) in requests.indexed)
      for (final log in [
        request.transaction.request,
        request.transaction.response,
        request.transaction.error,
      ])
        if (log != null) log.id: index,
  };

  /// How many of [requests] failed.
  late final int errorCount = requests
      .where((request) => request.status == TimelineStatus.error)
      .length;

  /// The folders that every path in [requests] starts with, or an empty
  /// string when they share fewer than two.
  late final String sharedPath = _sharedPathOf({
    for (final request in requests) request.path,
  });

  static String _sharedPathOf(Set<String> paths) {
    if (paths.length < 2) return '';
    List<String>? shared;
    for (final path in paths) {
      final segments = path.split('/');
      final folders = segments.sublist(0, segments.length - 1);
      final limit = math.min(shared?.length ?? folders.length, folders.length);
      var length = 0;
      while (length < limit &&
          (shared == null || shared[length] == folders[length])) {
        length++;
      }
      shared = folders.sublist(0, length);
    }
    return shared == null || shared.length < 3 ? '' : shared.join('/');
  }

  /// The index in [requests] of the request that the log [id] belongs to.
  int? rowOf(String id) => _rowById[id];

  /// One log of [matches] per request row, in row order.
  List<ISpectLogData> matchesInRowOrder(List<ISpectLogData> matches) {
    final byRow = SplayTreeMap<int, ISpectLogData>();
    for (final match in matches) {
      final row = rowOf(match.id);
      if (row != null) byRow.putIfAbsent(row, () => match);
    }
    return byRow.values.toList(growable: false);
  }

  /// Where [time] falls on the scale, from 0 to 1.
  double positionOf(DateTime time) =>
      _positionIn(_knots, time.microsecondsSinceEpoch);

  static double _positionIn(List<(int, double)> knots, int time) {
    if (knots.isEmpty) return 0;
    if (time <= knots.first.$1) return knots.first.$2;
    if (time >= knots.last.$1) return knots.last.$2;
    var low = 0;
    var high = knots.length - 1;
    while (high - low > 1) {
      final middle = (low + high) >> 1;
      if (knots[middle].$1 <= time) {
        low = middle;
      } else {
        high = middle;
      }
    }
    final (startTime, startPosition) = knots[low];
    final (endTime, endPosition) = knots[high];
    return startPosition +
        (endPosition - startPosition) *
            (time - startTime) /
            (endTime - startTime);
  }
}

/// How a request on the timeline ended.
enum TimelineStatus { success, error, pending }

/// One request and the place of its bar.
final class TimelineRequest {
  TimelineRequest._({
    required this.transaction,
    required this.start,
    required this.duration,
    required this.isCut,
    required this.from,
    required this.to,
    required this.gapBefore,
  });

  final NetworkTransaction transaction;
  final DateTime start;

  /// The real duration, or null while the request is pending.
  final Duration? duration;

  /// Whether the bar is shorter than the time the request took.
  final bool isCut;
  final double from;
  final double to;

  /// The time without a running request before this one, when it is long
  /// enough to be collapsed.
  final Duration? gapBefore;

  late final String method = transaction.method ?? 'HTTP';

  late final String path = _pathOf(transaction.url ?? '');

  late final int? statusCode = transaction.statusCode;

  late final String? grpcStatus = transaction.grpcStatus;

  late final TimelineStatus status = transaction.isPending
      ? TimelineStatus.pending
      : transaction.isError || (statusCode ?? 0) >= 400
      ? TimelineStatus.error
      : TimelineStatus.success;

  late final String? networkRuleAction =
      switch (transaction.networkRule?['action']) {
        final String action => action,
        _ => null,
      };

  static final _origin = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.\-]*://[^/]*');

  static String _pathOf(String url) {
    final query = url.indexOf('?');
    final base = query < 0 ? url : url.substring(0, query);
    final path = base.replaceFirst(_origin, '');
    return path.isEmpty ? '/' : path;
  }
}

/// A WebSocket frame or a database query.
final class TimelineMark {
  const TimelineMark._({
    required this.time,
    required this.log,
    required this.at,
    required this.isError,
  });

  final DateTime time;
  final ISpectLogData log;
  final double at;
  final bool isError;
}

/// An idle span that the scale collapses.
final class TimelineGap {
  const TimelineGap._({
    required this.start,
    required this.length,
    required this.from,
    required this.to,
  });

  final DateTime start;
  final Duration length;
  final double from;
  final double to;
}

/// Builds a [NetworkTimeline] from the logs that the viewer shows.
class NetworkTimelineService {
  static const idleThreshold = Duration(seconds: 2);
  static const maxBarDuration = Duration(seconds: 10);
  static const gapWidth = 0.04;
  static const _maxGapShare = 0.8;

  NetworkTimeline? _cached;
  List<ISpectLogData>? _cachedLogs;
  List<ISpectLogData>? _cachedSource;
  int _generation = -1;

  /// Places the requests, frames and queries of [filtered] on a timeline.
  ///
  /// Requests are assembled from [source], which also gives the newest entry
  /// that a pending request runs to.
  NetworkTimeline build(
    List<ISpectLogData> filtered, {
    required List<ISpectLogData> source,
    int generation = 0,
  }) {
    final cached = _cached;
    if (cached != null &&
        _generation == generation &&
        identical(filtered, _cachedLogs) &&
        identical(source, _cachedSource)) {
      return cached;
    }
    _cachedLogs = filtered;
    _cachedSource = source;
    _generation = generation;
    return _cached = _build(filtered, source);
  }

  NetworkTimeline _build(
    List<ISpectLogData> filtered,
    List<ISpectLogData> source,
  ) {
    DateTime? newest;
    for (final log in source) {
      if (newest == null || log.time.isAfter(newest)) newest = log.time;
    }

    final entries = NetworkTransactionService()
        .getGroupedEntries(filtered, 0, source: source)
        .entries;
    final drafts = <_Draft>[
      for (final entry in entries)
        if (entry is NetworkTransaction) _draftOf(entry, newest!),
    ];
    mergeSort<_Draft>(drafts, compare: (a, b) => a.start.compareTo(b.start));

    final webSocket = <ISpectLogData>[];
    final database = <ISpectLogData>[];
    for (final log in filtered) {
      final category = log.additionalData?[TraceKeys.category];
      final key = log.key ?? '';
      if (category == TraceCategoryIds.ws || key.startsWith('ws-')) {
        webSocket.add(log);
      } else if (category == TraceCategoryIds.db || key.startsWith('db-')) {
        database.add(log);
      }
    }
    int byTime(ISpectLogData a, ISpectLogData b) => a.time.compareTo(b.time);
    mergeSort<ISpectLogData>(webSocket, compare: byTime);
    mergeSort<ISpectLogData>(database, compare: byTime);

    final spans = <(DateTime, DateTime)>[
      for (final draft in drafts) (draft.start, draft.barEnd),
      for (final log in webSocket) (log.time, log.time),
      for (final log in database) (log.time, log.time),
    ]..sort((a, b) => a.$1.compareTo(b.$1));

    final busy = <(DateTime, DateTime)>[];
    for (final (start, end) in spans) {
      if (busy.isEmpty || start.difference(busy.last.$2) > idleThreshold) {
        busy.add((start, end));
      } else if (end.isAfter(busy.last.$2)) {
        busy.last = (busy.last.$1, end);
      }
    }

    final gapCount = math.max(0, busy.length - 1);
    final share = gapCount == 0
        ? 0.0
        : math.min(gapWidth, _maxGapShare / gapCount);
    var busyTime = 0;
    for (final (start, end) in busy) {
      busyTime += end.difference(start).inMicroseconds;
    }
    final linearShare = 1 - gapCount * share;

    final knots = <(int, double)>[];
    final gaps = <TimelineGap>[];
    var position = 0.0;
    for (final (index, (start, end)) in busy.indexed) {
      if (index > 0) {
        final idleFrom = busy[index - 1].$2;
        gaps.add(
          TimelineGap._(
            start: idleFrom,
            length: start.difference(idleFrom),
            from: position,
            to: position + share,
          ),
        );
        position += share;
      }
      knots.add((start.microsecondsSinceEpoch, position));
      if (busyTime > 0) {
        position +=
            linearShare * end.difference(start).inMicroseconds / busyTime;
      }
      position = math.min(position, 1);
      knots.add((end.microsecondsSinceEpoch, position));
    }

    double at(DateTime time) =>
        NetworkTimeline._positionIn(knots, time.microsecondsSinceEpoch);

    final requests = <TimelineRequest>[];
    DateTime? lastEnd;
    for (final draft in drafts) {
      final idle = lastEnd == null
          ? Duration.zero
          : draft.start.difference(lastEnd);
      if (lastEnd == null || draft.end.isAfter(lastEnd)) lastEnd = draft.end;
      requests.add(
        TimelineRequest._(
          transaction: draft.transaction,
          start: draft.start,
          duration: draft.duration,
          isCut: draft.isCut,
          from: at(draft.start),
          to: at(draft.barEnd),
          gapBefore: idle > idleThreshold ? idle : null,
        ),
      );
    }

    List<TimelineMark> marks(List<ISpectLogData> logs) => [
      for (final log in logs)
        TimelineMark._(
          time: log.time,
          log: log,
          at: at(log.time),
          isError: classifySeverity(log) == LogSeverity.error,
        ),
    ];

    int errorsIn(List<TimelineMark> marks) =>
        marks.where((mark) => mark.isError).length;

    final webSocketMarks = marks(webSocket);
    final databaseMarks = marks(database);

    return NetworkTimeline._(
      requests: List.unmodifiable(requests),
      webSocket: List.unmodifiable(webSocketMarks),
      database: List.unmodifiable(databaseMarks),
      webSocketErrors: errorsIn(webSocketMarks),
      databaseErrors: errorsIn(databaseMarks),
      gaps: List.unmodifiable(gaps),
      knots: knots,
      origin: busy.isEmpty ? null : busy.first.$1,
      end: busy.isEmpty ? null : busy.last.$2,
    );
  }

  /// When [transaction] was sent, also when only its result was logged.
  static DateTime startOf(NetworkTransaction transaction) {
    final request = transaction.request;
    final onlyResult =
        identical(request, transaction.response) ||
        identical(request, transaction.error);
    if (!onlyResult) return request.time;
    return request.time.subtract(_durationOf(transaction) ?? Duration.zero);
  }

  static Duration? _durationOf(NetworkTransaction transaction) {
    final reported = transaction.isPending ? null : transaction.duration;
    return reported == null || !reported.isNegative ? reported : Duration.zero;
  }

  static _Draft _draftOf(NetworkTransaction transaction, DateTime newest) {
    final isPending = transaction.isPending;
    final duration = _durationOf(transaction);
    final start = startOf(transaction);
    var elapsed = isPending
        ? newest.difference(start)
        : duration ?? Duration.zero;
    if (elapsed.isNegative) elapsed = Duration.zero;
    final isCut = elapsed > maxBarDuration;
    return (
      transaction: transaction,
      start: start,
      duration: duration,
      isCut: isCut,
      end: start.add(elapsed),
      barEnd: start.add(isCut ? maxBarDuration : elapsed),
    );
  }
}

typedef _Draft = ({
  NetworkTransaction transaction,
  DateTime start,
  Duration? duration,
  bool isCut,
  DateTime end,
  DateTime barEnd,
});
