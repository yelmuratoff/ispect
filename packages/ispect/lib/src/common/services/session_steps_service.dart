import 'dart:collection';

import 'package:collection/collection.dart';
import 'package:ispect/ispect.dart';

/// A row of the steps view.
sealed class StepsRow {
  const StepsRow({required this.logIds});

  /// The entries that the row stands for.
  final List<String> logIds;

  /// Identifies the row while the list changes.
  String get key;
}

/// The screen that the rows below it happened on.
final class StepsScreenRow extends StepsRow {
  const StepsScreenRow({
    required this.name,
    required this.start,
    required this.duration,
    required super.logIds,
    this.step,
    this.number,
    this.firstLogId,
    this.isReturn = false,
  });

  /// The route name, or null when the route has none.
  final String? name;
  final DateTime start;

  /// The time until the next screen or the last step.
  final Duration duration;

  /// The navigation that led here, or null when no step tells about it.
  final SessionStep? step;
  final int? number;
  final String? firstLogId;

  /// Whether the user came back to the screen.
  final bool isReturn;

  @override
  String get key => step?.logId ?? 'screen-$firstLogId';
}

/// One step, or the same step several times in a row.
final class StepsEntryRow extends StepsRow {
  const StepsEntryRow({
    required this.step,
    required this.number,
    required this.offset,
    required super.logIds,
  });

  final SessionStep step;

  /// The number of the first step of the row.
  final int number;

  /// The time since the screen opened, or null when no screen is known.
  final Duration? offset;

  int get repeats => logIds.length;

  @override
  String get key => step.logId;
}

/// The steps that the viewer shows, with the entries they came from.
final class SessionStepList {
  SessionStepList._(this.steps, this.rows, this._logs)
    : screenCount = {
        for (final row in rows)
          if (row is StepsScreenRow) row.name,
      }.length,
      _rowByKey = {for (final (index, row) in rows.indexed) row.key: index},
      _rowByLogId = {
        for (final (index, row) in rows.indexed)
          for (final id in row.logIds) id: index,
      };

  final List<SessionStep> steps;

  /// [steps] under the screens they happened on.
  final List<StepsRow> rows;

  /// How many different screens [rows] name.
  final int screenCount;

  final Map<String, ISpectLogData> _logs;
  final Map<String, int> _rowByKey;
  final Map<String, int> _rowByLogId;

  ISpectLogData? logOf(String id) => _logs[id];

  int? rowOf(String logId) => _rowByLogId[logId];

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

/// Derives a [SessionStepList] from the logs that the viewer shows.
class SessionStepsService {
  /// Equal steps closer than this share a row.
  static const repeatWindow = Duration(seconds: 2);

  static const _unnamedRoute = 'Unknown';

  SessionStepList? _cached;
  List<ISpectLogData>? _cachedLogs;
  List<ISpectLogData>? _cachedSource;
  int _generation = -1;

  SessionStepList build(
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
    final logs = {for (final log in filtered) log.id: log};
    final steps = SessionSteps.of(filtered);
    return _cached = SessionStepList._(
      List.unmodifiable(steps),
      List.unmodifiable(_rowsOf(steps, logs)),
      logs,
    );
  }

  static List<StepsRow> _rowsOf(
    List<SessionStep> steps,
    Map<String, ISpectLogData> logs,
  ) {
    final unnamedVisits = _unnamedVisitsOf(logs.values);
    final sections = <_Section>[];
    var nextUnnamed = 0;
    DateTime? unnamedSince;

    for (final (index, step) in steps.indexed) {
      while (nextUnnamed < unnamedVisits.length &&
          !unnamedVisits[nextUnnamed].isAfter(step.time)) {
        unnamedSince = unnamedVisits[nextUnnamed++];
      }
      final number = index + 1;
      final log = logs[step.logId];
      if (step.kind == SessionStepKind.navigation) {
        unnamedSince = null;
        final entry = log == null ? null : routeEntryOf(log);
        sections.add(
          _Section(
            isScreen: true,
            isReturn: entry?.opened == false,
            route: entry?.to,
            start: step.time,
            step: step,
            number: number,
          ),
        );
        continue;
      }
      final route = log == null ? null : _routeOfTap(log);
      final current = sections.lastOrNull;
      if (route != null && route != _unnamedRoute) {
        if (route != current?.route || unnamedSince != null) {
          unnamedSince = null;
          sections.add(
            _Section(isScreen: true, route: route, start: step.time),
          );
        }
      } else if (unnamedSince != null) {
        sections.add(_Section(isScreen: true, start: unnamedSince));
        unnamedSince = null;
      } else if (current == null) {
        sections.add(_Section(isScreen: false, start: step.time));
      }
      sections.last.add(step, number);
    }

    return [
      for (final (index, section) in sections.indexed) ...[
        if (section.isScreen)
          StepsScreenRow(
            name: _redact(section.route),
            start: section.start,
            duration:
                (sections.elementAtOrNull(index + 1)?.start ?? section.lastTime)
                    .difference(section.start),
            step: section.step,
            number: section.number,
            isReturn: section.isReturn,
            firstLogId: section.entries.firstOrNull?.steps.first.logId,
            logIds: [?section.step?.logId],
          ),
        for (final entry in section.entries)
          StepsEntryRow(
            step: entry.steps.first,
            number: entry.number,
            offset: section.isScreen
                ? entry.steps.first.time.difference(section.start)
                : null,
            logIds: [for (final step in entry.steps) step.logId],
          ),
      ],
    ];
  }

  /// When the app went to a screen whose route has no name.
  static List<DateTime> _unnamedVisitsOf(Iterable<ISpectLogData> logs) => [
    for (final log in logs)
      if (routeEntryOf(log) case (to: null, opened: _)) log.time,
  ]..sort();

  static String? _routeOfTap(ISpectLogData log) {
    if (log.key != ISpectLogType.userAction.key) return null;
    final meta = log.additionalData?[TraceKeys.meta];
    final route = meta is Map ? meta['route'] : null;
    return route is String && route.isNotEmpty ? route : null;
  }

  static String? _redact(String? name) {
    if (name == null || !ISpectRedaction.enabled) return name;
    try {
      final redacted = ISpectRedaction.resolveService().redactForExport(name);
      return redacted is String ? redacted : defaultPlaceholder;
    } on Object {
      return defaultPlaceholder;
    }
  }
}

final class _Section {
  _Section({
    required this.isScreen,
    required this.start,
    this.isReturn = false,
    this.route,
    this.step,
    this.number,
  }) : lastTime = start;

  final bool isScreen;
  final bool isReturn;
  final String? route;
  final DateTime start;
  final SessionStep? step;
  final int? number;
  final entries = <({int number, List<SessionStep> steps})>[];
  DateTime lastTime;

  void add(SessionStep step, int number) {
    final previous = entries.lastOrNull?.steps.last;
    if (previous != null &&
        previous.kind == step.kind &&
        previous.text == step.text &&
        previous.isFailure == step.isFailure &&
        step.time.difference(previous.time) <=
            SessionStepsService.repeatWindow) {
      entries.last.steps.add(step);
    } else {
      entries.add((number: number, steps: [step]));
    }
    lastTime = step.time;
  }
}
