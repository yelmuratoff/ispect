import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_interceptor/http_interceptor.dart' show InterceptedClient;
import 'package:ispectify/ispectify.dart';
import 'package:ispectify_http/ispectify_http.dart';
import 'package:test/test.dart';

final _url = Uri.parse('https://api.example.com/users');

final class _Client extends http.BaseClient {
  _Client({this.failure});

  final Error? failure;
  int calls = 0;
  bool closed = false;
  http.BaseRequest? last;
  List<int>? lastBody;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    calls++;
    last = request;
    lastBody = request.finalized ? null : await request.finalize().toBytes();
    final failure = this.failure;
    if (failure != null) throw failure;
    final bytes = utf8.encode('{"real":true}');
    return http.StreamedResponse(
      Stream.value(bytes),
      200,
      contentLength: bytes.length,
      request: request,
      headers: {'content-type': 'application/json'},
    );
  }

  @override
  void close() => closed = true;
}

final class _BrokenRequest extends http.Request {
  _BrokenRequest(super.method, super.url);

  bool broken = false;

  @override
  Uint8List get bodyBytes {
    if (!broken) return super.bodyBytes;
    broken = false;
    throw StateError('body');
  }
}

final class _Breaking extends http.BaseClient {
  _Breaking(this.inner);

  final http.Client inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (request is _BrokenRequest) request.broken = true;
    return inner.send(request);
  }
}

NetworkRule _rule(NetworkRuleAction action, {int? maxCalls}) => NetworkRule(
      id: 'rule',
      name: 'Test rule',
      match: NetworkRuleMatch(maxCalls: maxCalls),
      action: action,
    );

Map<dynamic, dynamic> _metaOf(ISpectLogData log) =>
    log.additionalData![TraceKeys.meta] as Map;

