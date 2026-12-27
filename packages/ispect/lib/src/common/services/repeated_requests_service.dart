import 'package:collection/collection.dart';
import 'package:ispect/src/common/observers/transition.dart';
import 'package:ispect/src/common/services/network_timeline_service.dart';
import 'package:ispect/src/common/services/network_transaction_service.dart';
import 'package:ispectify/ispectify.dart';

/// The same call made many times within a few seconds.
final class RepeatedRequestFinding {
  RepeatedRequestFinding._({
    required this.method,
    required this.host,
    required this.path,
    required this.operation,
    required this.screen,
    required this.span,
    required this.requests,
  });

  final String method;
  final String host;

  /// The path with every id segment replaced by `{id}`.
  final String path;

  /// The GraphQL operation name, or null for other requests.
  final String? operation;

  /// The screen shown before the first call, when route logs tell it.
  final String? screen;

  /// The time between the starts of the first and the last call.
  final Duration span;

  /// The calls in start order.
  final List<NetworkTransaction> requests;

  int get count => requests.length;
}

typedef _Call = ({NetworkTransaction transaction, DateTime start});

typedef _Screen = ({DateTime time, String? name});

/// Finds the requests of the viewer's logs that are sent too often.
class RepeatedRequestsService {
  static const minCalls = 5;
  static const window = Duration(seconds: 3);

  static final _queryStart = RegExp('[?#]');
  static final _routeTypeSuffix = RegExp(
    r' \((?:Page|Popup|Modal|Other|Null)\)$',
  );
  static final _destinationTitles = [
    for (final type in const [
      TransitionType.push,
      TransitionType.pop,
      TransitionType.replace,
    ])
      '${type.title} | ',
  ];

  final _operations = Expando<(String?,)>();

  List<RepeatedRequestFinding>? _cached;
  List<ISpectLogData>? _cachedLogs;
  List<ISpectLogData>? _cachedSource;
  int _generation = -1;

  RepeatedRequestFinding? _narrowed;
  List<ISpectLogData>? _narrowedFrom;
  List<ISpectLogData> _narrowedLogs = const [];

  /// The findings among the requests of [filtered], oldest first.
  ///
  /// Requests are assembled from [source], which also holds the route logs
  /// that name the screen.
  List<RepeatedRequestFinding> find(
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
    return _cached = _find(filtered, source);
  }

  /// The finding of [findings] that continues [previous], if any.
  RepeatedRequestFinding? continuationOf(
    RepeatedRequestFinding previous,
    List<RepeatedRequestFinding> findings,
  ) {
    final ids = {for (final request in previous.requests) request.requestId};
    return findings.firstWhereOrNull(
      (finding) =>
          finding.requests.any((request) => ids.contains(request.requestId)),
    );
  }

  /// The entries of [filtered] that belong to the requests of [finding].
  List<ISpectLogData> logsOf(
    RepeatedRequestFinding finding,
    List<ISpectLogData> filtered,
  ) {
    if (identical(finding, _narrowed) && identical(filtered, _narrowedFrom)) {
      return _narrowedLogs;
    }
    final ids = {
      for (final transaction in finding.requests)
        for (final log in [
          transaction.request,
          transaction.response,
          transaction.error,
        ])
          if (log != null) log.id,
    };
    _narrowed = finding;
    _narrowedFrom = filtered;
    return _narrowedLogs = List.unmodifiable(
      filtered.where((log) => ids.contains(log.id)),
    );
  }

  List<RepeatedRequestFinding> _find(
    List<ISpectLogData> filtered,
    List<ISpectLogData> source,
  ) {
    final entries = NetworkTransactionService()
        .getGroupedEntries(filtered, 0, source: source)
        .entries;
    final endpoints = <(String, String, String), List<_Call>>{};
    for (final entry in entries) {
      if (entry is! NetworkTransaction) continue;
      final method = entry.method;
      final url = entry.url;
      if (method == null || url == null) continue;
      final (:host, :path) = _splitUrl(url);
      (endpoints[(method, host, path)] ??= []).add((
        transaction: entry,
        start: NetworkTimelineService.startOf(entry),
      ));
    }

    List<_Screen>? screens;
    final found = <(DateTime, RepeatedRequestFinding)>[];
    for (final MapEntry(key: (method, host, path), value: calls)
        in endpoints.entries) {
      if (calls.length < minCalls) continue;
      final operations = <String?, List<_Call>>{};
      for (final call in calls) {
        (operations[_operationOf(call.transaction.request)] ??= []).add(call);
      }
      for (final MapEntry(key: operation, value: same) in operations.entries) {
        mergeSort<_Call>(same, compare: (a, b) => a.start.compareTo(b.start));
        for (final burst in _burstsOf(same)) {
          final start = burst.first.start;
          found.add((
            start,
            RepeatedRequestFinding._(
              method: method,
              host: host,
              path: path,
              operation: operation,
              screen: _screenAt(screens ??= _screensOf(source), start),
              span: burst.last.start.difference(start),
              requests: List.unmodifiable([
                for (final call in burst) call.transaction,
              ]),
            ),
          ));
        }
      }
    }
    mergeSort<(DateTime, RepeatedRequestFinding)>(
      found,
      compare: (a, b) => a.$1.compareTo(b.$1),
    );
    return List.unmodifiable([for (final (_, finding) in found) finding]);
  }

  static Iterable<List<_Call>> _burstsOf(List<_Call> calls) sync* {
    int? from;
    var to = 0;
    for (var first = 0; first + minCalls <= calls.length; first++) {
      final last = first + minCalls - 1;
      if (calls[last].start.difference(calls[first].start) > window) continue;
      if (from != null && first > to) {
        yield calls.sublist(from, to + 1);
        from = null;
      }
      from ??= first;
      to = last;
    }
    if (from != null) yield calls.sublist(from, to + 1);
  }

  String? _operationOf(ISpectLogData request) => (_operations[request] ??= (
    graphqlOperationName(NetworkLogRenderer.requestPayload(request)?.body),
  )).$1;

  static ({String host, String path}) _splitUrl(String url) {
    final bare = url.split(_queryStart).first;
    final schemeEnd = bare.indexOf('://');
    if (schemeEnd < 0) {
      return (host: '', path: NetworkPathPattern.normalize(bare));
    }
    final rest = bare.substring(schemeEnd + 3);
    final pathStart = rest.indexOf('/');
    if (pathStart < 0) return (host: rest, path: '/');
    return (
      host: rest.substring(0, pathStart),
      path: NetworkPathPattern.normalize(rest.substring(pathStart)),
    );
  }

  static List<_Screen> _screensOf(List<ISpectLogData> source) {
    final screens = <_Screen>[];
    for (final log in source) {
      if (log.key != ISpectLogType.route.key) continue;
      final line = log.messageText.split('\n').first;
      if (!_destinationTitles.any(line.startsWith)) continue;
      final arrow = line.lastIndexOf(' → ');
      if (arrow < 0) continue;
      final name = line.substring(arrow + 3).replaceFirst(_routeTypeSuffix, '');
      screens.add((time: log.time, name: name == 'Unknown' ? null : name));
    }
    mergeSort<_Screen>(screens, compare: (a, b) => a.time.compareTo(b.time));
    return screens;
  }

  static String? _screenAt(List<_Screen> screens, DateTime time) =>
      screens.lastWhereOrNull((screen) => !screen.time.isAfter(time))?.name;
}
