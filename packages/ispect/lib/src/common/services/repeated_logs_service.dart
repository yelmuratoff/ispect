import 'package:collection/collection.dart';
import 'package:ispect/src/common/extensions/datetime.dart';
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

extension RepeatTimeExtension on ISpectLogData {
  /// The time of this log, with its date when the run from [first] to [latest]
  /// spans several days.
  String timeWithin(ISpectLogData first, ISpectLogData latest) => [
    if (first.time.toFormattedString() != latest.time.toFormattedString())
      time.toFormattedString(),
    formattedTime,
  ].join(' ');
}

/// Folds runs of identical logs into [RepeatedLogs] rows and runs of identical
/// requests into [RepeatedRequests] rows.
///
/// Requests are identical when the method, URL, status, captured bodies and the
/// ISpect network rule that changed them match. Only `GET` and `HEAD` requests
/// and unary gRPC calls are folded.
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
      } else if (first is NetworkTransaction) {
        while (end < rows.length && _isRepeatedRequest(first, rows[end])) {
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

  static ({
    String method,
    String url,
    int? statusCode,
    String? grpcStatus,
    Object? ruleId,
    Object? ruleAction,
  })?
  _foldableRequest(NetworkTransaction row) {
    if (!row.isSuccess) return null;
    final method = row.method?.toUpperCase();
    final url = row.url;
    if (method == null || url == null) return null;
    final isFoldable = row.isGrpc
        ? _isUnaryCall(row.request)
        : _foldableMethods.contains(method);
    if (!isFoldable) return null;
    final statusCode = row.statusCode;
    if (statusCode != null && statusCode >= 400) return null;
    if (row.response?.traceSlow ?? false) return null;
    final duration = row.duration;
    if (duration != null && duration >= slowRequestThreshold) return null;
    final rule = row.networkRule;
    return (
      method: method,
      url: url,
      statusCode: statusCode,
      grpcStatus: row.grpcStatus,
      ruleId: rule?['id'],
      ruleAction: rule?['action'],
    );
  }

  bool _isRepeat(ISpectLogData first, Object next) =>
      next is ISpectLogData &&
      _compareOnce(first, next, () => _hasSameContent(first, next));

  bool _isRepeatedRequest(NetworkTransaction first, Object next) {
    if (next is! NetworkTransaction) return false;
    final request = _foldableRequest(first);
    if (request == null || _foldableRequest(next) != request) return false;
    final firstResponse = first.response;
    final nextResponse = next.response;
    if (firstResponse == null || nextResponse == null) return false;
    if (first.isGrpc) {
      return _compareOnce(
        firstResponse,
        nextResponse,
        () =>
            _hasSameMessage(first.request, next.request) &&
            _hasSameMessage(firstResponse, nextResponse),
      );
    }
    return _compareOnce(
      firstResponse,
      nextResponse,
      () =>
          _hasSameBody(
            first.request,
            next.request,
            NetworkJsonKeys.requestData,
          ) &&
          _hasSameBody(
            firstResponse,
            nextResponse,
            NetworkJsonKeys.responseData,
          ),
    );
  }

  bool _compareOnce(
    ISpectLogData first,
    ISpectLogData next,
    bool Function() compare,
  ) {
    final known = _comparisons[next];
    if (known != null && identical(known.first, first)) return known.isRepeat;
    final isRepeat = compare();
    _comparisons[next] = (first: first, isRepeat: isRepeat);
    return isRepeat;
  }

  static bool _hasSameBody(
    ISpectLogData first,
    ISpectLogData next,
    String payloadKey,
  ) => _payloadEquality.equals(
    _bodyOf(first, payloadKey),
    _bodyOf(next, payloadKey),
  );

  static bool _isUnaryCall(ISpectLogData log) {
    final meta = log.additionalData?[TraceKeys.meta];
    return meta is Map && meta['kind'] == 'unary';
  }

  static bool _hasSameMessage(ISpectLogData first, ISpectLogData next) =>
      _payloadEquality.equals(_messageOf(first), _messageOf(next));

  static Object? _messageOf(ISpectLogData log) {
    final meta = log.additionalData?[TraceKeys.meta];
    return meta is Map ? meta[NetworkJsonKeys.data] : null;
  }

  static Object? _bodyOf(ISpectLogData log, String payloadKey) {
    final meta = log.additionalData?[TraceKeys.meta];
    final payload = (meta is Map ? meta : log.additionalData)?[payloadKey];
    if (payload is! Map) return null;
    return payload[NetworkJsonKeys.data] ?? payload[NetworkJsonKeys.body];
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
