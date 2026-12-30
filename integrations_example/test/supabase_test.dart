import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integrations_example/supabase.dart';
import 'package:ispect/ispect.dart';
import 'package:supabase/supabase.dart'
    show AuthClientOptions, AuthException, SupabaseClient;

const _key = 'sb_publishable_ANONKEYSECRET';
const _password = 'hunter2hunter2';
const _email = 'person@example.com';
const _token = 'realtime-secret-token';

String _dump(ISpectLogger logger) => logger.history
    .map(
      (entry) =>
          '${entry.message} ${entry.additionalData} '
          '${entry.error} ${entry.exception}',
    )
    .join('\n');

void main() {
  late ISpectLogger logger;
  late HttpServer server;

  setUp(() async {
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  });

  tearDown(() async {
    await server.close(force: true);
    await logger.dispose();
  });

  test('pairs each response with its request and masks secrets', () async {
    server.listen((request) async {
      await request.drain<void>();
      final auth = request.uri.path.contains('/auth/');
      final body = utf8.encode(
        jsonEncode(
          auth
              ? {'error_code': 'invalid_credentials', 'msg': 'Invalid login'}
              : [
                  {'id': 1, 'email': _email},
                ],
        ),
      );
      request.response
        ..statusCode = auth ? HttpStatus.badRequest : HttpStatus.ok
        ..headers.contentType = ContentType.json
        ..contentLength = body.length
        ..add(body);
      await request.response.close();
    });
    final supabase = SupabaseClient(
      'http://127.0.0.1:${server.port}',
      _key,
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: ispectSupabaseHttpClient(logger),
    );
    addTearDown(supabase.dispose);

    await supabase.from('users').select().eq('id', 1);
    await expectLater(
      supabase.auth.signInWithPassword(email: _email, password: _password),
      throwsA(isA<AuthException>()),
    );

    final entries = logger.history;
    expect(entries.map((entry) => entry.key), [
      ISpectLogType.httpRequest.key,
      ISpectLogType.httpResponse.key,
      ISpectLogType.httpRequest.key,
      ISpectLogType.httpError.key,
    ]);
    final ids = [
      for (final entry in entries)
        entry.additionalData?[TraceKeys.correlationId],
    ];
    expect(ids[0], isNotNull);
    expect(ids[1], ids[0]);
    expect(ids[2], isNotNull);
    expect(ids[3], ids[2]);
    for (final secret in ['ANONKEYSECRET', _password, _email]) {
      expect(_dump(logger), isNot(contains(secret)));
    }
  });

  test('logs realtime frames and masks secrets', () async {
    server.listen((request) async {
      final socket = await WebSocketTransformer.upgrade(request);
      socket.listen((_) async {
        socket.add(
          jsonEncode([
            null,
            '1',
            'realtime:room',
            'broadcast',
            {'email': _email, 'note': 'server-note'},
          ]),
        );
        await socket.close();
      });
    });

    final channel = ispectSupabaseTransport(logger)(
      'ws://127.0.0.1:${server.port}/realtime/v1/websocket?apikey=$_key',
      const {},
    );
    await channel.ready;
    final received = channel.stream.toList();
    channel.sink.add(
      jsonEncode([
        '1',
        '1',
        'realtime:room',
        'phx_join',
        {'access_token': _token},
      ]),
    );

    expect((await received).single, contains(_email));
    expect(
      logger.history.map((entry) => entry.key),
      containsAll([ISpectLogType.wsSent.key, ISpectLogType.wsReceived.key]),
    );
    final dump = _dump(logger);
    expect(dump, contains('server-note'));
    for (final secret in ['ANONKEYSECRET', _token, _email]) {
      expect(dump, isNot(contains(secret)));
    }
  });
}