void main() {
  late ISpectLogger logger;
  late ISpectNetworkRules rules;
  late _Client inner;
  late http.Client client;

  http.Client buildClient(http.Client inner) => InterceptedClient.build(
        interceptors: [ISpectHttpInterceptor(logger: logger)],
        client: ISpectHttpRulesClient(inner, rules: rules),
      );

  String history() =>
      logger.history.map((log) => log.additionalData.toString()).join();

  setUp(() {
    logger = ISpectLogger(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
    rules = ISpectNetworkRules();
    inner = _Client();
    client = buildClient(inner);
  });

  test('attaches itself as the http client', () {
    expect(rules.clients, ['http']);
  });

  test('close closes the wrapped client', () {
    ISpectHttpRulesClient(inner, rules: rules).close();

    expect(inner.closed, isTrue);
  });

  test('offline throws a client exception without sending', () async {
    rules.put(const NetworkRule.offline());

    await expectLater(
      client.get(_url),
      throwsA(
        isA<http.ClientException>().having((e) => e.uri, 'uri', _url),
      ),
    );

    expect(inner.calls, 0);
    final error = logger.history.last;
    expect(error.key, ISpectLogType.httpError.key);
    expect(_metaOf(error)[NetworkJsonKeys.networkRule], {
      'id': 'offline',
      'name': 'Offline',
      'action': 'fail',
    });
    expect(
      _metaOf(error)[NetworkJsonKeys.requestId],
      _metaOf(logger.history.first)[NetworkJsonKeys.requestId],
    );
  });

  test('timeout throws a timeout exception', () async {
    rules.put(_rule(const NetworkFailAction(NetworkFailureKind.timeout)));

    await expectLater(client.get(_url), throwsA(isA<TimeoutException>()));
    expect(inner.calls, 0);
  });

  test('a mock sets the body, headers and length', () async {
    rules.put(_rule(const NetworkRespondAction(body: {'mock': true})));

    final response = await client.get(_url);

    expect(response.body, '{"mock":true}');
    expect(response.headers['content-type'], 'application/json');
    expect(response.contentLength, response.bodyBytes.length);
    expect(response.request?.url, _url);
    expect(inner.calls, 0);
    expect(
      _metaOf(logger.history.last)[NetworkJsonKeys.networkRule],
      containsPair('action', 'respond'),
    );
  });

  test('a mock can be read with Response.fromStream', () async {
    rules.put(_rule(const NetworkRespondAction(body: 'mock')));

    final streamed = await client.send(http.Request('GET', _url));
    final response = await http.Response.fromStream(streamed);

    expect(response.body, 'mock');
  });

  test('a multipart request can be answered by a mock', () async {
    rules.put(_rule(const NetworkRespondAction(statusCode: 201)));
    final request = http.MultipartRequest('POST', _url)
      ..fields['name'] = 'value';

    final response = await client.send(request);

    expect(response.statusCode, 201);
    expect(request.finalized, isTrue);
    expect(inner.calls, 0);
  });

  test('a mocked error status is returned and marked', () async {
    rules.put(_rule(const NetworkRespondAction(statusCode: 500)));

    final response = await client.get(_url);

    expect(response.statusCode, 500);
    expect(logger.history.last.key, ISpectLogType.httpError.key);
    expect(
      _metaOf(logger.history.last)[NetworkJsonKeys.networkRule],
      containsPair('action', 'respond'),
    );
  });

  test('only changed calls are marked', () async {
    await client.get(_url);
    expect(
      _metaOf(logger.history.last),
      isNot(contains(NetworkJsonKeys.networkRule)),
    );

    rules.put(_rule(const NetworkDelayAction(Duration(milliseconds: 1))));
    await client.get(_url);

    expect(inner.calls, 2);
    expect(
      _metaOf(logger.history.last)[NetworkJsonKeys.networkRule],
      containsPair('action', 'delay'),
    );
  });

  test('a retry of the same request does not keep the marker', () async {
    rules.put(
      _rule(
        const NetworkFailAction(NetworkFailureKind.noConnection),
        maxCalls: 1,
      ),
    );
    final request = http.Request('GET', _url);
    await expectLater(
      client.send(request),
      throwsA(isA<http.ClientException>()),
    );

    final response = await client.send(request);
    await response.stream.drain<void>();

    expect(inner.calls, 1);
    expect(
      _metaOf(logger.history.last),
      isNot(contains(NetworkJsonKeys.networkRule)),
    );
  });

  test('abort ends a delay at once', () async {
    rules.put(_rule(const NetworkDelayAction(Duration(seconds: 30))));
    final trigger = Completer<void>();
    final expectation = expectLater(
      client.send(
        http.AbortableRequest('GET', _url, abortTrigger: trigger.future),
      ),
      throwsA(isA<http.RequestAbortedException>()),
    );
    await Future<void>.delayed(const Duration(milliseconds: 10));

    trigger.complete();

    await expectation.timeout(const Duration(seconds: 1));
    expect(inner.calls, 0);
  });

  test('an aborted or failed request is no longer in flight', () async {
    final url = _url.replace(path: '/released');
    rules.put(_rule(const NetworkDelayAction(Duration(seconds: 30))));
    final trigger = Completer<void>();
    final aborted = expectLater(
      client.send(
        http.AbortableRequest('GET', url, abortTrigger: trigger.future),
      ),
      throwsA(isA<http.RequestAbortedException>()),
    );
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(InFlightRequests.contains('GET', url), isTrue);

    trigger.complete();
    await aborted;
    expect(InFlightRequests.contains('GET', url), isFalse);

    rules.reset();
    client = buildClient(_Client(failure: StateError('client')));
    await expectLater(client.get(url), throwsStateError);
    expect(InFlightRequests.contains('GET', url), isFalse);
  });

  test('a client failure reaches the app unchanged and unlogged', () async {
    final failure = StateError('client');
    rules.put(_rule(const NetworkDelayAction(Duration(milliseconds: 1))));
    client = buildClient(_Client(failure: failure));

    await expectLater(client.get(_url), throwsA(same(failure)));

    expect(
      logger.history.map((log) => log.key),
      isNot(contains(ISpectLogType.httpError.key)),
    );
  });

  test('a mock that cannot be built lets the request continue', () async {
    rules.put(_rule(const NetworkRespondAction(body: Object())));

    final response = await client.get(_url);

    expect(response.body, '{"real":true}');
    expect(
      _metaOf(logger.history.last),
      isNot(contains(NetworkJsonKeys.networkRule)),
    );
  });

  test('a secret in a rule name is masked in history', () async {
    const secret = 'synthetic-secret-token-1234567890';

    for (final action in const <NetworkRuleAction>[
      NetworkDelayAction(Duration(milliseconds: 1)),
      NetworkRespondAction(),
      NetworkFailAction(NetworkFailureKind.noConnection),
      NetworkPauseAction(timeout: Duration(milliseconds: 1)),
    ]) {
      logger.clearHistory();
      rules.put(
        NetworkRule(
          id: 'rule',
          name: 'Bearer $secret',
          match: const NetworkRuleMatch(),
          action: action,
        ),
      );

      try {
        await client.get(_url);
      } on http.ClientException catch (_) {}

      expect(
        _metaOf(logger.history.last),
        contains(NetworkJsonKeys.networkRule),
      );
      expect(history(), isNot(contains(secret)));
    }
  });

  test('secrets of a failed request are masked in history', () async {
    rules.put(const NetworkRule.offline());

    await expectLater(
      client.post(
        _url.replace(queryParameters: {'token': 'synthetic-query-secret'}),
        body: '{"password":"synthetic-body-secret"}',
        headers: {'authorization': 'Bearer synthetic-header-secret'},
      ),
      throwsA(isA<http.ClientException>()),
    );

    expect(history(), isNot(contains('synthetic-query-secret')));
    expect(history(), isNot(contains('synthetic-body-secret')));
    expect(history(), isNot(contains('synthetic-header-secret')));
  });

  Future<PausedNetworkRequest> nextPaused() async {
    while (rules.paused.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    return rules.paused.single;
  }

  test('an edited header and body reach the transport', () async {
    rules.put(_rule(const NetworkPauseAction()));
    final response = client.post(
      _url,
      headers: {'x-test': 'old'},
      body: 'old',
    );
    final paused = await nextPaused();
    final original = paused.request;

    paused.complete(
      ContinuePausedRequest(
        original.copyWith(
          headers: {...original.headers, 'x-test': 'new'},
          body: const TextReplayBody('new'),
        ),
      ),
    );
    await response;

    final sent = inner.last!;
    expect(sent.headers['x-test'], 'new');
    expect(utf8.decode(inner.lastBody!), 'new');
    expect(
      _metaOf(logger.history.last),
      contains(NetworkJsonKeys.networkRule),
    );
    expect(
      _metaOf(logger.history.last)[NetworkJsonKeys.requestId],
      isNotNull,
    );
  });

  test('a failed snapshot sends the request without a marker', () async {
    rules.put(_rule(const NetworkPauseAction()));
    client = InterceptedClient.build(
      interceptors: [ISpectHttpInterceptor(logger: logger)],
      client: _Breaking(ISpectHttpRulesClient(inner, rules: rules)),
    );
    final request = _BrokenRequest('POST', _url)..body = 'old';

    final response =
        await client.send(request).timeout(const Duration(seconds: 2));
    await response.stream.drain<void>();

    expect(inner.calls, 1);
    expect(utf8.decode(inner.lastBody!), 'old');
    expect(logger.history.last.key, ISpectLogType.httpResponse.key);
    expect(
      _metaOf(logger.history.last),
      isNot(contains(NetworkJsonKeys.networkRule)),
    );
  });

  test('a failed edit sends the original request without a marker', () async {
    rules.put(_rule(const NetworkPauseAction()));
    final request = http.Request('POST', _url)
      ..encoding = latin1
      ..headers['x-test'] = 'old'
      ..body = 'old';
    final response = client.send(request);
    final paused = await nextPaused();
    final original = paused.request;

    paused.complete(
      ContinuePausedRequest(
        original.copyWith(
          method: 'PUT',
          headers: {...original.headers, 'x-test': 'new'},
          body: const TextReplayBody('новый'),
        ),
      ),
    );
    await (await response.timeout(const Duration(seconds: 2)))
        .stream
        .drain<void>();

    expect(inner.last!.method, 'POST');
    expect(inner.last!.headers['x-test'], 'old');
    expect(utf8.decode(inner.lastBody!), 'old');
    expect(logger.history.last.key, ISpectLogType.httpResponse.key);
    expect(
      _metaOf(logger.history.last),
      isNot(contains(NetworkJsonKeys.networkRule)),
    );
  });

  test('an edited multipart request keeps its boundary', () async {
    rules.put(_rule(const NetworkPauseAction()));
    final response = client.send(
      http.MultipartRequest('POST', _url)..fields['name'] = 'value',
    );
    final paused = await nextPaused();
    final original = paused.request;

    paused.complete(
      ContinuePausedRequest(
        original.copyWith(headers: {...original.headers, 'x-test': 'new'}),
      ),
    );
    await response;

    final sent = inner.last!;
    final contentType = sent.headers['content-type']!;
    expect(contentType, startsWith('multipart/form-data; boundary='));
    final boundary = contentType.split('boundary=').last;
    expect(utf8.decode(inner.lastBody!), startsWith('--$boundary\r\n'));
    expect(sent.contentLength, inner.lastBody!.length);
    expect(sent.headers['x-test'], 'new');
  });

  test('a response given to a paused request is marked as a mock', () async {
    rules.put(_rule(const NetworkPauseAction()));
    final response = client.get(_url);

    (await nextPaused()).complete(
      const RespondToPausedRequest(
        NetworkRespondAction(statusCode: 201, body: 'mock'),
      ),
    );

    expect((await response).body, 'mock');
    expect(inner.calls, 0);
    expect(
      _metaOf(logger.history.last)[NetworkJsonKeys.networkRule],
      containsPair('action', 'respond'),
    );
  });

  test('a paused request can fail and is marked as failed', () async {
    rules.put(_rule(const NetworkPauseAction()));
    final expectation = expectLater(
      client.get(_url),
      throwsA(isA<http.ClientException>()),
    );

    (await nextPaused()).complete(
      const FailPausedRequest(NetworkFailureKind.noConnection),
    );

    await expectation;
    expect(inner.calls, 0);
    expect(
      _metaOf(logger.history.last)[NetworkJsonKeys.networkRule],
      containsPair('action', 'fail'),
    );
  });

  test('abort ends a pause at once', () async {
    rules.put(_rule(const NetworkPauseAction()));
    final trigger = Completer<void>();
    final expectation = expectLater(
      client.send(
        http.AbortableRequest('GET', _url, abortTrigger: trigger.future),
      ),
      throwsA(isA<http.RequestAbortedException>()),
    );
    await nextPaused();

    trigger.complete();

    await expectation.timeout(const Duration(seconds: 1));
    expect(rules.paused, isEmpty);
    expect(inner.calls, 0);
  });

  test('a secret in a mocked body is masked in history', () async {
    rules.put(
      _rule(
        const NetworkRespondAction(body: {'password': 'synthetic-secret'}),
      ),
    );

    await client.get(_url);

    expect(history(), isNot(contains('synthetic-secret')));
  });
}
