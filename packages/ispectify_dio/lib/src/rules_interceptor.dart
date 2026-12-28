import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:ispectify/ispectify.dart';
import 'package:ispectify_dio/src/data/_data.dart';

/// Applies [ISpectNetworkRules] to the requests of a Dio client.
///
/// Add it after `ISpectDioInterceptor`, so the request is logged first and the
/// result of a changed call is marked in the log.
final class ISpectDioRulesInterceptor extends Interceptor {
  ISpectDioRulesInterceptor({ISpectNetworkRules? rules})
      : _rules = rules ?? ISpectNetworkRules.shared {
    _rules.attach('dio');
  }

  final ISpectNetworkRules _rules;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final hit = _take(options);
    if (hit == null) {
      handler.next(options);
      return;
    }
    if (hit.rule.action is NetworkPauseAction) {
      unawaited(_pause(hit, options, handler));
      return;
    }
    _run(hit, hit.rule.action, options, handler);
  }

  Future<void> _pause(
    NetworkRuleHit hit,
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    DioException? cancellation;
    final NetworkReplayRequest original;
    final PausedRequestDecision decision;
    try {
      original = _snapshot(options);
      decision = await _rules.pause(
        hit,
        original,
        cancelled: options.cancelToken?.whenCancel.then((error) {
          cancellation = error;
        }),
      );
    } on Object {
      options.extra.remove(DioRequestData.ruleExtraKey);
      handler.next(options);
      return;
    }
    final cancelled = cancellation;
    if (cancelled != null) {
      handler.reject(cancelled, true);
      return;
    }
    switch (decision) {
      case ContinuePausedRequest(:final edited):
        if (edited != null) _editOrRestore(options, original, edited);
        handler.next(options);
      case RespondToPausedRequest(:final response):
        _runDecided(hit, response, options, handler);
      case FailPausedRequest(:final kind):
        _runDecided(hit, NetworkFailAction(kind), options, handler);
    }
  }

  void _runDecided(
    NetworkRuleHit hit,
    NetworkRuleAction action,
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) {
    final decided = NetworkRuleHit(hit.rule.copyWith(action: action));
    options.extra[DioRequestData.ruleExtraKey] = decided;
    _run(decided, action, options, handler);
  }

  NetworkReplayRequest _snapshot(RequestOptions options) =>
      NetworkReplayRequest(
        method: options.method,
        uri: options.uri,
        headers: {
          for (final MapEntry(:key, :value) in options.headers.entries)
            if (value != null)
              key: value is Iterable ? value.join(', ') : '$value',
        },
        body: _snapshotBody(options),
      );

  NetworkReplayBody? _snapshotBody(RequestOptions options) {
    final data = options.data;
    if (data == null) return null;
    if (data is String) return TextReplayBody(data);
    if (data is FormData) {
      return MultipartReplayBody(
        fields: [
          for (final field in data.fields)
            MultipartReplayField(field.key, field.value),
        ],
      );
    }
    final contentType = options.contentType ?? '';
    if (data is Map &&
        contentType.contains(Headers.formUrlEncodedContentType)) {
      return FormUrlEncodedReplayBody({
        for (final MapEntry(:key, :value) in data.entries) '$key': '$value',
      });
    }
    if (data is Stream || data is List<int>) return const MultipartReplayBody();
    try {
      jsonEncode(data);
      return JsonReplayBody(data);
    } on Object {
      return const MultipartReplayBody();
    }
  }

  void _editOrRestore(
    RequestOptions options,
    NetworkReplayRequest original,
    NetworkReplayRequest edited,
  ) {
    final method = options.method;
    final path = options.path;
    final queryParameters = options.queryParameters;
    final headers = Map<String, dynamic>.of(options.headers);
    final Object? data = options.data;
    try {
      _edit(options, original, edited);
      final requestId = options.extra[NetworkJsonKeys.ispectRequestId];
      if (requestId is String) {
        InFlightRequests.begin(requestId, options.method, options.uri);
      }
    } on Object {
      options
        ..method = method
        ..path = path
        ..queryParameters = queryParameters
        ..data = data;
      options.headers
        ..clear()
        ..addAll(headers);
      options.extra.remove(DioRequestData.ruleExtraKey);
    }
  }

  void _edit(
    RequestOptions options,
    NetworkReplayRequest original,
    NetworkReplayRequest edited,
  ) {
    options.method = edited.method;
    if (edited.uri != original.uri) {
      options
        ..path = edited.uri.toString()
        ..queryParameters = <String, dynamic>{};
    }
    final kept = {for (final name in edited.headers.keys) name.toLowerCase()};
    for (final name in original.headers.keys) {
      if (!kept.contains(name.toLowerCase())) options.headers.remove(name);
    }
    for (final MapEntry(:key, :value) in edited.headers.entries) {
      if (original.headers[key] != value) options.headers[key] = value;
    }
    final body = original.body;
    final editable =
        body == null || body is JsonReplayBody || body is TextReplayBody;
    if (!editable || identical(edited.body, body)) return;
    options.headers.remove(Headers.contentLengthHeader);
    options.data = switch (edited.body) {
      JsonReplayBody(:final value) => value,
      TextReplayBody(:final text) => text,
      _ => null,
    };
  }

  void _run(
    NetworkRuleHit hit,
    NetworkRuleAction action,
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) {
    final delay = switch (action) {
      NetworkDelayAction(:final delay) => delay,
      NetworkRespondAction(:final delay) => delay,
      NetworkFailAction() || NetworkPauseAction() => Duration.zero,
    };
    if (delay <= Duration.zero) {
      _apply(hit, action, options, handler);
      return;
    }
    final timer = Timer(delay, () => _apply(hit, action, options, handler));
    final cancelled = options.cancelToken?.whenCancel;
    if (cancelled == null) return;
    unawaited(
      cancelled.then((error) {
        if (!timer.isActive) return;
        timer.cancel();
        handler.reject(error, true);
      }),
    );
  }

  NetworkRuleHit? _take(RequestOptions options) {
    if (!kISpectEnabled) return null;
    try {
      options.extra.remove(DioRequestData.ruleExtraKey);
      if (!_rules.isActive) return null;
      final hit = _rules.take(
        NetworkRuleRequest(
          method: options.method,
          uri: options.uri,
          readBody: () => options.data,
        ),
      );
      if (hit != null) options.extra[DioRequestData.ruleExtraKey] = hit;
      return hit;
    } on Object {
      return null;
    }
  }

  void _apply(
    NetworkRuleHit hit,
    NetworkRuleAction action,
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) {
    switch (action) {
      case NetworkDelayAction() || NetworkPauseAction():
        handler.next(options);
      case NetworkFailAction(:final kind):
        handler.reject(_failure(hit.rule, kind, options), true);
      case final NetworkRespondAction respond:
        _respond(respond, options, handler);
    }
  }

  DioException _failure(
    NetworkRule rule,
    NetworkFailureKind kind,
    RequestOptions options,
  ) {
    final (type, reason) = switch (kind) {
      NetworkFailureKind.noConnection => (
          DioExceptionType.connectionError,
          'no connection',
        ),
      NetworkFailureKind.timeout => (
          DioExceptionType.connectionTimeout,
          'connection timeout',
        ),
    };
    return DioException(
      requestOptions: options,
      type: type,
      message: 'ISpect rule "${rule.name}": $reason',
    );
  }

  void _respond(
    NetworkRespondAction action,
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) {
    final Response<dynamic> response;
    final bool accepted;
    try {
      response = Response<dynamic>(
        requestOptions: options,
        statusCode: action.statusCode,
        headers: Headers.fromMap(_headerValues(action)),
        data: _body(action, options.responseType),
      );
      accepted = options.validateStatus(action.statusCode);
    } on Object {
      options.extra.remove(DioRequestData.ruleExtraKey);
      handler.next(options);
      return;
    }
    if (accepted) {
      handler.resolve(response, true);
      return;
    }
    handler.reject(
      DioException(
        requestOptions: options,
        response: response,
        type: DioExceptionType.badResponse,
        message: 'ISpect rule returned status ${action.statusCode}',
      ),
      true,
    );
  }

  Map<String, List<String>> _headerValues(NetworkRespondAction action) => {
        for (final MapEntry(:key, :value) in action.headers.entries)
          key: [value],
      };

  Object? _body(NetworkRespondAction action, ResponseType type) =>
      switch (type) {
        ResponseType.json => _json(action.body),
        ResponseType.plain => _text(action.body),
        ResponseType.bytes => _bytes(action.body),
        ResponseType.stream => ResponseBody.fromBytes(
            _bytes(action.body),
            action.statusCode,
            headers: _headerValues(action),
          ),
      };

  Object? _json(Object? body) {
    if (body == null) return null;
    final text = _text(body);
    try {
      return jsonDecode(text);
    } on FormatException {
      return text;
    }
  }

  String _text(Object? body) => switch (body) {
        null => '',
        final String text => text,
        final List<int> bytes => utf8.decode(bytes, allowMalformed: true),
        _ => jsonEncode(body),
      };

  Uint8List _bytes(Object? body) => body is List<int>
      ? Uint8List.fromList(body)
      : Uint8List.fromList(utf8.encode(_text(body)));
}
