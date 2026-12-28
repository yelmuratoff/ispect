import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:ispectify/ispectify.dart';
import 'package:ispectify_dio/ispectify_dio.dart';
import 'package:test/test.dart';

const _url = 'https://api.example.com/users';

final class _Adapter implements HttpClientAdapter {
  _Adapter({this.failure});

  final Error? failure;
  int calls = 0;
  RequestOptions? last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    last = options;
    final failure = this.failure;
    if (failure != null) throw failure;
    return ResponseBody.fromString(
      '{"real":true}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

final class _ThrowsOnce {
  bool _thrown = false;

  @override
  String toString() {
    if (_thrown) return 'value';
    _thrown = true;
    throw StateError('header');
  }
}

final class _RejectingOptions extends RequestOptions {
  _RejectingOptions({
    super.path,
    super.method,
    super.data,
    super.headers,
    super.queryParameters,
  });

  @override
  set data(Object? value) {
    if (value is Map && value['name'] == 'new') throw StateError('data');
    super.data = value;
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
  late _Adapter adapter;
  late Dio dio;

  Dio buildDio(_Adapter adapter, {bool withRules = true}) {
    final dio = Dio()..httpClientAdapter = adapter;
    dio.interceptors.add(ISpectDioInterceptor(logger: logger));
    if (withRules) {
      dio.interceptors.add(ISpectDioRulesInterceptor(rules: rules));
    }
    return dio;
  }

  setUp(() {
    logger = ISpectLogger(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
    rules = ISpectNetworkRules();
    adapter = _Adapter();
    dio = buildDio(adapter);
  });

  test('attaches itself as the dio client', () {
    expect(rules.clients, ['dio']);
  });

  test('offline fails with a connection error without sending', () async {
    rules.put(const NetworkRule.offline());

    await expectLater(
      dio.get<dynamic>(_url),
      throwsA(
        isA<DioException>().having(
          (e) => e.type,
          'type',
          DioExceptionType.connectionError,
        ),
      ),
    );

    expect(adapter.calls, 0);
    expect(_metaOf(logger.history.last)[NetworkJsonKeys.networkRule], {
      'id': 'offline',
      'name': 'Offline',
      'action': 'fail',
    });
  });

  test('timeout fails with a connection timeout', () async {
    rules.put(_rule(const NetworkFailAction(NetworkFailureKind.timeout)));

    await expectLater(
      dio.get<dynamic>(_url),
      throwsA(
        isA<DioException>().having(
          (e) => e.type,
          'type',
          DioExceptionType.connectionTimeout,
        ),
      ),
    );
  });

  test('a mock honors every response type', () async {
    rules.put(_rule(const NetworkRespondAction(body: '{"mock":true}')));

    Future<Object?> fetch(ResponseType type) async => (await dio.get<dynamic>(
          _url,
          options: Options(responseType: type),
        ))
            .data;

    expect(await fetch(ResponseType.json), {'mock': true});
    expect(await fetch(ResponseType.plain), '{"mock":true}');
    expect(await fetch(ResponseType.bytes), utf8.encode('{"mock":true}'));
    final body = (await fetch(ResponseType.stream))! as ResponseBody;
    expect(
      await utf8.decoder.bind(body.stream).join(),
      '{"mock":true}',
    );
    expect(adapter.calls, 0);
  });

  test('a rejected mock status is a bad response', () async {
    rules.put(_rule(const NetworkRespondAction(statusCode: 500)));

    await expectLater(
      dio.get<dynamic>(_url),
      throwsA(
        isA<DioException>()
            .having((e) => e.type, 'type', DioExceptionType.badResponse)
            .having((e) => e.response?.statusCode, 'status', 500),
      ),
    );
    expect(
      _metaOf(logger.history.last)[NetworkJsonKeys.networkRule],
      containsPair('action', 'respond'),
    );
  });

  test('only changed calls are marked and the hit stays out of extra',
      () async {
    await dio.get<dynamic>(_url);
    expect(
      _metaOf(logger.history.last),
      isNot(contains(NetworkJsonKeys.networkRule)),
    );

    rules.put(_rule(const NetworkDelayAction(Duration(milliseconds: 1))));
    await dio.get<dynamic>(_url);

    expect(adapter.calls, 2);
    expect(
      _metaOf(logger.history.last)[NetworkJsonKeys.networkRule],
      containsPair('action', 'delay'),
    );
    expect(
      logger.history.map((log) => log.additionalData.toString()).join(),
      isNot(contains('_ispect_rule')),
    );
  });

  test('a retry of the same options does not keep the marker', () async {
    rules.put(
      _rule(
        const NetworkFailAction(NetworkFailureKind.noConnection),
        maxCalls: 1,
      ),
    );
    late RequestOptions options;
    try {
      await dio.get<dynamic>(_url);
    } on DioException catch (error) {
      options = error.requestOptions;
    }

    await dio.fetch<dynamic>(options);

    expect(adapter.calls, 1);
    expect(
      _metaOf(logger.history.last),
      isNot(contains(NetworkJsonKeys.networkRule)),
    );
  });

  test('cancel ends a delay at once', () async {
    rules.put(_rule(const NetworkDelayAction(Duration(seconds: 30))));
    final token = CancelToken();
    final request = dio.get<dynamic>(_url, cancelToken: token);
    final expectation = expectLater(
      request,
      throwsA(
        isA<DioException>().having(
          (e) => e.type,
          'type',
          DioExceptionType.cancel,
        ),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 10));

    token.cancel();

    await expectation.timeout(const Duration(seconds: 1));
    expect(adapter.calls, 0);
  });

  test('an adapter failure reaches the app unchanged', () async {
    final failure = StateError('adapter');

    for (final withRules in [false, true]) {
      final client = buildDio(
        _Adapter(failure: failure),
        withRules: withRules,
      );
      await expectLater(
        client.get<dynamic>(_url),
        throwsA(
          isA<DioException>().having((e) => e.error, 'error', same(failure)),
        ),
      );
    }
  });

  test('a mock that cannot be built lets the request continue', () async {
    rules.put(_rule(const NetworkRespondAction(body: Object())));

    final response = await dio.get<dynamic>(_url);

    expect(response.data, {'real': true});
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
        await dio.get<dynamic>(_url);
      } on DioException catch (_) {}

      final marker = _metaOf(logger.history.last)[NetworkJsonKeys.networkRule];
      expect(marker, containsPair('id', 'rule'));
      expect(marker, contains('name'));
      expect(
        logger.history.map((log) => log.additionalData.toString()).join(),
        isNot(contains(secret)),
      );
    }
  });

  Future<PausedNetworkRequest> nextPaused() async {
    while (rules.paused.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    return rules.paused.single;
  }

  test('an edited header and body reach the transport', () async {
    rules.put(_rule(const NetworkPauseAction()));
    final response = dio.post<dynamic>(
      _url,
      data: {'name': 'old'},
      options: Options(headers: {'x-test': 'old'}),
    );
    final paused = await nextPaused();
    final original = paused.request;

    paused.complete(
      ContinuePausedRequest(
        original.copyWith(
          headers: {...original.headers, 'x-test': 'new'},
          body: const JsonReplayBody({'name': 'new'}),
        ),
      ),
    );
    await response;

    expect(adapter.last!.headers['x-test'], 'new');
    expect(adapter.last!.data, {'name': 'new'});
    expect(
      (_metaOf(logger.history.last)[NetworkJsonKeys.networkRule]
          as Map)['action'],
      'pause',
    );
  });

  test('a failed snapshot sends the request without a marker', () async {
    rules.put(_rule(const NetworkPauseAction()));
    final header = _ThrowsOnce();
    dio.interceptors.insert(
      dio.interceptors.length - 1,
      InterceptorsWrapper(
        onRequest: (options, handler) {
          options.headers['x-broken'] = header;
          handler.next(options);
        },
      ),
    );

    await dio.get<dynamic>(_url).timeout(const Duration(seconds: 2));

    expect(adapter.calls, 1);
    expect(adapter.last!.headers['x-broken'], same(header));
    expect(logger.history.last.key, ISpectLogType.httpResponse.key);
    expect(
      _metaOf(logger.history.last),
      isNot(contains(NetworkJsonKeys.networkRule)),
    );
  });

  test('a failed edit sends the original request without a marker', () async {
    rules.put(_rule(const NetworkPauseAction()));
    final response = dio.fetch<dynamic>(
      _RejectingOptions(
        path: _url,
        method: 'POST',
        data: {'name': 'old'},
        headers: {'x-test': 'old'},
        queryParameters: {'page': '1'},
      ),
    );
    final paused = await nextPaused();
    final original = paused.request;

    paused.complete(
      ContinuePausedRequest(
        original.copyWith(
          method: 'PUT',
          uri: Uri.parse('$_url/edited'),
          headers: {...original.headers, 'x-test': 'new'},
          body: const JsonReplayBody({'name': 'new'}),
        ),
      ),
    );
    await response.timeout(const Duration(seconds: 2));

    expect(adapter.last!.method, 'POST');
    expect(adapter.last!.uri, Uri.parse('$_url?page=1'));
    expect(adapter.last!.headers['x-test'], 'old');
    expect(adapter.last!.data, {'name': 'old'});
    expect(logger.history.last.key, ISpectLogType.httpResponse.key);
    expect(
      _metaOf(logger.history.last),
      isNot(contains(NetworkJsonKeys.networkRule)),
    );
  });

  test('a paused request can fail without sending', () async {
    rules.put(_rule(const NetworkPauseAction()));
    final expectation = expectLater(
      dio.get<dynamic>(_url),
      throwsA(isA<DioException>()),
    );

    (await nextPaused()).complete(
      const FailPausedRequest(NetworkFailureKind.noConnection),
    );

    await expectation;
    expect(adapter.calls, 0);
    expect(
      _metaOf(logger.history.last)[NetworkJsonKeys.networkRule],
      containsPair('action', 'fail'),
    );
  });

  test('a response given to a paused request is marked as a mock', () async {
    rules.put(_rule(const NetworkPauseAction()));
    final response = dio.get<dynamic>(_url);

    (await nextPaused()).complete(
      const RespondToPausedRequest(
        NetworkRespondAction(statusCode: 201, body: '{"mock":true}'),
      ),
    );

    expect((await response).data, {'mock': true});
    expect(adapter.calls, 0);
    expect(
      _metaOf(logger.history.last)[NetworkJsonKeys.networkRule],
      containsPair('action', 'respond'),
    );
  });

  test('cancelling ends a pause at once', () async {
    rules.put(_rule(const NetworkPauseAction()));
    final token = CancelToken();
    final expectation = expectLater(
      dio.get<dynamic>(_url, cancelToken: token),
      throwsA(
        isA<DioException>()
            .having((e) => e.type, 'type', DioExceptionType.cancel),
      ),
    );
    await nextPaused();

    token.cancel();

    await expectation.timeout(const Duration(seconds: 1));
    await Future<void>.delayed(Duration.zero);
    expect(rules.paused, isEmpty);
    expect(adapter.calls, 0);
  });

  test('a secret in a mocked body is masked in history', () async {
    rules.put(
      _rule(
        const NetworkRespondAction(body: {'password': 'synthetic-secret'}),
      ),
    );

    await dio.get<dynamic>(_url);

    expect(
      logger.history.map((log) => log.additionalData.toString()).join(),
      isNot(contains('synthetic-secret')),
    );
  });
}
