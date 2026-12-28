import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:http/http.dart' as http;
import 'package:http_interceptor/http_interceptor.dart' as http_interceptor;
import 'package:ispect/ispect.dart';
import 'package:ispect_example/examples/example_app.dart';
import 'package:ispectify_dio/ispectify_dio.dart';
import 'package:ispectify_http/ispectify_http.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final logger = ISpectFlutter.init();
  final navigatorObserver = ISpectNavigatorObserver();

  // Register capture only in ISpect-enabled builds so the interceptors and
  // their in-memory diagnostics tree-shake away when ISPECT_ENABLED is omitted.
  final dio = Dio();
  final sseDio = Dio()..httpClientAdapter = _LocalSseAdapter();
  final client = http_interceptor.InterceptedClient.build(
    client: kISpectEnabled ? ISpectHttpRulesClient(http.Client()) : null,
    interceptors: [
      if (kISpectEnabled) ISpectHttpInterceptor(logger: logger),
    ],
  );
  if (kISpectEnabled) {
    // The rules interceptor goes after the logging one, so the request is
    // logged first and a changed result is marked in the log.
    dio.interceptors.addAll([
      ISpectDioInterceptor(logger: logger),
      ISpectDioRulesInterceptor(),
    ]);
    sseDio.interceptors.add(ISpectDioInterceptor(logger: logger));
  }

  ISpect.run(
    () => runApp(
      buildExampleApp(
        title: 'ISpect network example',
        observer: navigatorObserver,
        home: _NetworkPage(dio: dio, sseDio: sseDio, client: client),
      ),
    ),
    logger: logger,
  );
}

final class _NetworkPage extends StatelessWidget {
  const _NetworkPage({
    required this.dio,
    required this.sseDio,
    required this.client,
  });

  final Dio dio;
  final Dio sseDio;
  final http_interceptor.InterceptedClient client;

  /// One request per item, the pattern the timeline reports as frequent calls.
  Future<void> _sendBurst() => Future.wait([
        for (var id = 1; id <= 8; id++)
          dio.get<void>('https://jsonplaceholder.typicode.com/users/$id'),
      ]);

  Future<void> _readEvents() async {
    final response = await sseDio.get<ResponseBody>(
      'https://sse.example.invalid/events',
      options: Options(responseType: ResponseType.stream),
    );
    await response.data?.stream.drain<void>();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Dio and http')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ElevatedButton(
                onPressed: () => dio.get<void>('https://example.com'),
                child: const Text('Send a Dio request'),
              ),
              ElevatedButton(
                onPressed: () => client.get(Uri.https('example.com', '/')),
                child: const Text('Send an http request'),
              ),
              ElevatedButton(
                onPressed: _sendBurst,
                child: const Text('Send an N+1 burst'),
              ),
              ElevatedButton(
                onPressed: _readEvents,
                child: const Text('Read server-sent events'),
              ),
            ],
          ),
        ),
      );
}

/// Serves an event stream from memory, so the example needs no SSE server.
final class _LocalSseAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async =>
      ResponseBody(
        _events(),
        200,
        headers: {
          Headers.contentTypeHeader: ['text/event-stream'],
        },
      );

  Stream<Uint8List> _events() async* {
    for (var tick = 1; tick <= 5; tick++) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      yield utf8.encode('id: $tick\nevent: tick\ndata: {"tick": $tick}\n\n');
    }
  }

  @override
  void close({bool force = false}) {}
}
