import 'dart:async';
import 'dart:io';

import 'package:ispectify_io/src/body.dart';
import 'package:ispectify_io/src/recorder.dart';

/// An [HttpClientResponse] that copies the body while the app reads it.
final class ISpectIoResponse extends Stream<List<int>>
    implements HttpClientResponse {
  ISpectIoResponse(this.inner, this._exchange)
      : _arrived = _exchange.elapsed,
        _body = _exchange.responseBody(inner) {
    if (IoBody.isEventStream(_body.type)) {
      _settle(duration: _arrived);
      return;
    }
    Timer.run(() {
      if (!_listened) _settle(duration: _arrived);
    });
  }

  final HttpClientResponse inner;
  final IoExchange _exchange;
  final Duration _arrived;
  final IoBody _body;

  bool _listened = false;
  bool _settled = false;

  void _settle({
    bool complete = false,
    Object? error,
    Duration? duration,
  }) {
    if (_settled) return;
    _settled = true;
    if (error != null) {
      _exchange.logFailure(error, response: inner);
      return;
    }
    _exchange.logResponse(
      inner,
      body: _body,
      complete: complete,
      duration: duration ?? _exchange.elapsed,
    );
  }

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    if (_listened || _settled) {
      return inner.listen(
        onData,
        onError: onError,
        onDone: onDone,
        cancelOnError: cancelOnError,
      );
    }
    _listened = true;
    late final StreamSubscription<List<int>> source;
    final controller = StreamController<List<int>>(sync: true);
    controller
      ..onListen = () {
        source = inner.listen(
          (chunk) {
            if (!_settled) _body.add(chunk);
            controller.add(chunk);
          },
          onError: (Object error, StackTrace stackTrace) {
            _settle(error: error);
            controller.addError(error, stackTrace);
          },
          onDone: () {
            _settle(complete: true);
            unawaited(controller.close());
          },
        );
      }
      ..onPause = (() => source.pause())
      ..onResume = (() => source.resume())
      ..onCancel = () {
        _settle();
        return source.cancel();
      };
    return controller.stream.listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  Future<Socket> detachSocket() {
    _settle(duration: _arrived);
    return inner.detachSocket();
  }

  @override
  Future<HttpClientResponse> redirect([
    String? method,
    Uri? url,
    bool? followLoops,
  ]) {
    _settle(duration: _arrived);
    return inner
        .redirect(method, url, followLoops)
        .then((response) => ISpectIoResponse(response, _exchange));
  }

  @override
  int get statusCode => inner.statusCode;

  @override
  String get reasonPhrase => inner.reasonPhrase;

  @override
  int get contentLength => inner.contentLength;

  @override
  HttpClientResponseCompressionState get compressionState =>
      inner.compressionState;

  @override
  bool get persistentConnection => inner.persistentConnection;

  @override
  bool get isRedirect => inner.isRedirect;

  @override
  List<RedirectInfo> get redirects => inner.redirects;

  @override
  HttpHeaders get headers => inner.headers;

  @override
  List<Cookie> get cookies => inner.cookies;

  @override
  X509Certificate? get certificate => inner.certificate;

  @override
  HttpConnectionInfo? get connectionInfo => inner.connectionInfo;
}
