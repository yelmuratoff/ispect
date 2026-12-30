import 'dart:async';

import 'package:grpc/grpc.dart';
import 'package:ispectify/ispectify.dart';
import 'package:ispectify_grpc/src/message.dart';
import 'package:ispectify_grpc/src/settings.dart';

const _source = 'grpc';
const _statusKey = 'grpc-status';
const _textTrailers = {'grpc-message', 'grpc-status-details-bin'};

/// The capture policy shared by the calls of one interceptor.
final class GrpcCapture
    with NetworkLoggerMixin, NetworkRedactionMixin, NetworkCapturePolicyMixin {
  GrpcCapture({
    required this.logger,
    required this.settings,
    required RedactionService? redactor,
  }) : _redactor = redactor;

  @override
  final ISpectLogger logger;

  @override
  final ISpectGrpcSettings settings;

  final RedactionService? _redactor;

  @override
  RedactionService get redactor =>
      _redactor ?? ISpectRedaction.resolveService();
}

/// Writes the entries of one call. Nothing it does throws.
final class GrpcCallLog {
  GrpcCallLog(
    this._capture, {
    required String path,
    required this.kind,
    required Map<String, String> metadata,
  }) : _metadata = Map.of(metadata) {
    final segments = path.split('/').where((s) => s.isNotEmpty).toList();
    _method = segments.isEmpty ? path : segments.removeLast();
    _service = segments.join('/');
    _openTransaction();
  }

  final GrpcCapture _capture;
  final String kind;
  late final String _service;
  late final String _method;

  final Stopwatch _stopwatch = Stopwatch()..start();
  String _id = generateTraceId();
  Zone _zone = Zone.current;

  Map<String, String> _metadata;
  Map<String, String>? _headers;
  Map<String, String>? _trailers;
  Object? _response;
  int _sent = 0;
  int _received = 0;
  bool _finished = false;

  ISpectGrpcSettings get _settings => _capture.settings;

  ISpectLogger get _logger => _capture.logger;

  bool get _isUnary => kind == 'unary';

  /// Adds the provider that reads the metadata the call is sent with.
  CallOptions observing(CallOptions options) => options.mergedWith(
    CallOptions(providers: [(metadata, _) => _metadata = Map.of(metadata)]),
  );

  /// Runs [invoke] and ends the call if it throws.
  T run<T extends Response>(T Function() invoke) {
    final T response;
    try {
      response = invoke();
    } catch (error) {
      finish(error: error);
      rethrow;
    }
    _guard('headers', () {
      _observe(response.headers, (value) => _headers = value);
    });
    _guard('trailers', () {
      _observe(response.trailers, (value) => _trailers = value);
    });
    return response;
  }

  /// Logs the start of the call, with the [request] of a unary call.
  void start([Object? request]) {
    _guard('request', () {
      if (_isUnary) _sent = 1;
      if (!_settings.logRequests) return;
      _emit(
        ISpectLogType.grpcRequest,
        meta: {
          NetworkJsonKeys.requestId: _id,
          'service': _service,
          'method': _method,
          'kind': kind,
          if (_settings.printRequestHeaders)
            'grpcMetadata': _metadataMap(_metadata),
          if (_isUnary && _settings.printRequestData) 'data': _data(request),
        },
        correlationId: _id,
      );
    });
  }

  void sent(Object? message) {
    _guard('message', () {
      final index = _sent++;
      if (!_settings.logStreamMessages || !_settings.logRequests) return;
      _message(
        ISpectLogType.grpcRequest,
        direction: 'sent',
        index: index,
        message: message,
        includeData: _settings.printRequestData,
      );
    });
  }

  void received(Object? message) {
    _guard('message', () {
      final index = _received++;
      if (!_settings.logStreamMessages || !_settings.logResponses) return;
      _message(
        ISpectLogType.grpcResponse,
        direction: 'received',
        index: index,
        message: message,
        includeData: _settings.printResponseData,
      );
    });
  }

  /// Ends a unary call with its [response].
  void succeed(Object? response) {
    _guard('response', () {
      _received = 1;
      if (_settings.printResponseData) {
        _response = _data(response);
      }
    });
    finish();
  }

  /// Ends a stream that the app cancelled.
  void cancelled() => finish(error: const GrpcError.cancelled(), byApp: true);

