import 'package:ispectify/ispectify.dart';

const _minErrorStatusCode = 400;
const _maxErrorStatusCode = 599;

/// Writes the network entries of one HTTP exchange.
final class NetworkExchangeLog {
  /// Starts the log of a [method] request to [uri], made by the client [source].
  NetworkExchangeLog({
    required ISpectLogger logger,
    required BaseNetworkInterceptorSettings settings,
    required String source,
    required String method,
    required Uri uri,
  })  : _policy = _ExchangePolicy(logger, settings),
        _source = source,
        _method = method,
        _uri = uri;

  final _ExchangePolicy _policy;
  final String _source;
  final String _method;
  final Uri _uri;

  /// The id that pairs the entries of this exchange.
  final String requestId = generateTraceId();

  bool _requested = false;
  Map<String, Object?>? _headers;
  CapturedBody? _body;
  Map<String, Object?> _details = const {};

  BaseNetworkInterceptorSettings get _settings => _policy.settings;

  ISpectLogger get _logger => _policy.logger;

  /// Keeps the request for the later entries and logs it.
  ///
  /// [details] are extra entries of the request that only one client knows.
  /// Only the first call counts. Later entries read [headers] again.
  void request({
    Map<String, Object?>? headers,
    CapturedBody? body,
    Map<String, Object?> details = const {},
  }) {
    if (_requested) return;
    _requested = true;
    _headers = headers;
    _body = body;
    _details = details;
    _guard('request', () {
      if (!_policy.captureEnabled || !_settings.logRequests) return;

      final redactionActive = _settings.isRedactionActive;
      final (:operation, :url) = _identity(redactionActive);
      _logger.httpRequest(
        source: _source,
        operation: operation,
        target: url,
        correlationId: requestId,
        config: _policy.capturedTraceConfig,
        meta: {
          NetworkJsonKeys.requestId: requestId,
          NetworkJsonKeys.requestData: _requestMap(redactionActive),
          NetworkLogRenderer.renderHintsKey: _settings.requestRenderHints,
        },
      );
    });
  }

  /// Logs the response, as an error for a 4xx or 5xx [statusCode].
  ///
  /// The body is left out when [complete] is `false`.
  void response({
    required int statusCode,
    required Duration duration,
    String? statusMessage,
    Map<String, Object?> headers = const {},
    CapturedBody? body,
    bool complete = true,
    Map<String, Object?> details = const {},
  }) {
    _guard('response', () {
      final isError = statusCode >= _minErrorStatusCode &&
          statusCode <= _maxErrorStatusCode;
      if (!_policy.captureEnabled) return;
      if (!isError && !_settings.logResponses) return;

      final redactionActive = _settings.isRedactionActive;
      final (:operation, :url) = _identity(redactionActive);
      final data = _responseMap(
        statusCode: statusCode,
        statusMessage: statusMessage,
        headers: headers,
        body: body,
        complete: complete,
        details: details,
        isError: isError,
        redactionActive: redactionActive,
      );
      final meta = <String, Object?>{
        NetworkJsonKeys.requestId: requestId,
        NetworkJsonKeys.statusCode: statusCode,
        if (isError)
          NetworkJsonKeys.errorData: data
        else
          NetworkJsonKeys.responseData: data,
        NetworkLogRenderer.renderHintsKey: isError
            ? _settings.errorRenderHints
            : _settings.responseRenderHints,
      };
      if (isError) {
        _logger.httpError(
          source: _source,
          operation: operation,
          target: url,
          correlationId: requestId,
          duration: duration,
          config: _policy.capturedTraceConfig,
          meta: meta,
        );
      } else {
        _logger.httpResponse(
          source: _source,
          operation: operation,
          target: url,
          correlationId: requestId,
          duration: duration,
          config: _policy.capturedTraceConfig,
          meta: meta,
        );
      }
    });
  }

