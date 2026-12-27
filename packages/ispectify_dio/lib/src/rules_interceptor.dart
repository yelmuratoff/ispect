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
    final delay = switch (hit.rule.action) {
      NetworkDelayAction(:final delay) => delay,
      NetworkRespondAction(:final delay) => delay,
      NetworkFailAction() => Duration.zero,
    };
    if (delay <= Duration.zero) {
      _apply(hit, options, handler);
      return;
    }
    final timer = Timer(delay, () => _apply(hit, options, handler));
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
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) {
    switch (hit.rule.action) {
      case NetworkDelayAction():
        handler.next(options);
      case NetworkFailAction(:final kind):
        handler.reject(_failure(hit.rule, kind, options), true);
      case final NetworkRespondAction action:
        _respond(action, options, handler);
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
