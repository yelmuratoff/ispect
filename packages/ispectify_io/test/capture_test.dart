import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:http/http.dart' as http;
import 'package:http_interceptor/http_interceptor.dart' show InterceptedClient;
import 'package:ispectify/ispectify.dart';
import 'package:ispectify_dio/ispectify_dio.dart';
import 'package:ispectify_http/ispectify_http.dart';
import 'package:ispectify_io/ispectify_io.dart';
import 'package:test/test.dart';

final class _CountingOverrides extends HttpOverrides {
  int clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

void _echo(WebSocket socket) => socket.listen(socket.add);

void main() {
  late HttpServer server;
  late Uri base;
  late ISpectLogger logger;
  late List<String> paths;

  setUp(() async {
    paths = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = Uri.parse('http://127.0.0.1:${server.port}');
    server.listen((request) async {
      if (WebSocketTransformer.isUpgradeRequest(request)) {
        await WebSocketTransformer.upgrade(request).then(_echo);
        return;
      }
      paths.add(request.uri.path);
      if (request.uri.path == '/broken') {
        (await request.response.detachSocket(writeHeaders: false)).destroy();
        return;
      }
      final body = await utf8.decoder.bind(request).join();
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode({'received': body}));
      await request.response.close();
    });
    logger = ISpectLogger(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
  });

  tearDown(() async {
    await server.close(force: true);
    await logger.dispose();
  });

  HttpClient client({
    HttpOverrides? previous,
    ISpectIoSettings settings = const ISpectIoSettings(),
  }) {
    final overrides = ISpectHttpOverrides(
      logger: logger,
      settings: settings,
      previous: previous,
    );
    final created = overrides.createHttpClient(null);
    addTearDown(() => created.close(force: true));
    return created;
  }

  void useOverride() {
    final previous = HttpOverrides.current;
    HttpOverrides.global = ISpectHttpOverrides(logger: logger);
    addTearDown(() => HttpOverrides.global = previous);
  }

  Future<PausedNetworkRequest> nextPaused(ISpectNetworkRules rules) async {
    while (rules.paused.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    return rules.paused.single;
  }

  ISpectNetworkRules pausingRules() {
    const rule = NetworkRule(
      id: 'pause',
      name: 'Pause',
      match: NetworkRuleMatch(),
      action: NetworkPauseAction(),
    );
    return ISpectNetworkRules()..put(rule);
  }

  List<ISpectLogData> entries(String key) =>
      logger.history.where((entry) => entry.key == key).toList();

  List<ISpectLogData> requests() => entries(ISpectLogType.httpRequest.key);
  List<ISpectLogData> responses() => entries(ISpectLogType.httpResponse.key);
  List<ISpectLogData> errors() => entries(ISpectLogType.httpError.key);

  List<ISpectLogData> ioEntries() => logger.history
      .where((entry) => entry.additionalData?[TraceKeys.source] == 'dart:io')
      .toList();

  Object? meta(ISpectLogData entry, String key) =>
      (entry.additionalData![TraceKeys.meta] as Map<String, dynamic>)[key];

  Future<String> read(HttpClientRequest request) async {
    final response = await request.close();
    return response.transform(utf8.decoder).join();
  }

  test('a GET is recorded once with one request id', () async {
    final request = await client().getUrl(base.resolve('/users'));
    final body = await read(request);

    expect(jsonDecode(body), {'received': ''});
    expect(requests(), hasLength(1));
    expect(responses(), hasLength(1));
    expect(
      meta(responses().single, NetworkJsonKeys.requestId),
      meta(requests().single, NetworkJsonKeys.requestId),
    );
    expect(meta(responses().single, NetworkJsonKeys.statusCode), 200);
    expect(responses().single.additionalData.toString(), contains('dart:io'));
  });

  test('a JSON POST carries bodies and masks credentials', () async {
    final request = await client().postUrl(base.resolve('/login'));
    request.headers
      ..contentType = ContentType.json
      ..set('authorization', 'Bearer synthetic-secret-token');
    request.write(jsonEncode({'password': 'synthetic-secret-password'}));
    final body = await read(request);

    expect(body, contains('synthetic-secret-password'));
    final sent = meta(requests().single, NetworkJsonKeys.requestData)! as Map;
    expect(
      sent[NetworkJsonKeys.headers],
      containsPair('authorization', contains('[REDACTED]')),
    );
    expect(
      sent[NetworkJsonKeys.data],
      containsPair('password', contains('[REDACTED]')),
    );
    final logged = logger.history
        .map((entry) => '${entry.message} ${entry.additionalData}')
        .join();
    expect(logged, isNot(contains('synthetic-secret-token')));
    expect(logged, isNot(contains('synthetic-secret-password')));
  });

  test('a request the chain rejects has no request entry', () async {
    final filtered = client(
      settings: ISpectIoSettings(
        requestChain: NetworkFilterChain.fromPredicate(
          (request) => request.uri.path != '/skipped',
        ),
      ),
    );

    await read(await filtered.getUrl(base.resolve('/skipped')));
    expect(requests(), isEmpty);

    await read(await filtered.getUrl(base.resolve('/kept')));
    expect(requests(), hasLength(1));
  });

  test('a failed connection is recorded and still thrown', () async {
    final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = closed.port;
    await closed.close();

    await expectLater(
      client().getUrl(Uri.parse('http://127.0.0.1:$port/')),
      throwsA(isA<SocketException>()),
    );

    expect(requests(), hasLength(1));
    expect(errors(), hasLength(1));
  });

  test('a body the app never reads is still recorded', () async {
    final request = await client().getUrl(base.resolve('/unread'));
    final response = await request.close();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(responses(), hasLength(1));
    expect(await response.transform(utf8.decoder).join(), contains('received'));
    expect(responses(), hasLength(1));
  });

  test('a cancelled read records one response', () async {
    final request = await client().getUrl(base.resolve('/cancelled'));
    final response = await request.close();

    await response.listen((_) {}).cancel();

    expect(responses(), hasLength(1));
  });

  test('a WebSocket still connects', () async {
    final previous = HttpOverrides.current;
    HttpOverrides.global = ISpectHttpOverrides(logger: logger);
    addTearDown(() => HttpOverrides.global = previous);

    final socket = (await WebSocket.connect('ws://127.0.0.1:${server.port}/ws'))
      ..add('ping');

    expect(await socket.first, 'ping');
    await socket.close();
  });

  test('a previous override still creates the client', () async {
    final previous = _CountingOverrides();

    await read(await client(previous: previous).getUrl(base));

    expect(previous.clients, 1);
    expect(responses(), hasLength(1));
  });

  test('install wraps the current override once', () {
    final previous = HttpOverrides.current;
    addTearDown(() => HttpOverrides.global = previous);

    ISpectHttpOverrides.install(logger: logger);
    final installed = HttpOverrides.current;
    ISpectHttpOverrides.install(logger: logger);

    expect(installed, isA<ISpectHttpOverrides>());
    expect(HttpOverrides.current, same(installed));
  });

  test('a Dio request is recorded once', () async {
    final previous = HttpOverrides.current;
    HttpOverrides.global = ISpectHttpOverrides(logger: logger);
    addTearDown(() => HttpOverrides.global = previous);
    final dio = Dio()..interceptors.add(ISpectDioInterceptor(logger: logger));
    addTearDown(dio.close);

    await dio.getUri<Object?>(base.resolve('/dio'));

    expect(requests(), hasLength(1));
    expect(responses(), hasLength(1));
  });

  test('a Dio request with query parameters is recorded once', () async {
    final previous = HttpOverrides.current;
    HttpOverrides.global = ISpectHttpOverrides(logger: logger);
    addTearDown(() => HttpOverrides.global = previous);
    final dio = Dio(BaseOptions(baseUrl: '$base'))
      ..interceptors.add(ISpectDioInterceptor(logger: logger));
    addTearDown(dio.close);

    await dio.get<Object?>(
      '/search',
      queryParameters: {
        'q': 'two words',
        'page': 2,
        'tag': ['a', 'b'],
      },
    );

    expect(requests(), hasLength(1));
    expect(responses(), hasLength(1));
  });

  test('an http request is recorded once', () async {
    final previous = HttpOverrides.current;
    HttpOverrides.global = ISpectHttpOverrides(logger: logger);
    addTearDown(() => HttpOverrides.global = previous);
    final intercepted = InterceptedClient.build(
      interceptors: [ISpectHttpInterceptor(logger: logger)],
    );
    addTearDown(intercepted.close);

    await intercepted.get(base.resolve('/http'));

    expect(requests(), hasLength(1));
    expect(responses(), hasLength(1));
  });

  test('a Dio request its filter skips is not recorded here', () async {
    useOverride();
    final dio = Dio()
      ..interceptors.add(
        ISpectDioInterceptor(
          logger: logger,
          settings: ISpectDioInterceptorSettings(
            requestChain: NetworkFilterChain.fromPredicate((_) => false),
          ),
        ),
      );
    addTearDown(dio.close);

    await dio.getUri<Object?>(base.resolve('/filtered'));

    expect(paths, ['/filtered']);
    expect(requests(), isEmpty);
    expect(ioEntries(), isEmpty);
  });

  test('an http request its filter skips is not recorded here', () async {
    useOverride();
    final intercepted = InterceptedClient.build(
      interceptors: [
        ISpectHttpInterceptor(
          logger: logger,
          settings: ISpectHttpInterceptorSettings(
            requestChain: NetworkFilterChain.fromPredicate((_) => false),
          ),
        ),
      ],
    );
    addTearDown(intercepted.close);

    await intercepted.get(base.resolve('/filtered'));

    expect(paths, ['/filtered']);
    expect(requests(), isEmpty);
    expect(ioEntries(), isEmpty);
  });

  test('a Dio request with an edited URL is not recorded here', () async {
    useOverride();
    final rules = pausingRules();
    final dio = Dio()
      ..interceptors.addAll([
        ISpectDioInterceptor(logger: logger),
        ISpectDioRulesInterceptor(rules: rules),
      ]);
    addTearDown(dio.close);

    final response = dio.getUri<Object?>(base.resolve('/original'));
    final paused = await nextPaused(rules);
    paused.complete(
      ContinuePausedRequest(
        paused.request.copyWith(uri: base.resolve('/edited')),
      ),
    );
    await response;

    expect(paths, ['/edited']);
    expect(requests(), hasLength(1));
    expect(ioEntries(), isEmpty);
  });

  test('an http request with an edited URL is not recorded here', () async {
    useOverride();
    final rules = pausingRules();
    final intercepted = InterceptedClient.build(
      interceptors: [ISpectHttpInterceptor(logger: logger)],
      client: ISpectHttpRulesClient(http.Client(), rules: rules),
    );
    addTearDown(intercepted.close);

    final response = intercepted.get(base.resolve('/original'));
    final paused = await nextPaused(rules);
    paused.complete(
      ContinuePausedRequest(
        paused.request.copyWith(uri: base.resolve('/edited')),
      ),
    );
    await response;

    expect(paths, ['/edited']);
    expect(requests(), hasLength(1));
    expect(ioEntries(), isEmpty);
  });

  test('a direct request is recorded after a refused http request', () async {
    useOverride();
    final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final url = Uri.parse('http://127.0.0.1:${closed.port}/');
    await closed.close();
    final intercepted = InterceptedClient.build(
      interceptors: [ISpectHttpInterceptor(logger: logger)],
    );
    addTearDown(intercepted.close);

    await expectLater(
      intercepted.get(url),
      throwsA(isA<http.ClientException>()),
    );
    expect(ioEntries(), isEmpty);

    await expectLater(client().getUrl(url), throwsA(isA<SocketException>()));
    expect(ioEntries(), hasLength(2));
  });

  test('a direct request is recorded after a broken http response', () async {
    useOverride();
    final url = base.resolve('/broken');
    final intercepted = InterceptedClient.build(
      interceptors: [ISpectHttpInterceptor(logger: logger)],
    );
    addTearDown(intercepted.close);

    await expectLater(
      intercepted.get(url),
      throwsA(isA<http.ClientException>()),
    );
    expect(ioEntries(), isEmpty);

    final request = await client().getUrl(url);
    await expectLater(request.close(), throwsA(isA<IOException>()));
    expect(ioEntries(), hasLength(2));
  });
}
