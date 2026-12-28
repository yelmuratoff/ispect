import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:ispectify/ispectify.dart';
import 'package:ispectify_dio/ispectify_dio.dart';
import 'package:test/test.dart';

const _url = 'https://api.example.com/users';

final class _Adapter implements HttpClientAdapter {
  RequestOptions? last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    last = options;
    return ResponseBody.fromString('', 200);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late ISpectLogger logger;
  late _Adapter adapter;
  late Dio dio;

  Dio buildDio({List<String> hosts = const ['api.example.com']}) => Dio()
    ..httpClientAdapter = adapter
    ..interceptors.addAll([
      ISpectDioTraceContextInterceptor(TraceContextPolicy(hosts: hosts)),
      ISpectDioInterceptor(logger: logger),
    ]);

  Object? sent() => adapter.last!.headers['traceparent'];

  setUp(() {
    logger = ISpectLogger(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
    adapter = _Adapter();
    dio = buildDio();
  });

  test('adds traceparent for a listed host and logs it', () async {
    await dio.get<dynamic>(_url);

    expect(sent(), matches(RegExp(r'^00-[0-9a-f]{32}-[0-9a-f]{16}-01$')));
    expect(
      logger.history.first.additionalData.toString(),
      contains(sent()! as String),
    );
  });

  test('adds nothing for a foreign host', () async {
    await dio.get<dynamic>('https://other.example.com');

    expect(sent(), isNull);
  });

  test('adds nothing with an empty list', () async {
    await buildDio(hosts: const []).get<dynamic>(_url);

    expect(sent(), isNull);
  });

  test('adds nothing over http to a remote host', () async {
    await dio.get<dynamic>('http://api.example.com');

    expect(sent(), isNull);
  });

  test('keeps an existing traceparent in any letter case', () async {
    await dio.get<dynamic>(
      _url,
      options: Options(headers: {'TraceParent': 'existing'}),
    );

    final values = [
      for (final MapEntry(:key, :value) in adapter.last!.headers.entries)
        if (key.toLowerCase() == 'traceparent') value,
    ];
    expect(values, ['existing']);
  });
}
