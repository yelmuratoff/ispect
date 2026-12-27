import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ispectify_io/src/recorder.dart';
import 'package:ispectify_io/src/response.dart';

/// An [HttpClientRequest] that copies what the app writes to it.
final class ISpectIoRequest implements HttpClientRequest {
  ISpectIoRequest(this._inner, this._exchange);

  final HttpClientRequest _inner;
  final IoExchange _exchange;

  ISpectIoResponse? _response;
  bool _failed = false;

  Future<HttpClientResponse> _observe(Future<HttpClientResponse> response) =>
      response.then<HttpClientResponse>(
        _received,
        onError: (Object error, StackTrace stackTrace) {
          _fail(error);
          Error.throwWithStackTrace(error, stackTrace);
        },
      );

  HttpClientResponse _received(HttpClientResponse response) {
    final current = _response;
    if (current != null && identical(current.inner, response)) return current;
    return _response = ISpectIoResponse(response, _exchange);
  }

  void _fail(Object error) {
    if (_failed) return;
    _failed = true;
    _exchange.logFailure(error);
  }

  @override
  Future<HttpClientResponse> close() {
    _exchange.logRequest();
    return _observe(_inner.close());
  }

  @override
  Future<HttpClientResponse> get done => _observe(_inner.done);

  @override
  void abort([Object? exception, StackTrace? stackTrace]) {
    if (_response == null) {
      _fail(exception ?? const HttpException('Request has been aborted'));
    }
    _inner.abort(exception, stackTrace);
  }

  @override
  void add(List<int> data) {
    _inner.add(data);
    _exchange.addRequestBytes(data);
  }

  @override
  Future<dynamic> addStream(Stream<List<int>> stream) => _inner.addStream(
        stream.map((chunk) {
          _exchange.addRequestBytes(chunk);
          return chunk;
        }),
      );

  @override
  void write(Object? object) {
    final text = '$object';
    _inner.write(text);
    if (text.isEmpty) return;
    List<int>? bytes;
    try {
      bytes = _inner.encoding.encode(text);
    } on Object {
      bytes = null;
    }
    if (bytes != null) _exchange.addRequestBytes(bytes);
  }

  @override
  void writeAll(Iterable<Object?> objects, [String separator = '']) {
    var first = true;
    for (final object in objects) {
      if (!first && separator.isNotEmpty) write(separator);
      write(object);
      first = false;
    }
  }

  @override
  void writeln([Object? object = '']) {
    write(object);
    write('\n');
  }

  @override
  void writeCharCode(int charCode) => write(String.fromCharCode(charCode));

  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      _inner.addError(error, stackTrace);

  @override
  Future<dynamic> flush() => _inner.flush();

  @override
  Encoding get encoding => _inner.encoding;

  @override
  set encoding(Encoding value) => _inner.encoding = value;

  @override
  bool get persistentConnection => _inner.persistentConnection;

  @override
  set persistentConnection(bool value) => _inner.persistentConnection = value;

  @override
  bool get followRedirects => _inner.followRedirects;

  @override
  set followRedirects(bool value) => _inner.followRedirects = value;

  @override
  int get maxRedirects => _inner.maxRedirects;

  @override
  set maxRedirects(int value) => _inner.maxRedirects = value;

  @override
  int get contentLength => _inner.contentLength;

  @override
  set contentLength(int value) => _inner.contentLength = value;

  @override
  bool get bufferOutput => _inner.bufferOutput;

  @override
  set bufferOutput(bool value) => _inner.bufferOutput = value;

  @override
  String get method => _inner.method;

  @override
  Uri get uri => _inner.uri;

  @override
  HttpHeaders get headers => _inner.headers;

  @override
  List<Cookie> get cookies => _inner.cookies;

  @override
  HttpConnectionInfo? get connectionInfo => _inner.connectionInfo;
}
