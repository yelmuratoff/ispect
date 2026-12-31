import 'dart:collection';
import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:ispect/src/common/services/network_transaction_service.dart';
import 'package:ispect/src/common/services/screen_visits.dart';
import 'package:ispect/src/common/utils/severity_bar.dart';
import 'package:ispectify/ispectify.dart';

/// Requests, database entries, stream messages and app errors in time order,
/// or newest first, under the screens that were open.
final class NetworkTimeline {
  NetworkTimeline._({
    required this.rows,
    required this.requests,
    this.origin,
    this.slowest,
  });

  final List<TimelineRow> rows;

  /// Requests in start order.
  final List<TimelineRequest> requests;

  /// The time that offsets count from, or null when the timeline is empty.
  final DateTime? origin;

  /// The request that took longer than any other, or null when there is
  /// nothing to compare.
  final TimelineRequest? slowest;

  late final Map<String, int> _rowByLogId = {
    for (final (index, row) in rows.indexed)
      for (final id in row.logIds) id: index,
  };

  late final Map<String, int> _rowByKey = {
    for (final (index, row) in rows.indexed) row.key: index,
  };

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

  /// The index in [rows] of the row that shows the log [id].
  int? rowOf(String id) => _rowByLogId[id];

  /// The index in [rows] of the row with [key].
  int? rowOfKey(String key) => _rowByKey[key];

  /// One log of [matches] per row, in row order.
  List<ISpectLogData> matchesInRowOrder(List<ISpectLogData> matches) {
    final byRow = SplayTreeMap<int, ISpectLogData>();
    for (final match in matches) {
      final row = rowOf(match.id);
      if (row != null) byRow.putIfAbsent(row, () => match);
    }
    return byRow.values.toList(growable: false);
  }
}

/// A row of the timeline.
sealed class TimelineRow {
  const TimelineRow({required this.key, required this.logIds});

  /// Identifies the row while the list changes.
  final String key;

  /// The entries that the row stands for.
  final List<String> logIds;
}

/// A row that heads the rows below it and can hide them.
sealed class TimelineGroup extends TimelineRow {
  const TimelineGroup({
    required super.key,
    required super.logIds,
    required this.start,
    required this.eventCount,
    required this.hidden,
    required this.isCollapsed,
  });

  /// When the screen opened or the first entry began.
  final DateTime start;

  /// How many entries the group holds, shown or not.
  final int eventCount;

  /// The entries that the group stands for while it is collapsed.
  final List<TimelineEntry> hidden;
  final bool isCollapsed;

  /// How many of the [hidden] entries failed.
  int get hiddenErrorCount => hidden.map((entry) => entry.errorCount).sum;
}

/// The screen that was open during the rows below it.
final class TimelineScreen extends TimelineGroup {
  TimelineScreen._({
    required super.key,
    required this.visit,
    required super.start,
    required this.dataAfter,
    required super.eventCount,
    required super.hidden,
    required super.isCollapsed,
  }) : super(
         logIds: [visit.log.id, for (final entry in hidden) ...entry.logIds],
       );

  final ScreenVisit visit;

  /// The time from the opening of the screen until its first requests and
  /// queries ended, or null when they did not all end or began too late.
  final Duration? dataAfter;

  static String _keyOf(ScreenVisit visit) => 'screen-${visit.log.id}';
}

/// The start of entries that no new screen explains.
final class TimelineBurst extends TimelineGroup {
  TimelineBurst._({
    required super.key,
    required super.start,
    required super.eventCount,
    required this.duration,
    required super.hidden,
    required super.isCollapsed,
  }) : super(logIds: [for (final entry in hidden) ...entry.logIds]);

  final Duration duration;
}

/// A time without any entry of the timeline.
final class TimelinePause extends TimelineRow {
  const TimelinePause._({required super.key, required this.length})
    : super(logIds: const []);

  final Duration length;
}

/// Where a bar begins and ends, from 0 to 1.
typedef TimelineBar = ({double from, double to, bool isCut});

