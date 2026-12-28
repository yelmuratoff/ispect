import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:ispectify/ispectify.dart';
import 'package:ispectify_dio/ispectify_dio.dart';
import 'package:test/test.dart';

const _body = 'data: {"token":"synthetic-secret-value"}\n\n';

final class _Adapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async =>
      ResponseBody.fromString(
        _body,
        200,
        headers: {
          Headers.contentTypeHeader: ['text/event-stream; charset=utf-8'],
        },
      );

  @override
  void close({bool force = false}) {}
}

void main() {
  test('records events of a stream the next interceptor sees', () async {
    final logger = ISpectLogger(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
    Stream<Uint8List>? seen;
    final dio = Dio()..httpClientAdapter = _Adapter();
    dio.interceptors
      ..add(ISpectDioInterceptor(logger: logger))
      ..add(
        InterceptorsWrapper(
          onResponse: (response, handler) {
            seen = (response.data as ResponseBody).stream;
            handler.next(response);
          },
        ),
      );

    final response = await dio.get<ResponseBody>(
      'https://api.example.com/events',
      options: Options(responseType: ResponseType.stream),
    );

    expect(identical(response.data!.stream, seen), isTrue);
    final bytes = await seen!.expand((chunk) => chunk).toList();
    expect(utf8.decode(bytes), _body);
    final events = logger.history.where(
      (log) => log.additionalData![TraceKeys.category] == sseCategory.id,
    );
    expect(events, hasLength(1));
    expect(
      '${events.single.additionalData}',
      isNot(contains('synthetic-secret-value')),
    );
  });
}
