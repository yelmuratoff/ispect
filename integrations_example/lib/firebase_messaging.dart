/// Firebase Cloud Messaging push messages in ISpect.
///
/// ```dart
/// final push = ISpectPushDiagnostics(logger: ISpect.logger)
///   ..observe(
///     received: FirebaseMessaging.onMessage,
///     opened: FirebaseMessaging.onMessageOpenedApp,
///   );
/// final initial = await FirebaseMessaging.instance.getInitialMessage();
/// if (initial != null) push.logOpened(initial);
/// ```
///
/// An entry holds the message id, the topic and the data keys. The title, body
/// and data values are logged only with `logContent: true`.
library;

import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart' show RemoteMessage;
import 'package:ispect/ispect.dart';

/// Logs received and opened push messages.
final class ISpectPushDiagnostics {
  ISpectPushDiagnostics({required ISpectLogger logger, this.logContent = false})
    : _logger = logger;

  static const _topicPrefix = '/topics/';

  final ISpectLogger _logger;

  /// Whether the title, body and data values are logged.
  final bool logContent;

  /// Logs the messages of both streams.
  ///
  /// Returns no subscription without `ISPECT_ENABLED`, and does not listen.
  List<StreamSubscription<RemoteMessage>> observe({
    Stream<RemoteMessage>? received,
    Stream<RemoteMessage>? opened,
  }) {
    if (!kISpectEnabled) return const [];
    return [
      if (received != null) received.listen(logReceived, onError: _failed),
      if (opened != null) opened.listen(logOpened, onError: _failed),
    ];
  }

  /// Logs a message that arrived.
  void logReceived(RemoteMessage message) => _log('receive', message);

  /// Logs a message that the user opened.
  void logOpened(RemoteMessage message) => _log('open', message);

  void _failed(Object error) => guardDiagnostics(
    _logger,
    () => _logger.warning('Push message stream failed: ${error.runtimeType}'),
    what: 'push error capture',
  );

  void _log(String operation, RemoteMessage message) {
    if (!kISpectEnabled) return;
    guardDiagnostics(_logger, () {
      final from = message.from;
      final body = message.notification?.body;
      _logger.push(
        source: 'fcm',
        operation: operation,
        messageId: message.messageId,
        topic: from != null && from.startsWith(_topicPrefix)
            ? from.substring(_topicPrefix.length)
            : null,
        title: logContent ? message.notification?.title : null,
        data: logContent ? message.data : null,
        meta: {
          'dataKeys': message.data.keys.toList(),
          if (logContent && body != null) 'body': body,
        },
      );
    }, what: 'push message capture');
  }
}