/// A row for something that happened.
sealed class TimelineEntry extends TimelineRow {
  const TimelineEntry({
    required super.key,
    required super.logIds,
    required this.start,
    required this.duration,
    required this.bar,
  });

  final DateTime start;

  /// The real duration, or null when it is not known.
  final Duration? duration;

  /// The place of the bar, or null when the entry took no time or is outside
  /// the scale.
  final TimelineBar? bar;

  /// How many failures the row stands for.
  int get errorCount;
}

/// How a request on the timeline ended.
enum TimelineStatus { success, error, pending }

/// One request.
final class TimelineRequest extends TimelineEntry {
  TimelineRequest._({
    required this.transaction,
    required super.start,
    required super.duration,
    required super.bar,
    this.operationLog,
  }) : super(
         key: transaction.request.id,
         logIds: [
           for (final log in {
             transaction.request,
             ?transaction.response,
             ?transaction.error,
             ?operationLog,
           })
             log.id,
         ],
       );

  final NetworkTransaction transaction;

  /// The entry of the GraphQL operation that the request carried out.
  final ISpectLogData? operationLog;

  /// The GraphQL operation name in the request body.
  late final String? operationName = _operationNameOf(transaction);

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

  @override
  int get errorCount => status == TimelineStatus.error ? 1 : 0;

  static final _origin = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.\-]*://[^/]*');

  static String? _operationNameOf(NetworkTransaction transaction) =>
      transaction.method?.toUpperCase() == 'POST'
      ? graphqlOperationName(
          NetworkLogRenderer.requestPayload(transaction.request)?.body,
        )
      : null;

  static String _pathOf(String url) {
    final query = url.indexOf('?');
    final base = query < 0 ? url : url.substring(0, query);
    final path = base.replaceFirst(_origin, '');
    return path.isEmpty ? '/' : path;
  }
}

/// Where a [TimelineEvent] comes from.
enum TimelineSource { database, webSocket, sse, graphql, appError }

/// One entry that is not a request.
final class TimelineEvent extends TimelineEntry {
  TimelineEvent._({
    required this.log,
    required this.source,
    required super.start,
    required super.duration,
    required super.bar,
    this.isNested = false,
    String? text,
  }) : _text = text,
       super(key: log.id, logIds: [log.id]);

  final ISpectLogData log;
  final TimelineSource source;
  final String? _text;

  /// Whether the row belongs to the [TimelineRun] above it.
  final bool isNested;

  late final bool isError = classifySeverity(log) == LogSeverity.error;

  @override
  int get errorCount => isError ? 1 : 0;

  /// The state that a WebSocket connection went into and its address, or null
  /// for any other entry.
  late final ({String state, String address})? connection = _connectionOf(log);

  late final String text =
      _text ??
      (source == TimelineSource.sse ? _sseTextOf(log, isNested) : null) ??
      _textOf(log);

  static final _spaces = RegExp(r'\s+');
  static final _beforeHost = RegExp(
    r'^(?:[a-zA-Z][a-zA-Z0-9+.\-]*://)?(?:[^/?#]*@)?',
  );
  static final _afterPath = RegExp(r'/?(?:[?#].*)?$');

  static ({String state, String address})? _connectionOf(ISpectLogData log) {
    if (log.key != ISpectLogType.wsState.key) return null;
    final meta = log.additionalData?[TraceKeys.meta];
    final state = meta is Map ? meta['state'] : null;
    if (state is! String || state.isEmpty) return null;
    final url = log.additionalData?[TraceKeys.target];
    return (
      state: state,
      address: url is String
          ? url.replaceFirst(_beforeHost, '').replaceFirst(_afterPath, '')
          : '',
    );
  }

  static String? _sseTextOf(ISpectLogData log, bool isNested) {
    final name = isNested ? _eventNameOf(log) : null;
    if (name != null) return name;
    final operation = log.additionalData?[TraceKeys.operation];
    final url = log.additionalData?[TraceKeys.target];
    return operation is String && url is String
        ? '$operation ${TimelineRequest._pathOf(url)}'
        : null;
  }

