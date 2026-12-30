import 'package:ispect/ispect.dart';

/// The steps that the viewer shows, with the entries they came from.
final class SessionStepList {
  SessionStepList._(this.steps, this._logs)
    : _rows = {for (final (row, step) in steps.indexed) step.logId: row};

  final List<SessionStep> steps;
  final Map<String, ISpectLogData> _logs;
  final Map<String, int> _rows;

  ISpectLogData? logOf(String id) => _logs[id];

  int? rowOf(String id) => _rows[id];

  /// The time between the step at [row] and the one before it, or null when it
  /// is shorter than [atLeast].
  Duration? gapBefore(int row, {required Duration atLeast}) {
    if (row == 0) return null;
    final gap = steps[row].time.difference(steps[row - 1].time);
    return gap >= atLeast ? gap : null;
  }

  /// The [matches] that are steps, in the order of their rows.
  List<ISpectLogData> matchesInRowOrder(List<ISpectLogData> matches) => [
    for (final match in matches)
      if (_rows.containsKey(match.id)) match,
  ]..sort((a, b) => _rows[a.id]!.compareTo(_rows[b.id]!));
}

/// Derives a [SessionStepList] from the logs that the viewer shows.
class SessionStepsService {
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
    return _cached = SessionStepList._(
      List.unmodifiable(SessionSteps.of(filtered)),
      {for (final log in filtered) log.id: log},
    );
  }
}