  /// Logs an exchange that ended with [error].
  ///
  /// [statusCode] is set when a response arrived and reading it failed.
  void failure(
    Object error, {
    required Duration duration,
    int? statusCode,
  }) {
    _guard('error', () {
      if (!_policy.captureEnabled) return;

      final redactionActive = _settings.isRedactionActive;
      final (:operation, :url) = _identity(redactionActive);
      String? message;
      if (_settings.printErrorMessage) {
        final text = error.toString();
        message = redactionActive
            ? NetworkMapRedactor.redactFreeTextValue(
                text,
                _policy.redactor,
                resourceLimits: _policy.resourceLimits,
              )
            : text;
      }
      _logger.httpError(
        source: _source,
        operation: operation,
        target: url,
        error: message,
        correlationId: requestId,
        duration: duration,
        config: _policy.capturedTraceConfig,
        meta: {
          NetworkJsonKeys.requestId: requestId,
          if (statusCode != null) NetworkJsonKeys.statusCode: statusCode,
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
      guardDiagnostics(_logger, action, what: '$_source $what capture');

  ({String operation, String url}) _identity(bool redactionActive) {
    final operation = _policy.redactDiagnosticText(
      _method.toUpperCase(),
      useRedaction: redactionActive,
    );
    final (:url, path: _) = _policy.redactUrlAndPath(
      _uri,
      useRedaction: redactionActive,
    );
    return (operation: operation, url: url);
  }

  NetworkUriSnapshot _snapshot() => NetworkUriSnapshot.fromUri(
        _uri,
        captureMode: _settings.captureMode,
        resourceLimits: _policy.resourceLimits,
      );

  Map<String, dynamic> _headerMap(Map<String, Object?> headers) =>
      NetworkPayloadSanitizer.toStringKeyMap(
        headers,
        captureMode: _settings.captureMode,
        resourceLimits: _policy.resourceLimits,
        maxEntries: _policy.resourceLimits.maxNetworkHeaders,
      );

  Map<String, dynamic> _requestMap(bool redactionActive) {
    final snapshot = _snapshot();
    final headers = _headers;
    final body = _body;
    final map = <String, dynamic>{
      NetworkJsonKeys.method: _method.toUpperCase(),
      NetworkJsonKeys.url: snapshot.url,
      NetworkJsonKeys.queryParameters: _queryParameters(snapshot),
      if (headers != null && _settings.printRequestHeaders)
        NetworkJsonKeys.headers: _headerMap(headers),
      if (body != null && _settings.printRequestData)
        NetworkJsonKeys.data: body.decode(
          resourceLimits: _policy.resourceLimits,
          redactionActive: redactionActive,
        ),
      if (body != null && body.length >= 0)
        NetworkJsonKeys.contentLength: body.length,
      ..._details,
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
      resourceLimits: _policy.resourceLimits,
    );
  }

  Map<String, dynamic> _responseMap({
    required int statusCode,
    required String? statusMessage,
    required Map<String, Object?> headers,
    required CapturedBody? body,
    required bool complete,
    required Map<String, Object?> details,
    required bool isError,
    required bool redactionActive,
  }) {
    final includeData =
        isError ? _settings.printErrorData : _settings.printResponseData;
    final includeHeaders =
        isError ? _settings.printErrorHeaders : _settings.printResponseHeaders;
    final includeMessage =
        isError ? _settings.printErrorMessage : _settings.printResponseMessage;
    final map = <String, dynamic>{
      NetworkJsonKeys.statusCode: statusCode,
      if (includeMessage && statusMessage != null)
        NetworkJsonKeys.statusMessage: statusMessage,
      NetworkJsonKeys.method: _method.toUpperCase(),
      NetworkJsonKeys.url: _snapshot().url,
      if (includeHeaders) NetworkJsonKeys.headers: _headerMap(headers),
      if (includeData && complete && body != null)
        NetworkJsonKeys.body: body.decode(
          resourceLimits: _policy.resourceLimits,
          redactionActive: redactionActive,
        ),
      if (body != null && body.length >= 0) ...{
        NetworkJsonKeys.bodyBytes: body.length.toString(),
        NetworkJsonKeys.contentLength: body.length,
      },
      ...details,
    };
    if (redactionActive) _redactResponse(map);
    map[NetworkJsonKeys.request] = _requestMap(redactionActive);
    return map;
  }

  void _redactRequest(Map<String, dynamic> map) {
    final redactor = _policy.redactor;
    final limits = _policy.resourceLimits;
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
    final redactor = _policy.redactor;
    final limits = _policy.resourceLimits;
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
      _policy.redactor,
      resourceLimits: _policy.resourceLimits,
    );
    if (redacted == null) return;
    map[NetworkJsonKeys.headers] =
        redacted.map((k, v) => MapEntry(k, v?.toString() ?? ''));
  }
}

final class _ExchangePolicy
    with NetworkLoggerMixin, NetworkRedactionMixin, NetworkCapturePolicyMixin {
  _ExchangePolicy(this.logger, this.settings);

  @override
  final ISpectLogger logger;

  @override
  final BaseNetworkInterceptorSettings settings;

  @override
  RedactionService get redactor => ISpectRedaction.resolveService();
}