  static String? _eventNameOf(ISpectLogData log) {
    final type = _eventTypeOf(log);
    if (type == null) return null;
    final id = log.additionalData?[TraceKeys.key];
    return id is String && id.isNotEmpty ? '$type · $id' : type;
  }

  static String? _eventTypeOf(ISpectLogData log) {
    final meta = log.additionalData?[TraceKeys.meta];
    final type = meta is Map ? meta['eventType'] : null;
    return type is String && type.isNotEmpty ? type : null;
  }

  static String _textOf(ISpectLogData log) {
    final meta = log.additionalData?[TraceKeys.meta];
    final statement = meta is Map ? meta['statement'] : null;
    if (statement is String && statement.trim().isNotEmpty) {
      return statement.trim().replaceAll(_spaces, ' ');
    }
    final lines = log.messageText
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty);
    final target = lines.firstWhereOrNull((line) => line.startsWith('→ '));
    return target?.substring(2) ?? lines.firstOrNull ?? '';
  }
}

/// Messages of one kind, or equal entries, with nothing between them.
final class TimelineRun extends TimelineEntry {
  TimelineRun._({
    required this.logs,
    required this.source,
    required this.repeatedText,
    required this.isExpanded,
    required super.start,
    required super.duration,
    required super.bar,
  }) : super(
         key: _keyOf(logs),
         logIds: isExpanded ? const [] : [for (final log in logs) log.id],
       );

  final List<ISpectLogData> logs;
  final TimelineSource source;

  /// What every entry says, or null when the entries are messages.
  final String? repeatedText;

  /// Whether the entries follow as rows of their own.
  final bool isExpanded;

  @override
  int get errorCount => isError && !isExpanded ? logs.length : 0;

  bool get isError => source == TimelineSource.appError;

  static String _keyOf(List<ISpectLogData> logs) => 'run-${logs.first.id}';
}

/// Builds a [NetworkTimeline] from the logs that the viewer shows.
class NetworkTimelineService {
  static const idleThreshold = Duration(seconds: 2);
  static const maxBarDuration = Duration(seconds: 10);
  static const _operationSlack = Duration(milliseconds: 10);
  static const _maxErrorLength = 200;

  static final _lineBreaks = RegExp(r'[\r\n]+');

  NetworkTimeline? _cached;
  List<ISpectLogData>? _cachedLogs;
  List<ISpectLogData>? _cachedSource;
  Set<String>? _cachedExpanded;
  Set<String>? _cachedCollapsed;
  bool? _cachedNewestFirst;
  int _generation = -1;

  /// Puts the requests, messages, queries and errors of [filtered] in time
  /// order.
  ///
  /// Requests are assembled from [source], which also gives the screens and
  /// the newest entry that a pending request runs to. The entries of a
  /// [TimelineRun] whose key is in [expanded] get rows of their own, and a
  /// [TimelineGroup] whose key is in [collapsed] hides its rows.
  ///
  /// With [isNewestFirst] the newest group and its newest entry come first.
  NetworkTimeline build(
    List<ISpectLogData> filtered, {
    required List<ISpectLogData> source,
    Set<String> expanded = const {},
    Set<String> collapsed = const {},
    bool isNewestFirst = false,
    int generation = 0,
  }) {
    final cached = _cached;
    if (cached != null &&
        _generation == generation &&
        identical(filtered, _cachedLogs) &&
        identical(source, _cachedSource) &&
        identical(expanded, _cachedExpanded) &&
        identical(collapsed, _cachedCollapsed) &&
        isNewestFirst == _cachedNewestFirst) {
      return cached;
    }
    _cachedLogs = filtered;
    _cachedSource = source;
    _cachedExpanded = expanded;
    _cachedCollapsed = collapsed;
    _cachedNewestFirst = isNewestFirst;
    _generation = generation;
    return _cached = _build(
      filtered,
      source,
      expanded: expanded,
      collapsed: collapsed,
      isNewestFirst: isNewestFirst,
    );
  }

