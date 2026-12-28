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
    try {
      return await _applyRules(request);
    } on Object {
      final id = inFlightIds[request];
      if (id != null) InFlightRequests.end(id);
      rethrow;
    }
  }

  Future<http.StreamedResponse> _applyRules(http.BaseRequest request) async {
    final report = ruleFailureReporters[request];
    ruleFailureReporters[request] = null;
    var hit = _take(request);
    ruleHits[request] = hit;
    if (hit == null) return _inner.send(request);

    var action = hit.rule.action;
    if (action is NetworkPauseAction) {
      final NetworkReplayRequest original;
      try {
        original = _snapshot(request);
      } on Object {
        ruleHits[request] = null;
        return _inner.send(request);
      }
      switch (await _pause(hit, request, original)) {
        case ContinuePausedRequest(:final edited):
          return edited == null
              ? _inner.send(request)
              : _sendEdited(request, original, edited);
        case RespondToPausedRequest(:final response):
          action = response;
        case FailPausedRequest(:final kind):
          action = NetworkFailAction(kind);
      }
      hit = NetworkRuleHit(hit.rule.copyWith(action: action));
      ruleHits[request] = hit;
    }
    await _wait(
      request,
      switch (action) {
        NetworkDelayAction(:final delay) => delay,
        NetworkRespondAction(:final delay) => delay,
        NetworkFailAction() || NetworkPauseAction() => Duration.zero,
      },
    );

    switch (action) {
      case NetworkDelayAction() || NetworkPauseAction():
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

  Future<PausedRequestDecision> _pause(
    NetworkRuleHit hit,
    http.BaseRequest request,
    NetworkReplayRequest original,
  ) async {
    var aborted = false;
    void abort([Object? _]) => aborted = true;
    final decision = await _rules.pause(
      hit,
      original,
      cancelled: request is http.Abortable
          ? request.abortTrigger?.then(abort, onError: abort)
          : null,
    );
    if (!aborted) return decision;
    _discardBody(request);
    throw http.RequestAbortedException(request.url);
  }

  NetworkReplayRequest _snapshot(http.BaseRequest request) =>
      NetworkReplayRequest(
        method: request.method,
        uri: request.url,
        headers: Map.of(request.headers),
        body: _snapshotBody(request),
      );

  NetworkReplayBody? _snapshotBody(http.BaseRequest request) {
    if (request is http.MultipartRequest) {
      return MultipartReplayBody(
        fields: [
          for (final MapEntry(:key, :value) in request.fields.entries)
            MultipartReplayField(key, value),
        ],
      );
    }
    if (request is! http.Request) return const MultipartReplayBody();
    if (request.bodyBytes.isEmpty) return null;
    final contentType = request.headers['content-type'] ?? '';
    try {
      if (contentType.contains('application/x-www-form-urlencoded')) {
        return FormUrlEncodedReplayBody(request.bodyFields);
      }
      final text = request.body;
      if (contentType.contains('json')) {
        try {
          return JsonReplayBody(jsonDecode(text));
        } on FormatException {
          return TextReplayBody(text, contentType: contentType);
        }
      }
      return TextReplayBody(text, contentType: contentType);
    } on Object {
      return const MultipartReplayBody();
    }
  }

  Future<http.StreamedResponse> _sendEdited(
    http.BaseRequest request,
    NetworkReplayRequest original,
    NetworkReplayRequest edited,
  ) async {
    final http.BaseRequest sent;
    try {
      sent = _edit(request, original, edited);
    } on Object {
      ruleHits[request] = null;
      return _inner.send(request);
    }
    if (identical(sent, request)) return _inner.send(request);
    final editedId = generateTraceId();
    InFlightRequests.begin(editedId, sent.method, sent.url);
    try {
      return _ForwardedResponse(await _inner.send(sent), request);
    } finally {
      InFlightRequests.end(editedId);
    }
  }

  http.BaseRequest _edit(
    http.BaseRequest request,
    NetworkReplayRequest original,
    NetworkReplayRequest edited,
  ) {
    final body = original.body;
    final editable =
        body == null || body is JsonReplayBody || body is TextReplayBody;
    final replacesBody = editable && !identical(edited.body, body);
    if (!replacesBody &&
        edited.method == original.method &&
        edited.uri == original.uri &&
        edited.headers.length == original.headers.length &&
        edited.headers.entries
            .every((entry) => original.headers[entry.key] == entry.value)) {
      return request;
    }
    final copy = _EditedRequest(
      edited.method,
      edited.uri,
      abortTrigger: request is http.Abortable ? request.abortTrigger : null,
    )
      ..followRedirects = request.followRedirects
      ..maxRedirects = request.maxRedirects
      ..persistentConnection = request.persistentConnection
      ..headers.addAll(edited.headers);
    if (!replacesBody) {
      copy
        ..body = request.finalize()
        ..contentLength = request.contentLength;
      if (request is http.MultipartRequest) {
        copy.headers['content-type'] = request.headers['content-type']!;
      }
      return copy;
    }
    final text = switch (edited.body) {
      JsonReplayBody(:final value) => jsonEncode(value),
      TextReplayBody(:final text) => text,
      _ => '',
    };
    final bytes = request is http.Request
        ? request.encoding.encode(text)
        : utf8.encode(text);
    copy
      ..headers.remove('content-length')
      ..contentLength = bytes.length
      ..body = Stream.value(bytes);
    _discardBody(request);
    return copy;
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

final class _EditedRequest extends http.BaseRequest with http.Abortable {
  _EditedRequest(super.method, super.url, {this.abortTrigger});

  @override
  final Future<void>? abortTrigger;

  late final Stream<List<int>> body;

  @override
  http.ByteStream finalize() {
    super.finalize();
    return http.ByteStream(body);
  }
}

final class _ForwardedResponse extends http.StreamedResponse
    implements http.BaseResponseWithUrl {
  _ForwardedResponse(http.StreamedResponse source, http.BaseRequest request)
      : url = source is http.BaseResponseWithUrl
            ? (source as http.BaseResponseWithUrl).url
            : source.request?.url ?? request.url,
        super(
          source.stream,
          source.statusCode,
          contentLength: source.contentLength,
          request: request,
          headers: source.headers,
          isRedirect: source.isRedirect,
          persistentConnection: source.persistentConnection,
          reasonPhrase: source.reasonPhrase,
        );

  @override
  final Uri url;
}
