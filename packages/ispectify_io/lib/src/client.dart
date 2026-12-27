import 'dart:async';
import 'dart:io';

import 'package:ispectify/ispectify.dart';
import 'package:ispectify_io/src/recorder.dart';
import 'package:ispectify_io/src/request.dart';

/// An [HttpClient] that records the requests it opens.
final class ISpectIoClient implements HttpClient {
  ISpectIoClient(this._inner, this._recorder);

  final HttpClient _inner;
  final IoRecorder _recorder;

  Future<HttpClientRequest> _record(
    String method,
    Uri? url,
    Future<HttpClientRequest> Function() open,
  ) {
    final claimed = url == null ? null : InFlightRequests.claim(method, url);
    if (claimed != null) return _openClaimed(claimed, open);

    final inFlight = url != null && InFlightRequests.contains(method, url);
    final capturing = !inFlight && _recorder.captureEnabled;
    final stopwatch = Stopwatch()..start();
    final opening = open();
    if (!capturing) return opening;
    return opening.then<HttpClientRequest>(
      (request) {
        if (request.uri != url?.removeFragment()) {
          final id = InFlightRequests.claim(request.method, request.uri);
          if (id != null) {
            _endWhenDone(id, request);
            return request;
          }
          if (InFlightRequests.contains(request.method, request.uri)) {
            return request;
          }
        }
        return ISpectIoRequest(
          request,
          _recorder.start(
            method,
            url ?? request.uri,
            stopwatch,
            request: request,
          ),
        );
      },
      onError: (Object error, StackTrace stackTrace) {
        if (url != null) _logOpenFailure(method, url, stopwatch, error);
        Error.throwWithStackTrace(error, stackTrace);
      },
    );
  }

  void _logOpenFailure(
    String method,
    Uri url,
    Stopwatch stopwatch,
    Object error,
  ) {
    _recorder.start(method, url, stopwatch, request: null).logFailure(error);
  }

  Future<HttpClientRequest> _openClaimed(
    String id,
    Future<HttpClientRequest> Function() open,
  ) async {
    try {
      final request = await open();
      _endWhenDone(id, request);
      return request;
    } on Object {
      InFlightRequests.end(id);
      rethrow;
    }
  }

  void _endWhenDone(String id, HttpClientRequest request) {
    void end([Object? _]) => InFlightRequests.end(id);
    guardDiagnostics(
      _recorder.logger,
      () => unawaited(request.done.then<void>(end, onError: end)),
      what: 'dart:io in-flight tracking',
    );
  }

  static Uri? _url(String host, int port, String path) {
    try {
      return Uri(scheme: 'http', host: host, port: port).resolve(path);
    } on Object {
      return null;
    }
  }

  @override
  Future<HttpClientRequest> open(
    String method,
    String host,
    int port,
    String path,
  ) =>
      _record(
        method,
        _url(host, port, path),
        () => _inner.open(method, host, port, path),
      );

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) =>
      _record(method, url, () => _inner.openUrl(method, url));

  @override
  Future<HttpClientRequest> get(String host, int port, String path) => _record(
        'GET',
        _url(host, port, path),
        () => _inner.get(host, port, path),
      );

  @override
  Future<HttpClientRequest> getUrl(Uri url) =>
      _record('GET', url, () => _inner.getUrl(url));

  @override
  Future<HttpClientRequest> post(String host, int port, String path) => _record(
        'POST',
        _url(host, port, path),
        () => _inner.post(host, port, path),
      );

  @override
  Future<HttpClientRequest> postUrl(Uri url) =>
      _record('POST', url, () => _inner.postUrl(url));

  @override
  Future<HttpClientRequest> put(String host, int port, String path) => _record(
        'PUT',
        _url(host, port, path),
        () => _inner.put(host, port, path),
      );

  @override
  Future<HttpClientRequest> putUrl(Uri url) =>
      _record('PUT', url, () => _inner.putUrl(url));

  @override
  Future<HttpClientRequest> delete(String host, int port, String path) =>
      _record(
        'DELETE',
        _url(host, port, path),
        () => _inner.delete(host, port, path),
      );

  @override
  Future<HttpClientRequest> deleteUrl(Uri url) =>
      _record('DELETE', url, () => _inner.deleteUrl(url));

  @override
  Future<HttpClientRequest> patch(String host, int port, String path) =>
      _record(
        'PATCH',
        _url(host, port, path),
        () => _inner.patch(host, port, path),
      );

  @override
  Future<HttpClientRequest> patchUrl(Uri url) =>
      _record('PATCH', url, () => _inner.patchUrl(url));

  @override
  Future<HttpClientRequest> head(String host, int port, String path) => _record(
        'HEAD',
        _url(host, port, path),
        () => _inner.head(host, port, path),
      );

  @override
  Future<HttpClientRequest> headUrl(Uri url) =>
      _record('HEAD', url, () => _inner.headUrl(url));

  @override
  Duration get idleTimeout => _inner.idleTimeout;

  @override
  set idleTimeout(Duration value) => _inner.idleTimeout = value;

  @override
  Duration? get connectionTimeout => _inner.connectionTimeout;

  @override
  set connectionTimeout(Duration? value) => _inner.connectionTimeout = value;

  @override
  int? get maxConnectionsPerHost => _inner.maxConnectionsPerHost;

  @override
  set maxConnectionsPerHost(int? value) => _inner.maxConnectionsPerHost = value;

  @override
  bool get autoUncompress => _inner.autoUncompress;

  @override
  set autoUncompress(bool value) => _inner.autoUncompress = value;

  @override
  String? get userAgent => _inner.userAgent;

  @override
  set userAgent(String? value) => _inner.userAgent = value;

  @override
  set authenticate(
    Future<bool> Function(Uri url, String scheme, String? realm)? callback,
  ) =>
      _inner.authenticate = callback;

  @override
  set authenticateProxy(
    Future<bool> Function(
      String host,
      int port,
      String scheme,
      String? realm,
    )? callback,
  ) =>
      _inner.authenticateProxy = callback;

  @override
  set connectionFactory(
    Future<ConnectionTask<Socket>> Function(
      Uri url,
      String? proxyHost,
      int? proxyPort,
    )? factory,
  ) =>
      _inner.connectionFactory = factory;

  @override
  set findProxy(String Function(Uri url)? callback) =>
      _inner.findProxy = callback;

  @override
  set badCertificateCallback(
    bool Function(X509Certificate cert, String host, int port)? callback,
  ) =>
      _inner.badCertificateCallback = callback;

  @override
  set keyLog(void Function(String line)? callback) => _inner.keyLog = callback;

  @override
  void addCredentials(
    Uri url,
    String realm,
    HttpClientCredentials credentials,
  ) =>
      _inner.addCredentials(url, realm, credentials);

  @override
  void addProxyCredentials(
    String host,
    int port,
    String realm,
    HttpClientCredentials credentials,
  ) =>
      _inner.addProxyCredentials(host, port, realm, credentials);

  @override
  void close({bool force = false}) => _inner.close(force: force);
}
