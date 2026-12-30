/// Supabase requests and realtime frames in ISpect.
///
/// ```dart
/// final supabase = SupabaseClient(
///   url,
///   key,
///   httpClient: ispectSupabaseHttpClient(ISpect.logger),
///   realtimeClientOptions: RealtimeClientOptions(
///     transport: ispectSupabaseTransport(ISpect.logger),
///   ),
/// );
/// ```
///
/// `Supabase.initialize` of `supabase_flutter` takes the same two arguments.
///
/// The default transport uses `dart:io`, which keeps the headers Supabase sends.
/// A web app replaces it with `WebSocketChannel.connect`.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http_interceptor/http_interceptor.dart';
import 'package:ispect/ispect.dart';
import 'package:ispectify_http/ispectify_http.dart';
import 'package:ispectify_ws/ispectify_ws.dart';
import 'package:stream_channel/stream_channel.dart';
import 'package:supabase/supabase.dart' show WebSocketTransport;
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// An HTTP client for Supabase that logs database, auth and storage requests.
Client ispectSupabaseHttpClient(ISpectLogger logger, {Client? inner}) {
  final client = inner ?? Client();
  if (!kISpectEnabled) return client;
  return InterceptedClient.build(
    client: client,
    interceptors: [ISpectHttpInterceptor(logger: logger)],
  );
}

/// A realtime transport for Supabase that logs its frames.
WebSocketTransport ispectSupabaseTransport(
  ISpectLogger logger, {
  WebSocketTransport? inner,
}) {
  final connect =
      inner ??
      (String url, Map<String, String> headers) =>
          IOWebSocketChannel.connect(url, headers: headers);
  return (url, headers) {
    final channel = connect(url, headers);
    if (!kISpectEnabled) return channel;
    return _ObservedChannel(
      channel,
      WsDiagnostics(logger: logger, source: 'supabase'),
      url,
    );
  };
}

Object _payload(Object? frame) {
  if (frame is List<int>) return {'bytes': frame.length};
  if (frame is! String) return '$frame';
  try {
    final Object? json = jsonDecode(frame);
    if (json is Map || json is List) return json!;
  } on FormatException {
    return frame;
  }
  return frame;
}

final class _ObservedChannel extends StreamChannelMixin<dynamic>
    implements WebSocketChannel {
  _ObservedChannel(this._inner, this._diagnostics, this._url) {
    _diagnostics.onStateChanged(WsConnectionState.connecting, url: _url);
  }

  final WebSocketChannel _inner;
  final WsDiagnostics _diagnostics;
  final String _url;

  @override
  late final Future<void> ready = _inner.ready.then(
    (_) => _diagnostics.onStateChanged(WsConnectionState.open, url: _url),
    onError: (Object error, StackTrace stackTrace) {
      _diagnostics.onError(error, stackTrace, url: _url);
      Error.throwWithStackTrace(error, stackTrace);
    },
  );

  @override
  late final Stream<dynamic> stream = _inner.stream.transform(
    StreamTransformer<dynamic, dynamic>.fromHandlers(
      handleData: (data, sink) {
        _diagnostics.onReceived(_payload(data), url: _url);
        sink.add(data);
      },
      handleError: (error, stackTrace, sink) {
        _diagnostics.onError(error, stackTrace, url: _url);
        sink.addError(error, stackTrace);
      },
      handleDone: (sink) {
        _diagnostics.onStateChanged(WsConnectionState.closed, url: _url);
        sink.close();
      },
    ),
  );

  @override
  late final WebSocketSink sink = _ObservedSink(
    _inner.sink,
    _diagnostics,
    _url,
  );

  @override
  String? get protocol => _inner.protocol;

  @override
  int? get closeCode => _inner.closeCode;

  @override
  String? get closeReason => _inner.closeReason;
}

final class _ObservedSink implements WebSocketSink {
  _ObservedSink(this._inner, this._diagnostics, this._url);

  final WebSocketSink _inner;
  final WsDiagnostics _diagnostics;
  final String _url;

  void _sent(Object? frame) => _diagnostics.onSent(_payload(frame), url: _url);

  @override
  void add(dynamic data) {
    _sent(data);
    _inner.add(data);
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      _inner.addError(error, stackTrace);

  @override
  Future<dynamic> addStream(Stream<dynamic> stream) => _inner.addStream(
    stream.map((data) {
      _sent(data);
      return data;
    }),
  );

  @override
  Future<dynamic> close([int? closeCode, String? closeReason]) {
    _diagnostics.onStateChanged(WsConnectionState.closing, url: _url);
    return _inner.close(closeCode, closeReason);
  }

  @override
  Future<dynamic> get done => _inner.done;
}