  static NetworkTimeline _build(
    List<ISpectLogData> filtered,
    List<ISpectLogData> source, {
    required Set<String> expanded,
    required Set<String> collapsed,
    required bool isNewestFirst,
  }) {
    final sections = _sectionsOf(_draftsOf(filtered, source));
    if (sections.isEmpty) {
      return NetworkTimeline._(rows: const [], requests: const []);
    }
    final origin = sections.first.opened?.start ?? sections.first.start;
    final layout = _RowLayout(
      scale: _scaleOf(sections),
      expandedRuns: expanded,
      collapsedGroups: collapsed,
      isNewestFirst: isNewestFirst,
    );
    final requests = [
      for (final section in sections)
        for (final draft in section.drafts)
          ...layout.entriesOf(section, draft).whereType<TimelineRequest>(),
    ];
    return NetworkTimeline._(
      rows: List.unmodifiable(layout.rowsOf(sections)),
      requests: List.unmodifiable(requests),
      origin: origin,
      slowest: _slowestOf(requests),
    );
  }

  static List<_Draft> _draftsOf(
    List<ISpectLogData> filtered,
    List<ISpectLogData> source,
  ) {
    DateTime? newest;
    for (final log in source) {
      if (newest == null || log.time.isAfter(newest)) newest = log.time;
    }
    final visits = ScreenVisits.of(source);
    final grouped = NetworkTransactionService()
        .getGroupedEntries(filtered, 0, source: source)
        .entries;
    final drafts = <_Draft>[];
    final errors = <String, ISpectLogData>{};
    for (final entry in grouped) {
      if (entry is NetworkTransaction) {
        drafts.add(_RequestDraft(entry, newest: newest!, visits: visits));
      } else if (entry is ISpectLogData) {
        if (_sourceOf(entry) case final kind?) {
          drafts.add(_EventDraft(entry, kind, visits: visits));
        } else if (entry.isError) {
          errors[entry.id] = entry;
        }
      }
    }
    final redactor = ISpectRedaction.enabled
        ? ISpectRedaction.resolveService()
        : null;
    for (final step in SessionSteps.of(errors.values)) {
      if (step.kind != SessionStepKind.error &&
          step.kind != SessionStepKind.request) {
        continue;
      }
      final log = errors[step.logId]!;
      drafts.add(
        _EventDraft(
          log,
          TimelineSource.appError,
          visits: visits,
          errorText: step.kind == SessionStepKind.error
              ? _errorTextOf(log, step.text, redactor)
              : step.text,
        ),
      );
    }
    _joinOperations(drafts);
    mergeSort<_Draft>(drafts, compare: (a, b) => a.start.compareTo(b.start));
    return _withRunsJoined(drafts);
  }

  /// The first line of the failure in [log] when it says more than [summary],
  /// which is often only the type.
  static String _errorTextOf(
    ISpectLogData log,
    String summary,
    RedactionService? redactor,
  ) {
    final captured = captureISpectLogWithoutPayload(log);
    final traced = maskedDiagnosticField(log, TraceKeys.error);
    for (final failure in [
      captured.exceptionText,
      captured.errorText,
      traced,
    ]) {
      if (failure is! String) continue;
      final redacted = redactor == null
          ? failure
          : redactor.redactForExport(failure);
      if (redacted is! String) continue;
      final line = redacted.trim().split(_lineBreaks).first.trim();
      if (line.length > summary.length && line.startsWith(summary)) {
        return String.fromCharCodes(line.runes.take(_maxErrorLength));
      }
    }
    return summary;
  }

  static TimelineSource? _sourceOf(ISpectLogData log) {
    final category = log.additionalData?[TraceKeys.category];
    final key = log.key ?? '';
    if (category == TraceCategoryIds.ws || key.startsWith('ws-')) {
      return TimelineSource.webSocket;
    }
    if (category == TraceCategoryIds.sse || key.startsWith('sse-')) {
      return TimelineSource.sse;
    }
    if (category == TraceCategoryIds.graphql || key.startsWith('graphql-')) {
      return TimelineSource.graphql;
    }
    return category == TraceCategoryIds.db || key.startsWith('db-')
        ? TimelineSource.database
        : null;
  }

