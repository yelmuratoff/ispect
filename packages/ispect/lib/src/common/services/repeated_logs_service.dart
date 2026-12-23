import 'package:collection/collection.dart';
import 'package:ispectify/ispectify.dart';

/// Identical logs that follow each other in the list, shown as one row.
final class RepeatedLogs {
  const RepeatedLogs(this.entries);

  /// The logs behind the row, oldest first. Holds at least two.
  final List<ISpectLogData> entries;

  ISpectLogData get first => entries.first;

  ISpectLogData get latest => entries.last;

  int get count => entries.length;
}

/// Identical successful requests that follow each other, shown as one row.
final class RepeatedRequests {
  const RepeatedRequests(this.transactions);

  /// The requests behind the row, oldest first. Holds at least two.
  final List<NetworkTransaction> transactions;

  NetworkTransaction get first => transactions.first;

  NetworkTransaction get latest => transactions.last;

  int get count => transactions.length;

  /// The shortest and longest duration, or null when none was reported.
  ({Duration shortest, Duration longest})? get durationRange {
    final durations = [for (final tx in transactions) ?tx.duration]..sort();
    if (durations.isEmpty) return null;
    return (shortest: durations.first, longest: durations.last);
  }
}

/// Folds runs of identical logs into [RepeatedLogs] rows and runs of identical
/// requests into [RepeatedRequests] rows.
final class RepeatedLogsService {
  /// A request that takes this long always keeps its own row.
  static const slowRequestThreshold = Duration(seconds: 1);

  static const _foldableMethods = {'GET', 'HEAD'};

  static const _volatileKeys = {
    TraceKeys.durationMs,
    TraceKeys.correlationId,
    TraceKeys.transactionId,
  };

  static const _payloadEquality = DeepCollectionEquality();

  final _comparisons = Expando<({ISpectLogData first, bool isRepeat})>();

  List<Object>? _cachedInput;
  List<Object> _cachedRows = const [];
  int _generation = -1;

  /// Returns [rows] with every run of identical logs replaced by one
  /// [RepeatedLogs] and every run of identical requests by one
  /// [RepeatedRequests], or [rows] itself when nothing repeats.
  List<Object> group(List<Object> rows, int generation) {
    if (identical(rows, _cachedInput) && generation == _generation) {
      return _cachedRows;
    }
    _cachedInput = rows;
    _generation = generation;
    return _cachedRows = _group(rows);
  }

  List<Object> _group(List<Object> rows) {
    final grouped = <Object>[];
    var start = 0;
    while (start < rows.length) {
      final first = rows[start];
      var end = start + 1;
      if (first is ISpectLogData) {
        while (end < rows.length && _isRepeat(first, rows[end])) {
          end++;
        }
      } else if (end < rows.length && rows[end] is NetworkTransaction) {
        final request = _foldableRequest(first);
        while (request != null &&
            end < rows.length &&
            _foldableRequest(rows[end]) == request) {
          end++;
        }
      }
      grouped.add(
        end - start == 1 ? first : _fold(first, rows.getRange(start, end)),
      );
      start = end;
    }
    return grouped.length == rows.length ? rows : grouped;
  }

  static Object _fold(Object first, Iterable<Object> run) =>
      first is NetworkTransaction
      ? RepeatedRequests(List.unmodifiable(run.cast<NetworkTransaction>()))
      : RepeatedLogs(List.unmodifiable(run.cast<ISpectLogData>()));

  static ({String method, String url, int? statusCode})? _foldableRequest(
    Object row,
  ) {
    if (row is! NetworkTransaction || !row.isSuccess) return null;
    final method = row.method?.toUpperCase();
    final url = row.url;
    if (method == null || url == null) return null;
    if (!_foldableMethods.contains(method)) return null;
    final statusCode = row.statusCode;
    if (statusCode != null && statusCode >= 400) return null;
    if (row.response?.traceSlow ?? false) return null;
    final duration = row.duration;
    if (duration != null && duration >= slowRequestThreshold) return null;
    return (method: method, url: url, statusCode: statusCode);
  }

  bool _isRepeat(ISpectLogData first, Object next) {
    if (next is! ISpectLogData) return false;
    final known = _comparisons[next];
    if (known != null && identical(known.first, first)) return known.isRepeat;
    final isRepeat = _hasSameContent(first, next);
    _comparisons[next] = (first: first, isRepeat: isRepeat);
    return isRepeat;
  }

  static bool _hasSameContent(ISpectLogData first, ISpectLogData next) =>
      !first.isHttpLog &&
      next.key == first.key &&
      next.logLevel == first.logLevel &&
      next.messageText == first.messageText &&
      next.exceptionText == first.exceptionText &&
      next.errorText == first.errorText &&
      next.stackTraceText == first.stackTraceText &&
      next.isError == first.isError &&
      next.traceSlow == first.traceSlow &&
      _hasSamePayload(first.additionalData, next.additionalData);

  static bool _hasSamePayload(
    Map<String, dynamic>? first,
    Map<String, dynamic>? next,
  ) =>
      identical(first, next) ||
      _payloadEquality.equals(_stablePayload(first), _stablePayload(next));

  static Map<String, Object?> _stablePayload(Map<String, dynamic>? data) => {
    for (final MapEntry(:key, :value)
        in data?.entries ?? const <MapEntry<String, dynamic>>[])
      if (!_volatileKeys.contains(key))
        key: key == TraceKeys.meta && value is Map
            ? ({...value}..remove(NetworkJsonKeys.metrics))
            : value,
  };
}
