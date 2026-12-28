import 'dart:io';

import 'package:ispectify/ispectify.dart';
import 'package:ispectify_io/src/body.dart';
import 'package:ispectify_io/src/settings.dart';

const _source = 'dart:io';
const _minErrorStatusCode = 400;
const _maxErrorStatusCode = 599;

/// The capture policy shared by every client of one override.
final class IoRecorder
    with NetworkLoggerMixin, NetworkRedactionMixin, NetworkCapturePolicyMixin {
  IoRecorder({required ISpectLogger logger, required this.settings})
      : _logger = logger;

  final ISpectLogger _logger;

  @override
  ISpectLogger get logger => _logger;

  @override
  final ISpectIoSettings settings;

  @override
  RedactionService get redactor => ISpectRedaction.resolveService();

  IoExchange start(
    String method,
    Uri uri,
    Stopwatch stopwatch, {
    required HttpClientRequest? request,
  }) =>
      IoExchange(this, method, uri, stopwatch, request);
}

/// The log entries of one request.
final class IoExchange {
  IoExchange(
    this._recorder,
    this._method,
    this._uri,
    this._stopwatch,
    this._request,
  );

  final IoRecorder _recorder;
  final String _method;
  final Uri _uri;
  final Stopwatch _stopwatch;
  final HttpClientRequest? _request;
  final String _requestId = generateTraceId();

  IoBody? _requestBody;
  bool _requestLogged = false;

  ISpectIoSettings get _settings => _recorder.settings;

  ISpectLogger get logger => _recorder.logger;

  Duration get elapsed => _stopwatch.elapsed;

  IoBody responseBody(HttpClientResponse response) {
    ContentType? type;
    var keep = false;
    _guard('response body', () {
      type = response.headers.contentType;
      if (!_recorder.captureEnabled) return;
      const compressed = HttpClientResponseCompressionState.compressed;
      if (response.compressionState == compressed) return;
      final isError = _isErrorStatus(response.statusCode);
      keep = isError ? _settings.printErrorData : _settings.printResponseData;
    });
    return IoBody(
      type: type,
      limit: _recorder.resourceLimits.maxNetworkBodyBytes,
      keep: keep,
    );
  }

  void addRequestBytes(List<int> chunk) {
    _guard('request body', () {
      (_requestBody ??= _newRequestBody()).add(chunk);
    });
  }

  IoBody _newRequestBody() => IoBody(
        type: _request?.headers.contentType,
        limit: _recorder.resourceLimits.maxNetworkBodyBytes,
        keep: _recorder.captureEnabled && _settings.printRequestData,
      );

  void logRequest() {
    if (_requestLogged) return;
    _requestLogged = true;
    _guard('request', () {
      if (!_recorder.captureEnabled || !_settings.logRequests) return;
      final request = _request;
      if (request != null && !_settings.shouldProcessRequest(request)) return;

      final redactionActive = _settings.isRedactionActive;
      final (:operation, :url) = _identity(redactionActive);
      logger.httpRequest(
        source: _source,
        operation: operation,
        target: url,
        correlationId: _requestId,
        config: _recorder.capturedTraceConfig,
        meta: {
          NetworkJsonKeys.requestId: _requestId,
          NetworkJsonKeys.requestData: _requestMap(redactionActive),
          NetworkLogRenderer.renderHintsKey: _settings.requestRenderHints,
        },
      );
    });
  }

  void logResponse(
    HttpClientResponse response, {
    required IoBody body,
    required bool complete,
    required Duration duration,
  }) {
    _guard('response', () {
      final isError = _isErrorStatus(response.statusCode);
      if (!_recorder.captureEnabled) return;
      if (isError) {
        if (!_settings.shouldProcessError(response)) return;
      } else if (!_settings.logResponses ||
          !_settings.shouldProcessResponse(response)) {
        return;
      }

      final redactionActive = _settings.isRedactionActive;
      final (:operation, :url) = _identity(redactionActive);
      final data = _responseMap(
        response,
        isError: isError,
        redactionActive: redactionActive,
        body: body,
        complete: complete,
      );
      final renderHints =
          isError ? _settings.errorRenderHints : _settings.responseRenderHints;
      final meta = <String, Object?>{
        NetworkJsonKeys.requestId: _requestId,
        NetworkJsonKeys.statusCode: response.statusCode,
        if (isError)
          NetworkJsonKeys.errorData: data
        else
          NetworkJsonKeys.responseData: data,
        NetworkLogRenderer.renderHintsKey: renderHints,
      };
      if (isError) {
        logger.httpError(
          source: _source,
          operation: operation,
          target: url,
          correlationId: _requestId,
          duration: duration,
          config: _recorder.capturedTraceConfig,
          meta: meta,
        );
      } else {
        logger.httpResponse(
          source: _source,
          operation: operation,
          target: url,
          correlationId: _requestId,
          duration: duration,
          config: _recorder.capturedTraceConfig,
          meta: meta,
        );
      }
    });
  }