  /// Leaves one row for a GraphQL operation and the request that carried it
  /// out. A failed operation keeps its row, as its request often succeeds.
  static void _joinOperations(List<_Draft> drafts) {
    final operations = [
      for (final draft in drafts)
        if (draft is _EventDraft &&
            draft.source == TimelineSource.graphql &&
            draft.duration != null &&
            draft.isData)
          draft,
    ];
    if (operations.isEmpty) return;
    final requests = <String, List<_RequestDraft>>{};
    for (final draft in drafts.whereType<_RequestDraft>()) {
      final name = TimelineRequest._operationNameOf(draft.transaction);
      if (name != null) (requests[name] ??= []).add(draft);
    }
    final joined = <_Draft>{};
    for (final operation in operations) {
      final log = operation.logs.single;
      final from = operation.start.subtract(_operationSlack);
      final to = operation.end.add(_operationSlack);
      final request = requests[log.additionalData?[TraceKeys.target]]
          ?.firstWhereOrNull(
            (request) =>
                request.operationLog == null &&
                !request.isOpenEnded &&
                !request.start.isBefore(from) &&
                !request.end.isAfter(to),
          );
      if (request == null) continue;
      request.operationLog = log;
      joined.add(operation);
    }
    drafts.removeWhere(joined.contains);
  }

  static List<_Draft> _withRunsJoined(List<_Draft> drafts) {
    final joined = <_Draft>[];
    for (final draft in drafts) {
      final previous = joined.lastOrNull;
      if (draft is _EventDraft &&
          previous is _EventDraft &&
          previous.continuesWith(draft)) {
        previous.join(draft);
      } else {
        joined.add(draft);
      }
    }
    return joined;
  }

  static List<_Section> _sectionsOf(List<_Draft> drafts) {
    final sections = <_Section>[];
    DateTime? busyUntil;
    for (final draft in drafts) {
      final visit = draft.visit;
      final current = sections.lastOrNull;
      final previousEnd = busyUntil;
      final isNewVisit =
          current == null || !identical(current.drafts.last.visit, visit);
      if (isNewVisit && visit != null) {
        final readyAt = previousEnd != null && previousEnd.isAfter(visit.start)
            ? previousEnd
            : visit.start;
        sections.add(
          _Section(
            draft,
            opened: visit,
            pauseBefore: _pauseBetween(previousEnd, visit.start),
            pauseAfterOpening: _pauseBetween(readyAt, draft.start),
          ),
        );
      } else {
        final pause = _pauseBetween(previousEnd, draft.start);
        if (isNewVisit ||
            pause != null ||
            draft.start.difference(current.start) > maxBarDuration) {
          sections.add(
            _Section(
              draft,
              pauseBefore: pause,
              hasBurst: visit == null || pause == null,
            ),
          );
        } else {
          current.drafts.add(draft);
        }
      }
      if (previousEnd == null || draft.end.isAfter(previousEnd)) {
        busyUntil = draft.end;
      }
    }
    return sections;
  }

  static Duration? _pauseBetween(DateTime? from, DateTime to) {
    if (from == null) return null;
    final length = to.difference(from);
    return length > idleThreshold ? length : null;
  }

  /// The longest section in microseconds, which the full width stands for.
  static int _scaleOf(List<_Section> sections) {
    var known = 0;
    var open = 0;
    for (final section in sections) {
      for (final draft in section.drafts.where((draft) => draft.hasBar)) {
        known = math.max(
          known,
          draft.start.difference(section.start).inMicroseconds,
        );
        final end = draft.barEnd.difference(section.start).inMicroseconds;
        if (draft.isOpenEnded) {
          open = math.max(open, end);
        } else {
          known = math.max(known, end);
        }
      }
    }
    return known > 0 ? known : open;
  }

