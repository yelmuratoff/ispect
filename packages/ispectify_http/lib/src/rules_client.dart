import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:ispectify/ispectify.dart';
import 'package:ispectify_http/src/rule_hits.dart';

/// Applies [ISpectNetworkRules] to the requests of an `http` client.
///
/// Use it as the inner client of an `InterceptedClient` that carries
/// `ISpectHttpInterceptor`, so the result of a changed call is marked in the
/// log. Closing it closes the wrapped client.
final class ISpectHttpRulesClient extends http.BaseClient {
  ISpectHttpRulesClient(http.Client inner, {ISpectNetworkRules? rules})
      : _inner = inner,
        _rules = rules ?? ISpectNetworkRules.shared {
    _rules.attach('http');
  }

  final http.Client _inner;
  final ISpectNetworkRules _rules;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (!kISpectEnabled) return _inner.send(request);

    final report = ruleFailureReporters[request];
    ruleFailureReporters[request] = null;
    final hit = _take(request);
    ruleHits[request] = hit;
    if (hit == null) return _inner.send(request);

    final action = hit.rule.action;
    await _wait(
      request,
      switch (action) {
        NetworkDelayAction(:final delay) => delay,
        NetworkRespondAction(:final delay) => delay,
        NetworkFailAction() => Duration.zero,
      },
    );

    switch (action) {
      case NetworkDelayAction():
        return _inner.send(request);
      case NetworkFailAction(:final kind):
        _discardBody(request);
        final reason = switch (kind) {
          NetworkFailureKind.noConnection => 'no connection',
          NetworkFailureKind.timeout => 'connection timeout',
        };
        final message = 'ISpect rule "${hit.rule.name}": $reason';
        report?.call(hit, message);
        throw switch (kind) {
          NetworkFailureKind.noConnection =>
            http.ClientException(message, request.url),
          NetworkFailureKind.timeout => TimeoutException(message),
        };
      case final NetworkRespondAction respond:
        final http.StreamedResponse response;
        try {
          response = _response(respond, request);
        } on Object {
          ruleHits[request] = null;
          return _inner.send(request);
        }
        _discardBody(request);
        return response;
    }
  }

  @override
  void close() => _inner.close();

  NetworkRuleHit? _take(http.BaseRequest request) {
    try {
      if (!_rules.isActive) return null;
      return _rules.take(
        NetworkRuleRequest(
          method: request.method,
          uri: request.url,
          readBody: () => request is http.Request ? request.body : null,
        ),
      );
    } on Object {
      return null;
    }
  }

  Future<void> _wait(http.BaseRequest request, Duration delay) async {
    if (delay <= Duration.zero) return;
    final done = Completer<bool>();
    final timer = Timer(delay, () {
      if (!done.isCompleted) done.complete(false);
    });
    void abort([Object? _]) {
      if (done.isCompleted) return;
      timer.cancel();
      done.complete(true);
    }

    if (request case http.Abortable(:final abortTrigger?)) {
      unawaited(abortTrigger.then(abort, onError: abort));
    }
    if (!await done.future) return;
    _discardBody(request);
    throw http.RequestAbortedException(request.url);
  }

  void _discardBody(http.BaseRequest request) {
    unawaited(
      request.finalize().drain<void>().then((_) {}, onError: (Object _) {}),
    );
  }

  http.StreamedResponse _response(
    NetworkRespondAction action,
    http.BaseRequest request,
  ) {
    final headers = {
      for (final MapEntry(:key, :value) in action.headers.entries)
        key.toLowerCase(): value,
    };
    final body = action.body;
    final List<int> bytes;
    switch (body) {
      case null:
        bytes = const [];
      case final List<int> raw:
        bytes = raw;
      case final String text:
        bytes = utf8.encode(text);
        if (bytes.length != text.length) {
          headers.putIfAbsent(
            'content-type',
            () => 'text/plain; charset=utf-8',
          );
        }
      default:
        bytes = utf8.encode(jsonEncode(body));
        headers.putIfAbsent('content-type', () => 'application/json');
    }
    return http.StreamedResponse(
      Stream.value(bytes),
      action.statusCode,
      contentLength: bytes.length,
      request: request,
      headers: headers,
    );
  }
}
