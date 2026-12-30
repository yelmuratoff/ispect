import 'package:collection/collection.dart';
import 'package:ispectify/ispectify.dart';

/// [name] without the sensitive values that ISpect knows.
String? redactScreenName(String? name) {
  if (name == null || !ISpectRedaction.enabled) return name;
  try {
    final redacted = ISpectRedaction.resolveService().redactForExport(name);
    return redacted is String ? redacted : defaultPlaceholder;
  } on Object {
    return defaultPlaceholder;
  }
}

/// One stay on a screen, from the route log that opened it.
final class ScreenVisit {
  ScreenVisit._({
    required this.log,
    required this.isReturn,
    required String? route,
  }) : _route = route;

  final ISpectLogData log;

  /// Whether the user came back to the screen.
  final bool isReturn;

  final String? _route;

  DateTime get start => log.time;

  /// The route name, or null when the route has none.
  late final String? name = redactScreenName(_route);
}

/// The screens that the route entries of a log list tell about.
final class ScreenVisits {
  ScreenVisits._(this._visits);

  factory ScreenVisits.of(Iterable<ISpectLogData> logs) {
    final visits = <ScreenVisit>[
      for (final log in logs)
        if (routeEntryOf(log) case (:final to, :final opened))
          ScreenVisit._(log: log, isReturn: !opened, route: to),
    ];
    mergeSort<ScreenVisit>(
      visits,
      compare: (a, b) => a.start.compareTo(b.start),
    );
    return ScreenVisits._(visits);
  }

  final List<ScreenVisit> _visits;

  /// The visit that was open at [time], or null before the first one.
  ScreenVisit? at(DateTime time) {
    var low = 0;
    var high = _visits.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (_visits[middle].start.isAfter(time)) {
        high = middle;
      } else {
        low = middle + 1;
      }
    }
    return low == 0 ? null : _visits[low - 1];
  }
}
