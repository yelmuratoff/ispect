import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_interceptor/http_interceptor.dart' show InterceptedClient;
import 'package:ispectify/ispectify.dart';
import 'package:ispectify_http/ispectify_http.dart';
import 'package:test/test.dart';

const _body = 'data: {"token":"synthetic-secret-value"}\n\n';

final class _Client extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(
        Stream.value(utf8.encode(_body)),
        200,
        request: request,
        headers: {'content-type': 'text/event-stream'},
      );
}

void main() {
  test('records events without changing the stream', () async {
    final logger = ISpectLogger(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
    final client = InterceptedClient.build(
      interceptors: [ISpectHttpInterceptor(logger: logger)],
      client: _Client(),
    );

    final response = await client.send(
      http.Request('GET', Uri.parse('https://api.example.com/events')),
    );

    expect(await response.stream.bytesToString(), _body);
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