  void logFailure(Object failure, {HttpClientResponse? response}) {
    _stopwatch.stop();
    logRequest();
    _guard('error', () {
      if (!_recorder.captureEnabled) return;
      if (response != null && !_settings.shouldProcessError(response)) return;

      final redactionActive = _settings.isRedactionActive;
      final (:operation, :url) = _identity(redactionActive);
      String? message;
      if (_settings.printErrorMessage) {
        final text = failure.toString();
        message = redactionActive
            ? NetworkMapRedactor.redactFreeTextValue(
                text,
                _recorder.redactor,
                resourceLimits: _recorder.resourceLimits,
              )
            : text;
      }
      logger.httpError(
        source: _source,
        operation: operation,
        target: url,
        error: message,
        correlationId: _requestId,
        duration: elapsed,
        config: _recorder.capturedTraceConfig,
        meta: {
          NetworkJsonKeys.requestId: _requestId,
          if (response != null) NetworkJsonKeys.statusCode: response.statusCode,
          NetworkJsonKeys.errorData: <String, Object?>{
            NetworkJsonKeys.method: operation,
            NetworkJsonKeys.url: url,
            if (message != null) NetworkJsonKeys.message: message,
            NetworkJsonKeys.request: _requestMap(redactionActive),
          },
          NetworkLogRenderer.renderHintsKey: _settings.errorRenderHints,
        },
      );
    });
  }

  void _guard(String what, void Function() action) =>
      guardDiagnostics(logger, action, what: 'dart:io $what capture');

  static bool _isErrorStatus(int statusCode) =>
      statusCode >= _minErrorStatusCode && statusCode <= _maxErrorStatusCode;

  ({String operation, String url}) _identity(bool redactionActive) {
    final operation = _recorder.redactDiagnosticText(
      _method.toUpperCase(),
      useRedaction: redactionActive,
    );
    final (:url, path: _) = _recorder.redactUrlAndPath(
      _uri,
      useRedaction: redactionActive,
    );
    return (operation: operation, url: url);
  }

  Map<String, dynamic> _headerMap(HttpHeaders headers, {String? cookies}) {
    final values = <String, Object?>{};
    headers.forEach((name, entries) => values[name] = entries.join(', '));
    if (cookies != null) values[HttpHeaders.cookieHeader] = cookies;
    return NetworkPayloadSanitizer.toStringKeyMap(
      values,
      captureMode: _settings.captureMode,
      resourceLimits: _recorder.resourceLimits,
      maxEntries: _recorder.resourceLimits.maxNetworkHeaders,
    );
  }

  Map<String, dynamic> _requestMap(bool redactionActive) {
    final request = _request;
    final snapshot = NetworkUriSnapshot.fromUri(
      _uri,
      captureMode: _settings.captureMode,
      resourceLimits: _recorder.resourceLimits,
    );
    final body = _requestBody;
    final map = <String, dynamic>{
      NetworkJsonKeys.method: _method.toUpperCase(),
      NetworkJsonKeys.url: snapshot.url,
      NetworkJsonKeys.queryParameters: _queryParameters(snapshot),
      if (request != null && _settings.printRequestHeaders)
        NetworkJsonKeys.headers: _headerMap(
          request.headers,
          cookies: request.cookies.isEmpty ? null : request.cookies.join('; '),
        ),
      if (body != null && _settings.printRequestData)
        NetworkJsonKeys.data: body.decode(
          resourceLimits: _recorder.resourceLimits,
          redactionActive: redactionActive,
        ),
      if (request != null) ...{
        NetworkJsonKeys.contentLength: body?.length ?? 0,
        NetworkJsonKeys.followRedirects: request.followRedirects,
        NetworkJsonKeys.maxRedirects: request.maxRedirects,
        NetworkJsonKeys.persistentConnection: request.persistentConnection,
      },
    };
    if (redactionActive) _redactRequest(map);
    return map;
  }

