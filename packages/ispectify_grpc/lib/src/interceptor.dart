import 'dart:async';

import 'package:grpc/grpc.dart';
import 'package:ispectify/ispectify.dart';
import 'package:ispectify_grpc/src/call_log.dart';
import 'package:ispectify_grpc/src/settings.dart';

/// Logs the calls of a gRPC client.
///
/// Does nothing unless the app is built with `ISPECT_ENABLED`.
final class ISpectGrpcInterceptor extends ClientInterceptor {
  ISpectGrpcInterceptor({
    required ISpectLogger logger,
    ISpectGrpcSettings settings = const ISpectGrpcSettings(),
    RedactionService? redactor,
  }) : _capture = GrpcCapture(
         logger: logger,
         settings: settings,
         redactor: redactor,
       );

  final GrpcCapture _capture;

  @override
  ResponseFuture<R> interceptUnary<Q, R>(
    ClientMethod<Q, R> method,
    Q request,
    CallOptions options,
    ClientUnaryInvoker<Q, R> invoker,
  ) {
    if (!kISpectEnabled) return invoker(method, request, options);
    final log = _begin(method.path, 'unary', options);
    if (log == null) return invoker(method, request, options);

    log.start(request);
    final response = invoker(method, request, log.observing(options));
    log.watch(response.headers, response.trailers);
    return _ObservedResponseFuture(response, log, onValue: log.succeed);
  }

  @override
  ResponseStream<R> interceptStreaming<Q, R>(
    ClientMethod<Q, R> method,
    Stream<Q> requests,
    CallOptions options,
    ClientStreamingInvoker<Q, R> invoker,
  ) {
    if (!kISpectEnabled) return invoker(method, requests, options);
    final log = _begin(method.path, 'streaming', options);
    if (log == null) return invoker(method, requests, options);

    log.start();
    final response = invoker(
      method,
      requests.map((request) {
        log.sent(request);
        return request;
      }),
      log.observing(options),
    );
    log.watch(response.headers, response.trailers);
    return _ObservedResponseStream(response, log);
  }

  GrpcCallLog? _begin(String path, String kind, CallOptions options) {
    GrpcCallLog? log;
    guardDiagnostics(_capture.logger, () {
      if (!_capture.captureEnabled) return;
      log = GrpcCallLog(
        _capture,
        path: path,
        kind: kind,
        metadata: options.metadata,
      );
    }, what: 'gRPC call capture');
    return log;
  }
}

final class _ObservedResponseFuture<R> implements ResponseFuture<R> {
  _ObservedResponseFuture(
    this._call,
    GrpcCallLog log, {
    required void Function(R value) onValue,
  }) : _result = _watch(_call, log, onValue);

  final ResponseFuture<R> _call;
  final Future<R> _result;

  static Future<R> _watch<R>(
    Future<R> source,
    GrpcCallLog log,
    void Function(R value) onValue,
  ) async {
    final R value;
    try {
      value = await source;
    } catch (error) {
      log.finish(error: error);
      rethrow;
    }
    onValue(value);
    return value;
  }

  @override
  Future<Map<String, String>> get headers => _call.headers;

  @override
  Future<Map<String, String>> get trailers => _call.trailers;

  @override
  Future<void> cancel() => _call.cancel();

  @override
  Stream<R> asStream() => _result.asStream();

  @override
  Future<R> catchError(Function onError, {bool Function(Object error)? test}) =>
      _result.catchError(onError, test: test);

  @override
  Future<S> then<S>(
    FutureOr<S> Function(R value) onValue, {
    Function? onError,
  }) => _result.then(onValue, onError: onError);

  @override
  Future<R> timeout(Duration timeLimit, {FutureOr<R> Function()? onTimeout}) =>
      _result.timeout(timeLimit, onTimeout: onTimeout);

  @override
  Future<R> whenComplete(FutureOr<void> Function() action) =>
      _result.whenComplete(action);
}

final class _ObservedResponseStream<R> extends StreamView<R>
    implements ResponseStream<R> {
  _ObservedResponseStream(this._call, this._log) : super(_watch(_call, _log));

  final ResponseStream<R> _call;
  final GrpcCallLog _log;

  static Stream<R> _watch<R>(Stream<R> source, GrpcCallLog log) {
    late final StreamController<R> controller;
    StreamSubscription<R>? subscription;
    controller = StreamController<R>(
      sync: true,
      onListen: () {
        subscription = source.listen(
          (value) {
            log.received(value);
            controller.add(value);
          },
          onError: (Object error, StackTrace stackTrace) {
            log.finish(error: error);
            controller.addError(error, stackTrace);
          },
          onDone: () {
            log.finish();
            unawaited(controller.close());
          },
        );
      },
      onPause: () => subscription?.pause(),
      onResume: () => subscription?.resume(),
      onCancel: () {
        log.cancelled();
        return subscription?.cancel();
      },
    );
    return controller.stream;
  }

  @override
  ResponseFuture<R> get single => _ObservedResponseFuture(
    _call.single,
    _log,
    onValue: (value) => _log
      ..received(value)
      ..finish(),
  );

  @override
  Future<Map<String, String>> get headers => _call.headers;

  @override
  Future<Map<String, String>> get trailers => _call.trailers;

  @override
  Future<void> cancel() {
    _log.cancelled();
    return _call.cancel();
  }
}
