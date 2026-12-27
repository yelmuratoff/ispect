import 'package:http/http.dart' as http;
import 'package:http_interceptor/http_interceptor.dart' show InterceptedClient;
import 'package:ispectify/ispectify.dart';
import 'package:ispectify_http/ispectify_http.dart';
import 'package:test/test.dart';

final _url = Uri.parse('https://api.example.com/users');

final class _Client extends http.BaseClient {
  http.BaseRequest? last;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    last = request;
    return http.StreamedResponse(
      const Stream.empty(),
      200,
      contentLength: 0,
      request: request,
    );
  }
}

void main() {
  late ISpectLogger logger;
  late _Client inner;
  late http.Client client;

  http.Client buildClient({List<String> hosts = const ['api.example.com']}) =>
      InterceptedClient.build(
        interceptors: [
          ISpectHttpTraceContextInterceptor(TraceContextPolicy(hosts: hosts)),
          ISpectHttpInterceptor(logger: logger),
        ],
        client: inner,
      );

  String? sent() => inner.last!.headers['traceparent'];

  setUp(() {
    logger = ISpectLogger(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
    inner = _Client();
    client = buildClient();
  });

  test('adds traceparent for a listed host and logs it', () async {
    await client.get(_url);

    expect(sent(), matches(RegExp(r'^00-[0-9a-f]{32}-[0-9a-f]{16}-01$')));
    expect(
      logger.history.first.additionalData.toString(),
      contains(sent()),
    );
  });

  test('adds nothing for a foreign host', () async {
    await client.get(Uri.parse('https://other.example.com'));

    expect(sent(), isNull);
  });

  test('adds nothing with an empty list', () async {
    await buildClient(hosts: const []).get(_url);

    expect(sent(), isNull);
  });

  test('adds nothing over http to a remote host', () async {
    await client.get(Uri.parse('http://api.example.com'));

    expect(sent(), isNull);
  });

  test('keeps an existing traceparent in any letter case', () async {
    await client.get(_url, headers: {'TraceParent': 'existing'});

    expect(sent(), 'existing');
  });
}
