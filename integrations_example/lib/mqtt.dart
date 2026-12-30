/// MQTT messages and connection changes in ISpect.
///
/// ```dart
/// client.onDisconnected = handleDisconnect;
/// final diagnostics = ISpectMqttDiagnostics(logger: ISpect.logger)
///   ..attach(client);
/// await client.connect();
/// ```
///
/// Call `attach` after setting your own callbacks: it calls them, but a callback
/// set later replaces the one that logs.
///
/// `MqttClient.published` reports only publishes that the broker confirmed, so
/// a publish with QoS 0 is not logged.
library;

import 'dart:async';
import 'dart:convert';

import 'package:ispect/ispect.dart';
import 'package:ispectify_ws/ispectify_ws.dart';
import 'package:mqtt_client/mqtt_client.dart'
    show MqttClient, MqttMessage, MqttPublishMessage, MqttReceivedMessage;

/// Logs what an [MqttClient] publishes and receives.
final class ISpectMqttDiagnostics {
  ISpectMqttDiagnostics({required ISpectLogger logger})
    : _logger = logger,
      _diagnostics = WsDiagnostics(logger: logger, source: 'mqtt');

  final ISpectLogger _logger;
  final WsDiagnostics _diagnostics;
  bool _disposed = false;

  Stream<List<MqttReceivedMessage<MqttMessage>>>? _updates;
  Stream<MqttPublishMessage>? _published;
  StreamSubscription<Object?>? _updatesSubscription;
  StreamSubscription<Object?>? _publishedSubscription;

  /// Starts to observe [client].
  void attach(MqttClient client) {
    if (!kISpectEnabled) return;

    final onConnected = client.onConnected;
    client.onConnected = () {
      _opened(client);
      onConnected?.call();
    };

    final onDisconnected = client.onDisconnected;
    client.onDisconnected = () {
      _changed(client, WsConnectionState.closed);
      onDisconnected?.call();
    };

    final onAutoReconnect = client.onAutoReconnect;
    client.onAutoReconnect = () {
      _changed(client, WsConnectionState.reconnecting);
      onAutoReconnect?.call();
    };

    final onAutoReconnected = client.onAutoReconnected;
    client.onAutoReconnected = () {
      _opened(client);
      onAutoReconnected?.call();
    };

    _listen(client);
  }

  /// Stops logging messages and connection changes.
  ///
  /// The callbacks of the app are still called.
  Future<void> dispose() async {
    _disposed = true;
    await _updatesSubscription?.cancel();
    await _publishedSubscription?.cancel();
  }

  void _opened(MqttClient client) {
    if (_disposed) return;
    _diagnostics.newConnection();
    _changed(client, WsConnectionState.open);
    _listen(client);
  }

  void _changed(MqttClient client, WsConnectionState state) {
    if (_disposed) return;
    _guard(() => _diagnostics.onStateChanged(state, url: _url(client)));
  }

  void _guard(void Function() capture) =>
      guardDiagnostics(_logger, capture, what: 'mqtt capture');

  void _listen(MqttClient client) {
    if (_disposed) return;
    _guard(() => _subscribe(client));
  }

  void _subscribe(MqttClient client) {
    final updates = client.updates;
    if (updates != null && updates != _updates) {
      unawaited(_updatesSubscription?.cancel());
      _updates = updates;
      _updatesSubscription = updates.listen((messages) {
        for (final received in messages) {
          final message = received.payload;
          if (message is! MqttPublishMessage) continue;
          _guard(
            () => _diagnostics.onReceived(
              _payload(message.payload.message),
              url: _url(client, received.topic),
            ),
          );
        }
      }, onError: _failed);
    }

    final published = client.published;
    if (published != null && published != _published) {
      unawaited(_publishedSubscription?.cancel());
      _published = published;
      _publishedSubscription = published.listen(
        (message) => _guard(
          () => _diagnostics.onSent(
            _payload(message.payload.message),
            url: _url(client, message.variableHeader?.topicName),
          ),
        ),
        onError: _failed,
      );
    }
  }

  void _failed(Object error, StackTrace stackTrace) =>
      _diagnostics.onError(error, stackTrace);

  String _url(MqttClient client, [String? topic]) {
    final server = Uri.tryParse(client.server);
    return Uri(
      scheme: 'mqtt',
      host: server != null && server.host.isNotEmpty
          ? server.host
          : client.server,
      port: client.port,
      path: topic == null ? null : '/$topic',
    ).toString();
  }

  Object _payload(List<int> bytes) {
    final size = {'bytes': bytes.length};
    try {
      final text = utf8.decode(bytes);
      final binary = text.codeUnits.any(
        (unit) => unit < 0x20 && unit != 0x09 && unit != 0x0a && unit != 0x0d,
      );
      if (binary) return size;
      try {
        final Object? json = jsonDecode(text);
        if (json is Map || json is List) return json!;
      } on FormatException {
        return text;
      }
      return text;
    } on FormatException {
      return size;
    }
  }
}
