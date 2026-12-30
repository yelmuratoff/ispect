import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart'
    show RemoteMessage, RemoteNotification;
import 'package:flutter_test/flutter_test.dart';
import 'package:integrations_example/firebase_messaging.dart';
import 'package:ispect/ispect.dart';

const _secret = 'raw-secret-value';

const _message = RemoteMessage(
  messageId: 'message-7',
  from: '/topics/news',
  data: {'password': _secret, 'screen': 'data-value'},
  notification: RemoteNotification(title: 'title-value', body: 'body-value'),
);

void main() {
  late ISpectLogger logger;
  late StreamController<RemoteMessage> received;
  late StreamController<RemoteMessage> opened;

  setUp(() {
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    received = StreamController<RemoteMessage>(sync: true);
    opened = StreamController<RemoteMessage>(sync: true);
  });

  tearDown(() async {
    await received.close();
    await opened.close();
    await logger.dispose();
  });

  void observe({bool logContent = false}) => ISpectPushDiagnostics(
    logger: logger,
    logContent: logContent,
  ).observe(received: received.stream, opened: opened.stream);

  String dump() => logger.history
      .map((entry) => '${entry.message} ${entry.additionalData}')
      .join('\n');

  test('logs the id, topic and data keys, and no content', () {
    observe();

    received.add(_message);
    opened.add(_message);

    expect(
      [
        for (final entry in logger.history)
          entry.additionalData?[TraceKeys.operation],
      ],
      ['receive', 'open'],
    );
    final text = dump();
    expect(text, contains('message-7'));
    expect(text, contains('news'));
    expect(text, contains('screen'));
    for (final content in [
      _secret,
      'data-value',
      'title-value',
      'body-value',
    ]) {
      expect(text, isNot(contains(content)));
    }
  });

  test('logs redacted content with logContent', () {
    observe(logContent: true);

    received.add(_message);

    final text = dump();
    expect(text, contains('title-value'));
    expect(text, contains('body-value'));
    expect(text, contains('data-value'));
    expect(text, isNot(contains(_secret)));
  });
}