  static TimelineBar? _barOf(
    DateTime start,
    DateTime end, {
    required DateTime sectionStart,
    required int scale,
  }) {
    double at(DateTime time) =>
        scale == 0 ? 0 : time.difference(sectionStart).inMicroseconds / scale;
    final from = at(start);
    if (from > 1) return null;
    final isLong = end.difference(start) > maxBarDuration;
    final to = at(isLong ? start.add(maxBarDuration) : end);
    return (from: from, to: math.min(to, 1), isCut: isLong || to > 1);
  }

  static Duration? _dataAfter(ScreenVisit visit, List<_Draft> drafts) {
    if (drafts.first.start.difference(visit.start) > idleThreshold) return null;
    DateTime? last;
    for (final draft in drafts) {
      if (!draft.isData) continue;
      if (draft.isOpenEnded) return null;
      if (last == null || draft.end.isAfter(last)) last = draft.end;
    }
    return last?.difference(visit.start);
  }

  static TimelineRequest? _slowestOf(List<TimelineRequest> requests) {
    if (requests.length < 2) return null;
    TimelineRequest? slowest;
    var isTied = false;
    for (final request in requests) {
      final duration = request.duration;
      if (duration == null) continue;
      final order = duration.compareTo(slowest?.duration ?? Duration.zero);
      if (order > 0) {
        slowest = request;
        isTied = false;
      } else if (order == 0) {
        isTied = true;
      }
    }
    return isTied ? null : slowest;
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
}

/// Turns sections into rows in the order that the reader asked for.
final class _RowLayout {
  _RowLayout({
    required this.scale,
    required this.expandedRuns,
    required this.collapsedGroups,
    required this.isNewestFirst,
  });

  final int scale;
  final Set<String> expandedRuns;
  final Set<String> collapsedGroups;
  final bool isNewestFirst;

  final _entries = <_Draft, List<TimelineEntry>>{};

  Iterable<T> _ordered<T>(List<T> items) =>
      isNewestFirst ? items.reversed : items;

  /// [rows] with [pause], which came before all of them.
  List<TimelineRow> _withPause(TimelinePause? pause, List<TimelineRow> rows) =>
      pause == null
      ? rows
      : isNewestFirst
      ? [...rows, pause]
      : [pause, ...rows];

  List<TimelineRow> rowsOf(List<_Section> sections) {
    final groups = <List<_Section>>[];
    for (final section in sections) {
      if (groups.isEmpty || section.startsGroup) {
        groups.add([section]);
      } else {
        groups.last.add(section);
      }
    }
    return [
      for (final group in _ordered(groups))
        ..._withPause(group.first.pause, _rowsOfGroup(group)),
    ];
  }

  List<TimelineRow> _rowsOfGroup(List<_Section> group) {
    final visit = group.first.opened;
    if (visit == null) return _rowsOfSection(group.single, hasHeader: true);

    final key = TimelineScreen._keyOf(visit);
    final isCollapsed = collapsedGroups.contains(key);
    final header = TimelineScreen._(
      key: key,
      visit: visit,
      start: visit.start,
      dataAfter: NetworkTimelineService._dataAfter(visit, group.first.drafts),
      eventCount: group.map((section) => section.eventCount).sum,
      hidden: isCollapsed ? group.expand(_entriesOfSection).toList() : const [],
      isCollapsed: isCollapsed,
    );
    if (isCollapsed) return [header];
    return [
      header,
      for (final (index, section) in _ordered(group.indexed.toList()))
        ..._withPause(
          index == 0 ? section.pauseBelowScreen : section.pause,
          _rowsOfSection(
            section,
            hasHeader:
                section.hasBurst ||
                isNewestFirst &&
                    index + 1 < group.length &&
                    group[index + 1].hasBurst,
          ),
        ),
    ];
  }

  List<TimelineRow> _rowsOfSection(
    _Section section, {
    required bool hasHeader,
  }) {
    final entries = _entriesOfSection(section).toList();
    if (!hasHeader) return entries;
    final key = 'burst-${section.key}';
    final isCollapsed = collapsedGroups.contains(key);
    return [
      TimelineBurst._(
        key: key,
        start: section.start,
        eventCount: section.eventCount,
        duration: section.end.difference(section.start),
        hidden: isCollapsed ? entries : const [],
        isCollapsed: isCollapsed,
      ),
      if (!isCollapsed) ...entries,
    ];
  }

