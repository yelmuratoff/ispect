import 'package:ispectify/src/models/data.dart';
import 'package:ispectify/src/network/network_json_keys.dart';
import 'package:ispectify/src/network/network_log_renderer.dart';
import 'package:ispectify/src/trace/trace_category_ids.dart';
import 'package:ispectify/src/trace/trace_keys.dart';

/// Groups a correlated HTTP or gRPC request with its response or error.
///
/// Used by the UI layer to display network logs as unified transactions
/// instead of separate entries.
class NetworkTransaction {
  const NetworkTransaction({
    required this.requestId,
    required this.request,
    this.response,
    this.error,
  });

  /// The shared correlation ID linking these logs.
  final String requestId;

  /// The originating request log.
  final ISpectLogData request;

  /// The response log, if the request completed successfully.
  final ISpectLogData? response;

  /// The error log, if the request failed.
  final ISpectLogData? error;

  /// Duration from request to response/error, or `null` if still pending.
  Duration? get duration {
    // v5: check trace durationMs first
    final respDurationMs = _metaInt(response, TraceKeys.durationMs) ??
        _metaInt(error, TraceKeys.durationMs);
    if (respDurationMs != null) {
      return Duration(milliseconds: respDurationMs);
    }
    // Fallback: time difference
    final responseTime =
        response == null ? null : captureISpectLogDataForEgress(response!).time;
    final errorTime =
        error == null ? null : captureISpectLogDataForEgress(error!).time;
    final end = responseTime ?? errorTime;
    if (end == null) return null;
    return end.difference(captureISpectLogDataForEgress(request).time);
  }

  /// Whether no response or error has been received yet.
  bool get isPending => response == null && error == null;

  /// Whether the request completed with a response (no error).
  bool get isSuccess => response != null && error == null;

  /// Whether the request resulted in an error.
  bool get isError => error != null;

  /// HTTP status code from response or error, if available.
  int? get statusCode {
    final code = _traceMeta(response)?[NetworkJsonKeys.statusCode] ??
        _traceMeta(error)?[NetworkJsonKeys.statusCode];
    if (code is int) return code;
    // v4 fallback: flat additionalData
    final responseData = response == null
        ? null
        : captureISpectLogDataForEgress(response!).additionalData;
    final errorData = error == null
        ? null
        : captureISpectLogDataForEgress(error!).additionalData;
    final responseCode = responseData?['statusCode'];
    if (responseCode is int) return responseCode;
    final errorCode = errorData?['statusCode'];
    return errorCode is int ? errorCode : null;
  }

  /// The ISpect rule that made or delayed the result, with its `id`, `name`
  /// and `action`, or `null` when no rule did.
  Map<String, Object?>? get networkRule {
    final rule = _traceMeta(response)?[NetworkJsonKeys.networkRule] ??
        _traceMeta(error)?[NetworkJsonKeys.networkRule];
    return rule is Map<String, dynamic> ? rule : null;
  }

  /// HTTP status reason phrase (e.g. `No Content`), if reported.
  String? get statusMessage =>
      _nonEmptyString(_responseField(NetworkJsonKeys.statusMessage)) ??
      _nonEmptyString(_errorResponse?[NetworkJsonKeys.statusMessage]);

  /// Media type of the request body (e.g. `application/json`), if reported.
  String? get requestContentType =>
      _nonEmptyString(_requestField(NetworkJsonKeys.contentType));

  /// Request body size in bytes, if reported.
  int? get requestContentLength =>
      _positiveInt(_requestField(NetworkJsonKeys.contentLength));

  /// Response body size in bytes, if reported.
  int? get responseContentLength =>
      _positiveInt(_responseField(NetworkJsonKeys.contentLength));

  /// Whether this is a gRPC call.
  bool get isGrpc =>
      captureISpectLogDataForEgress(request)
          .additionalData?[TraceKeys.category] ==
      TraceCategoryIds.grpc;

  /// The status name of a finished gRPC call, such as `OK`, or `null`.
  String? get grpcStatus {
    if (!isGrpc) return null;
    final status =
        _traceMeta(response)?['grpcStatus'] ?? _traceMeta(error)?['grpcStatus'];
    return _nonEmptyString(status);
  }

  /// HTTP method from the request, or `gRPC` for a gRPC call.
  String? get method {
    if (isGrpc) return 'gRPC';
    final additionalData =
        captureISpectLogDataForEgress(request).additionalData;
    // v5: trace operation field
    final op = additionalData?[TraceKeys.operation];
    if (op is String) return op;
    // v4 fallback
    final method = additionalData?['method'];
    return method is String ? method : null;
  }

  /// Request URL.
  String? get url {
    final displayUrl = NetworkLogRenderer.displayUrl(request);
    if (displayUrl != null) return displayUrl;
    final additionalData =
        captureISpectLogDataForEgress(request).additionalData;
    final url = additionalData?['url'];
    return url is String ? url : null;
  }

  /// Returns a copy with updated response or error.
  NetworkTransaction copyWith({
    ISpectLogData? response,
    ISpectLogData? error,
  }) =>
      NetworkTransaction(
        requestId: requestId,
        request: request,
        response: response ?? this.response,
        error: error ?? this.error,
      );

  /// The error log's embedded response sub-map, if present.
  Map<String, dynamic>? get _errorResponse {
    final resp =
        _dataMap(error, NetworkJsonKeys.errorData)?[NetworkJsonKeys.response];
    return resp is Map<String, dynamic> ? resp : null;
  }

  /// Extract trace meta map from a log entry.
  static Map<String, dynamic>? _traceMeta(ISpectLogData? log) {
    final meta = log == null
        ? null
        : captureISpectLogDataForEgress(log).additionalData?[TraceKeys.meta];
    return meta is Map<String, dynamic> ? meta : null;
  }

  /// A data sub-map nested inside a log's trace [meta] envelope, keyed by
  /// [NetworkJsonKeys.requestData] / [NetworkJsonKeys.responseData] / etc.
  static Map<String, dynamic>? _dataMap(ISpectLogData? log, String key) {
    final v = _traceMeta(log)?[key];
    return v is Map<String, dynamic> ? v : null;
  }

  Object? _requestField(String key) =>
      _dataMap(request, NetworkJsonKeys.requestData)?[key];

  Object? _responseField(String key) =>
      _dataMap(response, NetworkJsonKeys.responseData)?[key];

  /// Extract int from trace envelope.
  static int? _metaInt(ISpectLogData? log, String key) {
    final v = log == null
        ? null
        : captureISpectLogDataForEgress(log).additionalData?[key];
    return v is int ? v : null;
  }

  static String? _nonEmptyString(Object? v) =>
      v is String && v.isNotEmpty ? v : null;

  static int? _positiveInt(Object? v) {
    final n = v is int ? v : (v is String ? int.tryParse(v) : null);
    return n != null && n > 0 ? n : null;
  }
}
