import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:integrations_example/mqtt.dart';
import 'package:ispect/ispect.dart';
import 'package:mqtt_client/mqtt_client.dart';

const _secret = 'raw-secret-value';

StreamController<List<MqttReceivedMessage<MqttMessage>>>
_receivedController() => StreamController.broadcast(sync: true);

StreamController<MqttPublishMessage> _sentController() =>
    StreamController.broadcast(sync: true);

class _Client extends Fake implements MqttClient {
  var received = _receivedController();
  var sent = _sentController();
  bool connected = false;
  bool broken = false;

  @override
  String get server => broken ? throw StateError('no server') : 'broker.local';

  @override
  int get port => 1883;

  @override
  Stream<List<MqttReceivedMessage<MqttMessage>>>? get updates =>
      connected ? received.stream : null;

  @override
  Stream<MqttPublishMessage>? get published => connected ? sent.stream : null;

  @override
  ConnectCallback? onConnected;

  @override
  DisconnectCallback? onDisconnected;

  @override
  AutoReconnectCallback? onAutoReconnect;

  @override
  AutoReconnectCompleteCallback? onAutoReconnected;
}

MqttPublishMessage _text(String topic, String text) {
  final builder = MqttClientPayloadBuilder()..addString(text);
  return MqttPublishMessage().toTopic(topic).publishData(builder.payload!);
}

void main() {
  late ISpectLogger logger;
  late _Client client;
  late List<String> calls;
  late ISpectMqttDiagnostics diagnostics;

  setUp(() {
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    client = _Client();
    calls = [];
    client
      ..onConnected = (() => calls.add('connected'))
      ..onDisconnected = (() => calls.add('disconnected'));
    diagnostics = ISpectMqttDiagnostics(logger: logger)..attach(client);
    client
      ..connected = true
      ..onConnected!();
  });

  tearDown(() async {
    await client.received.close();
    await client.sent.close();
    await logger.dispose();
  });

  String dump() => logger.history
      .map((entry) => '${entry.message} ${entry.additionalData}')
      .join('\n');

  List<String?> keys() => [for (final entry in logger.history) entry.key];

  test('logs publish, receive and disconnect', () {
    client.sent.add(_text('home/lamp', 'turn-on'));
    client.received.add([
      MqttReceivedMessage<MqttMessage>(
        'home/door',
        _text('home/door', 'opened'),
      ),
    ]);
    client.onDisconnected!();

    expect(keys(), [
      ISpectLogType.wsState.key,
      ISpectLogType.wsSent.key,
      ISpectLogType.wsReceived.key,
      ISpectLogType.wsState.key,
    ]);
    final entries = logger.history;
    expect('${entries[1].additionalData}', contains('home/lamp'));
    expect('${entries[1].additionalData}', contains('turn-on'));
    expect('${entries[2].additionalData}', contains('home/door'));
    expect('${entries[2].additionalData}', contains('opened'));
    expect('${entries[3].additionalData}', contains('closed'));
    expect(dump(), contains('mqtt'));
    expect(calls, ['connected', 'disconnected']);
  });

  test('logs nothing after dispose and still calls the app', () async {
    await diagnostics.dispose();
    final logged = logger.history.length;
    final oldReceived = client.received;
    final oldSent = client.sent;
    client
      ..received = _receivedController()
      ..sent = _sentController()
      ..onConnected!()
      ..onDisconnected!();
    client.sent.add(_text('home/lamp', 'turn-on'));
    client.received.add([
      MqttReceivedMessage<MqttMessage>(
        'home/door',
        _text('home/door', 'opened'),
      ),
    ]);

    expect(logger.history, hasLength(logged));
    expect(calls, ['connected', 'connected', 'disconnected']);
    await oldReceived.close();
    await oldSent.close();
  });

  test('a failing capture does not stop the callbacks of the app', () {
    client
      ..broken = true
      ..onConnected!()
      ..onDisconnected!();

    expect(calls, ['connected', 'connected', 'disconnected']);
  });

  test('redacts the payload', () {
    client.sent.add(_text('home/login', '{"password":"$_secret"}'));

    expect(keys().last, ISpectLogType.wsSent.key);
    expect(dump(), isNot(contains(_secret)));
  });

  test('logs a binary payload as its size', () {
    final builder = MqttClientPayloadBuilder()
      ..addByte(0)
      ..addByte(255)
      ..addByte(1);

    client.sent.add(
      MqttPublishMessage().toTopic('home/camera').publishData(builder.payload!),
    );

    expect('${logger.history.last.additionalData}', contains('bytes: 3'));
  });
}