  Iterable<TimelineEntry> _entriesOfSection(_Section section) =>
      _ordered(section.drafts).expand((draft) => entriesOf(section, draft));

  List<TimelineEntry> entriesOf(_Section section, _Draft draft) =>
      _entries[draft] ??= _buildEntries(section, draft);

  List<TimelineEntry> _buildEntries(_Section section, _Draft draft) {
    final bar = draft.hasBar
        ? NetworkTimelineService._barOf(
            draft.start,
            draft.end,
            sectionStart: section.start,
            scale: scale,
          )
        : null;
    switch (draft) {
      case _RequestDraft(:final transaction):
        return [
          TimelineRequest._(
            transaction: transaction,
            start: draft.start,
            duration: draft.duration,
            bar: bar,
            operationLog: draft.operationLog,
          ),
        ];
      case _EventDraft(:final logs, :final source, :final errorText):
        if (logs.length == 1) {
          return [
            TimelineEvent._(
              log: logs.single,
              source: source,
              text: errorText,
              start: draft.start,
              duration: draft.duration,
              bar: bar,
            ),
          ];
        }
        final isExpanded = expandedRuns.contains(TimelineRun._keyOf(logs));
        return [
          TimelineRun._(
            logs: List.unmodifiable(logs),
            source: source,
            repeatedText: draft.repeatedText,
            isExpanded: isExpanded,
            start: draft.start,
            duration: draft.end.difference(draft.start),
            bar: bar,
          ),
          if (isExpanded)
            for (final log in _ordered(logs))
              TimelineEvent._(
                log: log,
                source: source,
                text: errorText,
                start: log.time,
                duration: null,
                bar: null,
                isNested: true,
              ),
        ];
    }
  }
}

/// The entries that share the start of the scale.
final class _Section {
  _Section(
    _Draft first, {
    this.opened,
    this.pauseBefore,
    this.pauseAfterOpening,
    this.hasBurst = false,
  }) : drafts = [first];

  final ScreenVisit? opened;
  final Duration? pauseBefore;
  final Duration? pauseAfterOpening;
  final bool hasBurst;
  final List<_Draft> drafts;

  late final String key = drafts.first.logs.first.id;

  /// The pause before the section, or before the screen that opened with it.
  late final TimelinePause? pause = switch (pauseBefore) {
    final length? => TimelinePause._(key: 'pause-$key', length: length),
    null => null,
  };

  /// The pause between the opening of the screen and the first entry.
  late final TimelinePause? pauseBelowScreen = switch (pauseAfterOpening) {
    final length? => TimelinePause._(key: 'wait-$key', length: length),
    null => null,
  };

  bool get startsGroup => opened != null || drafts.first.visit == null;

  int get eventCount => drafts.map((draft) => draft.eventCount).sum;

  DateTime get start => drafts.first.start;

  DateTime get end =>
      drafts.map((draft) => draft.end).reduce((a, b) => b.isAfter(a) ? b : a);
}

sealed class _Draft {
  _Draft({required this.start, required this.end, required this.visit});

  final DateTime start;
  DateTime end;

  /// The screen that was open at [start].
  final ScreenVisit? visit;

  List<ISpectLogData> get logs;

  int get eventCount;

  /// Whether the end says when data arrived.
  bool get isData;

  /// Whether the entry goes on for a time that says nothing about its speed.
  bool get isOpenEnded;

  /// Whether the entry has a length to draw.
  bool get hasBar;