  Map<String, dynamic> _queryParameters(NetworkUriSnapshot snapshot) {
    final uri = snapshot.isTrusted ? Uri.tryParse(snapshot.url) : null;
    if (uri == null) return <String, dynamic>{};
    return NetworkPayloadSanitizer.toStringKeyMap(
      <String, Object?>{
        for (final entry in uri.queryParametersAll.entries)
          entry.key: entry.value.length == 1 ? entry.value.single : entry.value,
      },
      captureMode: _settings.captureMode,
      resourceLimits: _recorder.resourceLimits,
    );
  }

  Map<String, dynamic> _responseMap(
    HttpClientResponse response, {
    required bool isError,
    required bool redactionActive,
    required IoBody body,
    required bool complete,
  }) {
    final includeData =
        isError ? _settings.printErrorData : _settings.printResponseData;
    final includeHeaders =
        isError ? _settings.printErrorHeaders : _settings.printResponseHeaders;
    final includeMessage =
        isError ? _settings.printErrorMessage : _settings.printResponseMessage;
    final size = body.length > 0 ? body.length : response.contentLength;
    final snapshot = NetworkUriSnapshot.fromUri(
      _uri,
      captureMode: _settings.captureMode,
      resourceLimits: _recorder.resourceLimits,
    );
    final map = <String, dynamic>{
      NetworkJsonKeys.statusCode: response.statusCode,
      if (includeMessage) NetworkJsonKeys.statusMessage: response.reasonPhrase,
      NetworkJsonKeys.method: _method.toUpperCase(),
      NetworkJsonKeys.url: snapshot.url,
      if (includeHeaders) NetworkJsonKeys.headers: _headerMap(response.headers),
      if (includeData && complete)
        NetworkJsonKeys.body: body.decode(
          resourceLimits: _recorder.resourceLimits,
          redactionActive: redactionActive,
        ),
      if (size >= 0) NetworkJsonKeys.bodyBytes: size.toString(),
      NetworkJsonKeys.contentLength: response.contentLength,
      NetworkJsonKeys.isRedirect: response.isRedirect,
      NetworkJsonKeys.persistentConnection: response.persistentConnection,
    };
    if (redactionActive) _redactResponse(map);
    final requestMap = _requestMap(redactionActive);
    map[NetworkJsonKeys.request] = requestMap;
    return map;
  }

  void _redactRequest(Map<String, dynamic> map) {
    final redactor = _recorder.redactor;
    final limits = _recorder.resourceLimits;
    NetworkMapRedactor.redactMethod(map, redactor, resourceLimits: limits);
    NetworkMapRedactor.redactUrl(map, redactor, resourceLimits: limits);
    NetworkMapRedactor.redactMapField(
      map,
      redactor,
      key: NetworkJsonKeys.queryParameters,
      resourceLimits: limits,
    );
    _redactHeaders(map);
    NetworkMapRedactor.redactData(map, redactor, resourceLimits: limits);
  }

  void _redactResponse(Map<String, dynamic> map) {
    final redactor = _recorder.redactor;
    final limits = _recorder.resourceLimits;
    NetworkMapRedactor.redactMethod(map, redactor, resourceLimits: limits);
    NetworkMapRedactor.redactUrl(map, redactor, resourceLimits: limits);
    NetworkMapRedactor.redactFreeText(
      map,
      redactor,
      key: NetworkJsonKeys.statusMessage,
      resourceLimits: limits,
    );
    _redactHeaders(map);
    NetworkMapRedactor.redactData(
      map,
      redactor,
      key: NetworkJsonKeys.body,
      resourceLimits: limits,
    );
  }

  void _redactHeaders(Map<String, dynamic> map) {
    final redacted = NetworkMapRedactor.redactHeaders(
      map,
      _recorder.redactor,
      resourceLimits: _recorder.resourceLimits,
    );
    if (redacted == null) return;
    map[NetworkJsonKeys.headers] =
        redacted.map((k, v) => MapEntry(k, v?.toString() ?? ''));
  }
}
