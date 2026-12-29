import 'dart:io';

import 'package:ispectify/ispectify.dart';
import 'package:ispectify_io/ispectify_io.dart';
import 'package:test/test.dart';

void main() {
  late HttpServer server;
  late ISpectLogger logger;

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    logger = ISpectLogger(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
    server.listen((request) async {
      await request.drain<void>();
      await request.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
    await logger.dispose();
  });

  test('the response holds the request headers as sent', () async {
    final client = ISpectHttpOverrides(logger: logger).createHttpClient(null);
    addTearDown(() => client.close(force: true));

    final request = await client.postUrl(
      Uri.parse('http://127.0.0.1:${server.port}/empty'),
    );
    final response = await request.close();
    await response.drain<void>();

    final entry = logger.history.singleWhere(
      (entry) => entry.key == ISpectLogType.httpResponse.key,
    );
    final meta = entry.additionalData![TraceKeys.meta] as Map;
    final data = meta[NetworkJsonKeys.responseData] as Map;
    final sent = data[NetworkJsonKeys.request] as Map;
    final headers = sent[NetworkJsonKeys.headers] as Map;
    expect(headers[HttpHeaders.contentLengthHeader], '0');
    expect(headers.containsKey(HttpHeaders.transferEncodingHeader), isFalse);
  });
}