  DateTime get barEnd {
    final longest = start.add(NetworkTimelineService.maxBarDuration);
    return end.isAfter(longest) ? longest : end;
  }
}

final class _RequestDraft extends _Draft {
  factory _RequestDraft(
    NetworkTransaction transaction, {
    required DateTime newest,
    required ScreenVisits visits,
  }) {
    final start = NetworkTimelineService.startOf(transaction);
    final duration = NetworkTimelineService._durationOf(transaction);
    final end = transaction.isPending
        ? newest
        : start.add(duration ?? Duration.zero);
    return _RequestDraft._(
      transaction,
      duration: duration,
      start: start,
      end: end.isBefore(start) ? start : end,
      visit: visits.at(start),
    );
  }

  _RequestDraft._(
    this.transaction, {
    required this.duration,
    required super.start,
    required super.end,
    required super.visit,
  });

  final NetworkTransaction transaction;
  final Duration? duration;
  ISpectLogData? operationLog;

  @override
  List<ISpectLogData> get logs => [transaction.request];

  @override
  int get eventCount => 1;

  @override
  bool get isData => !transaction.isError;

  @override
  bool get isOpenEnded => transaction.isPending;

  @override
  bool get hasBar => true;
}

final class _EventDraft extends _Draft {
  factory _EventDraft(
    ISpectLogData log,
    TimelineSource source, {
    required ScreenVisits visits,
    String? errorText,
  }) {
    final reported = switch (log.additionalData?[TraceKeys.durationMs]) {
      final num value when _hasDuration(source) && value >= 0 => Duration(
        milliseconds: value.round(),
      ),
      _ => null,
    };
    final start = log.time.subtract(reported ?? Duration.zero);
    return _EventDraft._(
      [log],
      source: source,
      duration: reported,
      start: start,
      end: log.time,
      visit: visits.at(start),
      errorText: errorText,
    );
  }

  _EventDraft._(
    this.logs, {
    required this.source,
    required this.errorText,
    required this.duration,
    required super.start,
    required super.end,
    required super.visit,
  });

  @override
  final List<ISpectLogData> logs;
  final TimelineSource source;
  final String? errorText;
  final Duration? duration;

  /// What the entry says when an equal one right after it may share its row.
  late final String? repeatedText = switch (source) {
    TimelineSource.appError => errorText,
    TimelineSource.database
        when duration == null &&
            classifySeverity(logs.first) != LogSeverity.error =>
      TimelineEvent._textOf(logs.first),
    _ => null,
  };

  late final bool _isMessage =
      switch (source) {
        TimelineSource.webSocket => logs.first.key != ISpectLogType.wsState.key,
        TimelineSource.sse =>
          _isStreamEvent || TimelineEvent._eventTypeOf(logs.first) != null,
        TimelineSource.graphql => _isStreamEvent,
        TimelineSource.database || TimelineSource.appError => false,
      } &&
      classifySeverity(logs.first) != LogSeverity.error;

  bool get _isStreamEvent =>
      switch (logs.first.additionalData?[TraceKeys.operation]) {
        final String operation =>
          operation == 'event' || operation.endsWith('.event'),
        _ => false,
      };

  static bool _hasDuration(TimelineSource source) =>
      source == TimelineSource.database || source == TimelineSource.graphql;

  /// Whether [next] belongs to the same [TimelineRun].
  bool continuesWith(_EventDraft next) {
    if (source != next.source || !identical(visit, next.visit)) return false;
    if (_isMessage || next._isMessage) return _isMessage && next._isMessage;
    final text = repeatedText;
    return text != null &&
        text == next.repeatedText &&
        next.start.difference(end) <= NetworkTimelineService.idleThreshold;
  }

  void join(_EventDraft next) {
    logs.addAll(next.logs);
    end = next.end;
  }

  @override
  int get eventCount => logs.length;

  @override
  bool get isData =>
      _hasDuration(source) &&
      !_isMessage &&
      classifySeverity(logs.first) != LogSeverity.error;

  @override
  bool get isOpenEnded => switch (source) {
    TimelineSource.webSocket || TimelineSource.sse => true,
    TimelineSource.graphql => _isMessage,
    TimelineSource.database || TimelineSource.appError => false,
  };

  @override
  bool get hasBar => duration != null || end.isAfter(start);
}