  /// Writes the end entry. Only the first call counts.
  ///
  /// A `CANCELLED` error without a status from the server is the app's cancel.
  void finish({Object? error, bool byApp = false}) {
    if (_finished) return;
    _finished = true;
    _stopwatch.stop();
    _guard('end', () {
      final status = switch (error) {
        null => 'OK',
        final GrpcError grpcError => grpcError.codeName,
        _ => 'UNKNOWN',
      };
      final cancelledByApp =
          byApp ||
          error is GrpcError &&
              error.code == StatusCode.cancelled &&
              !(_trailers?.containsKey(_statusKey) ?? false);
      final isError = error != null && !cancelledByApp;
      if (!isError && !_settings.logResponses) return;

      final includeHeaders = isError
          ? _settings.printErrorHeaders
          : _settings.printResponseHeaders;
      final headers = _headers;
      final trailers = _trailers;
      _emit(
        isError ? ISpectLogType.grpcError : ISpectLogType.grpcResponse,
        meta: {
          NetworkJsonKeys.requestId: _id,
          'service': _service,
          'method': _method,
          'kind': kind,
          'grpcStatus': status,
          if (_settings.printRequestHeaders)
            'grpcMetadata': _metadataMap(_metadata),
          if (includeHeaders && headers != null)
            'headers': _metadataMap(headers),
          if (includeHeaders && trailers != null)
            'trailers': _metadataMap(trailers),
          'sentCount': _sent,
          'receivedCount': _received,
          if (_response != null) 'data': _response,
        },
        correlationId: _id,
        duration: _stopwatch.elapsed,
        isError: isError,
        error: isError && _settings.printErrorMessage
            ? _errorText(error)
            : null,
      );
    });
  }

  void _message(
    ISpectLogType type, {
    required String direction,
    required int index,
    required Object? message,
    required bool includeData,
  }) {
    final meta = <String, Object?>{
      'direction': direction,
      'index': index,
      if (includeData) 'data': _data(message),
    };
    _zone.run(() => _emit(type, meta: meta));
  }

  void _emit(
    ISpectLogType type, {
    required Map<String, Object?> meta,
    String? correlationId,
    Duration? duration,
    bool isError = false,
    String? error,
  }) {
    _logger.trace(
      category: grpcCategory,
      source: _source,
      operation: _method,
      target: '$_service/$_method',
      logKey: type.key,
      success: !isError,
      error: error,
      duration: duration,
      correlationId: correlationId,
      meta: meta,
      config: _capture.capturedTraceConfig,
    );
  }

  void _openTransaction() {
    _guard('transaction', () {
      unawaited(
        _logger
            .traceTransaction<void>(
              category: grpcCategory,
              source: _source,
              run: () async {
                _zone = Zone.current;
                _id = currentTraceTransactionId() ?? _id;
              },
            )
            .then<void>((_) {}, onError: (Object _) {}),
      );
    });
  }

  void _observe(
    Future<Map<String, String>> future,
    void Function(Map<String, String> value) onValue,
  ) {
    unawaited(future.then<void>(onValue, onError: (Object _) {}));
  }

  Map<String, Object?> _metadataMap(Map<String, String> metadata) {
    final map = <String, dynamic>{
      NetworkJsonKeys.headers: <String, Object?>{
        for (final entry in metadata.entries)
          if (!_textTrailers.contains(entry.key)) entry.key: entry.value,
      },
    };
    if (_settings.isRedactionActive) {
      NetworkMapRedactor.redactHeaders(
        map,
        _capture.redactor,
        resourceLimits: _capture.resourceLimits,
      );
    }
    return Map<String, Object?>.from(map[NetworkJsonKeys.headers] as Map);
  }

  Object? _data(Object? message) {
    final map = <String, dynamic>{
      NetworkJsonKeys.data: grpcMessageData(
        message,
        captureMode: _settings.captureMode,
      ),
    };
    if (_settings.isRedactionActive) {
      NetworkMapRedactor.redactData(
        map,
        _capture.redactor,
        resourceLimits: _capture.resourceLimits,
      );
    }
    return map[NetworkJsonKeys.data];
  }

  String _errorText(Object? error) {
    final text = error is GrpcError
        ? error.message ?? error.codeName
        : '$error';
    if (!_settings.isRedactionActive) return text;
    return NetworkMapRedactor.redactFreeTextValue(
      text,
      _capture.redactor,
      resourceLimits: _capture.resourceLimits,
    );
  }

  void _guard(String what, void Function() action) =>
      guardDiagnostics(_logger, action, what: 'gRPC $what capture');
}
