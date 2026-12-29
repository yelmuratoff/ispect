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

/// The capture of one request.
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

  NetworkExchangeLog? _log;
  IoBody? _requestBody;
  Map<String, Object?>? _requestHeaders;
  bool _requestLogged = false;

  ISpectIoSettings get _settings => _recorder.settings;

  ISpectLogger get logger => _recorder.logger;

  Duration get elapsed => _stopwatch.elapsed;

  NetworkExchangeLog get _exchangeLog => _log ??= _newLog(_settings);

  NetworkExchangeLog _newLog(ISpectIoSettings settings) => NetworkExchangeLog(
        logger: logger,
        settings: settings,
        source: _source,
        method: _method,
        uri: _uri,
      );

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
    final request = _request;
    var accepted = true;
    if (request != null && _recorder.captureEnabled && _settings.logRequests) {
      accepted = false;
      _guard('request', () {
        accepted = _settings.shouldProcessRequest(request);
      });
    }
    _guard('request', () {
      final log = _log = _newLog(
        accepted ? _settings : _settings.copyWith(logRequests: false),
      );
      if (request == null) {
        log.request();
        return;
      }
      final body = _requestBody;
      log.request(
        headers: _requestHeaders =
            _settings.printRequestHeaders ? _requestHeadersOf(request) : null,
        body: body?.captured(),
        details: {
          NetworkJsonKeys.contentLength: body?.length ?? 0,
          NetworkJsonKeys.followRedirects: request.followRedirects,
          NetworkJsonKeys.maxRedirects: request.maxRedirects,
          NetworkJsonKeys.persistentConnection: request.persistentConnection,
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

      final includeHeaders = isError
          ? _settings.printErrorHeaders
          : _settings.printResponseHeaders;
      final contentLength = response.contentLength;
      _refreshRequestHeaders();
      _exchangeLog.response(
        statusCode: response.statusCode,
        duration: duration,
        statusMessage: response.reasonPhrase,
        headers: includeHeaders ? _headers(response.headers) : const {},
        body: body.captured(
          length: body.length > 0 ? body.length : contentLength,
        ),
        complete: complete,
        details: {
          NetworkJsonKeys.contentLength: contentLength,
          NetworkJsonKeys.isRedirect: response.isRedirect,
          NetworkJsonKeys.persistentConnection: response.persistentConnection,
        },
      );
    });
  }

  void logFailure(Object failure, {HttpClientResponse? response}) {
    _stopwatch.stop();
    logRequest();
    _guard('error', () {
      if (!_recorder.captureEnabled) return;
      if (response != null && !_settings.shouldProcessError(response)) return;

      _refreshRequestHeaders();
      _exchangeLog.failure(
        failure,
        duration: elapsed,
        statusCode: response?.statusCode,
      );
    });
  }

  void _guard(String what, void Function() action) =>
      guardDiagnostics(logger, action, what: 'dart:io $what capture');

  static bool _isErrorStatus(int statusCode) =>
      statusCode >= _minErrorStatusCode && statusCode <= _maxErrorStatusCode;

  void _refreshRequestHeaders() {
    final request = _request;
    final headers = _requestHeaders;
    if (request == null || headers == null) return;
    _guard('request headers', () {
      final current = _requestHeadersOf(request);
      headers
        ..clear()
        ..addAll(current);
    });
  }

  Map<String, Object?> _requestHeadersOf(HttpClientRequest request) => _headers(
        request.headers,
        cookies: request.cookies.isEmpty ? null : request.cookies.join('; '),
      );

  Map<String, Object?> _headers(HttpHeaders headers, {String? cookies}) {
    final values = <String, Object?>{};
    headers.forEach((name, entries) => values[name] = entries.join(', '));
    if (cookies != null) values[HttpHeaders.cookieHeader] = cookies;
    return values;
  }
}
