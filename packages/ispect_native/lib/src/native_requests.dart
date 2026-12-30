import 'package:flutter/services.dart';
import 'package:ispect_native/src/request_settings.dart';
import 'package:ispectify/ispectify.dart';

const _channel = MethodChannel('ispect_native/requests');
const _maxOpenRequests = 256;

/// Turns the events of native clients into ISpect network entries.
final class NativeRequests {
  NativeRequests(this._logger, this._settings);

  final ISpectLogger _logger;
  final ISpectNativeRequestSettings _settings;
  final _open = <String, NetworkExchangeLog>{};
  bool _malformedHandled = false;
  String? _session;

  /// Turns native capture on and logs the events it sends.
  Future<void> listen() {
    final session = _session = generateTraceId();
    _channel.setMethodCallHandler(_receive);
    final limit = (_settings.resourceLimits ?? _logger.options.resourceLimits)
        .maxNetworkBodyBytes;
    final printsResponseBody =
        (_settings.logResponses && _settings.printResponseData) ||
        _settings.printErrorData;
    return _channel.invokeMethod<void>('listen', <String, Object?>{
      'session': session,
      'requestBodyBytes': _settings.printRequestData ? limit : 0,
      'responseBodyBytes': printsResponseBody ? limit : 0,
    });
  }

  Future<void> _receive(MethodCall call) async {
    if (call.method != 'events') return;
    final Object? batch = call.arguments;
    if (batch case {
      'session': final String session,
      'events': final List<Object?> events,
      'dropped': final int dropped,
    }) {
      if (session != _session) return;
      if (dropped > 0) {
        _logger.warning(
          'ispect_native lost $dropped events of native requests',
        );
      }
      events.forEach(_record);
    } else {
      _reportMalformed(StackTrace.current);
    }
  }

  void _record(Object? event) {
    try {
      if (event is! Map<Object?, Object?>) throw const FormatException();
      switch (event) {
        case {
          'event': 'request',
          'id': final String id,
          'source': ('okhttp' || 'urlsession') && final String source,
          'method': final String method,
          'url': final String url,
        }:
          _request(event, id: id, source: source, method: method, url: url);
        case {
          'event': 'response',
          'id': final String id,
          'status': final int status,
          'complete': final bool complete,
          'micros': final int micros,
        }:
          _response(
            event,
            id: id,
            status: status,
            complete: complete,
            duration: Duration(microseconds: micros),
          );
        case {
          'event': 'failure',
          'id': final String id,
          'error': final String error,
          'micros': final int micros,
        }:
          final message = _optional<String>(event['message']);
          final status = _optional<int>(event['status']);
          _open
              .remove(id)
              ?.failure(
                message == null ? error : '$error: $message',
                duration: Duration(microseconds: micros),
                statusCode: status,
              );
        default:
          throw const FormatException();
      }
    } on Object catch (_, stackTrace) {
      _reportMalformed(stackTrace);
    }
  }

  void _request(
    Map<Object?, Object?> event, {
    required String id,
    required String source,
    required String method,
    required String url,
  }) {
    final headers = _headers(event['headers']);
    final body = _body(event);
    final log = NetworkExchangeLog(
      logger: _logger,
      settings: _settings,
      source: source,
      method: method,
      uri: Uri.parse(url),
    );
    _open.remove(id);
    _open[id] = log;
    if (_open.length > _maxOpenRequests) _open.remove(_open.keys.first);
    final hasBody =
        body.contentType != null ||
        body.bytes != null ||
        body.overflowed ||
        body.length != 0;
    log.request(headers: headers, body: hasBody ? body : null);
  }

  void _response(
    Map<Object?, Object?> event, {
    required String id,
    required int status,
    required bool complete,
    required Duration duration,
  }) {
    final message = _optional<String>(event['message']);
    final headers = _headers(event['headers']);
    final body = _body(event, complete: complete);
    _open
        .remove(id)
        ?.response(
          statusCode: status,
          duration: duration,
          statusMessage: message,
          headers: headers,
          body: body,
          complete: complete,
        );
  }

  CapturedBody _body(Map<Object?, Object?> event, {bool complete = true}) {
    final contentType = _optional<String>(event['contentType']);
    final bytes = _optional<Uint8List>(event['body']);
    return switch (event) {
      {'length': final int length, 'overflowed': final bool overflowed} =>
        CapturedBody(
          contentType: contentType,
          length: complete ? length : -1,
          bytes: bytes,
          overflowed: overflowed,
        ),
      _ => throw const FormatException(),
    };
  }

  Map<String, Object?> _headers(Object? pairs) {
    if (pairs is! List<Object?>) throw const FormatException();
    final names = <String, String>{};
    final headers = <String, Object?>{};
    for (final pair in pairs) {
      if (pair case [final String name, final String value]) {
        final key = names.putIfAbsent(name.toLowerCase(), () => name);
        final previous = headers[key];
        headers[key] = previous == null ? value : '$previous, $value';
      } else {
        throw const FormatException();
      }
    }
    return headers;
  }

  T? _optional<T>(Object? value) {
    if (value is T?) return value;
    throw const FormatException();
  }

  void _reportMalformed(StackTrace stackTrace) {
    if (_malformedHandled) return;
    _malformedHandled = true;
    _logger.handle(
      exception: const FormatException('Invalid ispect_native request event'),
      stackTrace: stackTrace,
      message: 'ispect_native could not read a native request',
    );
  }
}
