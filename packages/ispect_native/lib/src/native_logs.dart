import 'dart:async';

import 'package:flutter/services.dart';
import 'package:ispectify/ispectify.dart';

const _channel = MethodChannel('ispect_native/logs');

/// Switches native log capture and turns what it sends into ISpect entries.
final class NativeLogs {
  // ignore: close_sinks
  final _changes = StreamController<bool>.broadcast();
  Future<void> _lastCall = Future<void>.value();
  ISpectLogger? _logger;
  String? _session;
  bool _isCapturing = false;
  bool _malformedHandled = false;

  bool get isCapturing => _isCapturing;

  Stream<bool> get changes => _changes.stream;

  /// Logs to [logger] from now on and turns off a capture that is still on.
  Future<void> attach(ISpectLogger logger) {
    _logger = logger;
    _channel.setMethodCallHandler(_receive);
    return _inOrder(() async {
      try {
        await _channel.invokeMethod<void>('stop');
      } on Object {
        return;
      }
    });
  }

  Future<void> setCapture({required bool enabled}) => _inOrder(() async {
    if (enabled == _isCapturing) return;
    if (!enabled) {
      await _channel.invokeMethod<void>('stop');
      _ended();
      return;
    }
    final session = _session = generateTraceId();
    try {
      await _channel.invokeMethod<void>('start', <String, Object?>{
        'session': session,
      });
    } on Object {
      _session = null;
      rethrow;
    }
    if (_session == session) _setCapturing(true);
  });

  /// Logs the new entries of the system log and returns how many there were.
  Future<int> read() async {
    final logger = _logger;
    if (logger == null) return 0;
    final response = await _channel.invokeMapMethod<String, Object?>('read');
    if (response case {
      'entries': final List<Object?> entries,
      'dropped': final int dropped,
    }) {
      _reportDropped(logger, dropped);
      var count = 0;
      for (final entry in entries) {
        if (_log(logger, entry)) count++;
      }
      return count;
    }
    throw const FormatException('Invalid ispect_native response');
  }

  Future<void> _inOrder(Future<void> Function() call) {
    final result = _lastCall.then((_) => call());
    _lastCall = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  void _ended() {
    _session = null;
    _setCapturing(false);
  }

  void _setCapturing(bool isCapturing) {
    if (_isCapturing == isCapturing) return;
    _isCapturing = isCapturing;
    _changes.add(isCapturing);
  }

  Future<void> _receive(MethodCall call) async {
    final logger = _logger;
    if (logger == null) return;
    final Object? arguments = call.arguments;
    switch (call.method) {
      case 'entries':
        if (arguments case {
          'session': final String session,
          'entries': final List<Object?> entries,
          'dropped': final int dropped,
        }) {
          if (session != _session) return;
          _reportDropped(logger, dropped);
          for (final entry in entries) {
            _log(logger, entry);
          }
        } else {
          _reportMalformed(logger, StackTrace.current);
        }
      case 'stopped':
        if (arguments case {
          'session': final String session,
        } when session == _session) {
          _ended();
        }
    }
  }

  void _reportDropped(ISpectLogger logger, int dropped) {
    if (dropped > 0) {
      logger.warning('ispect_native lost $dropped native log entries');
    }
  }

  bool _log(ISpectLogger logger, Object? entry) {
    try {
      if (entry case [
        final int micros,
        final String level,
        final String source,
        final String message,
      ]) {
        logger.nativeLog(
          message,
          source: source,
          level: LogLevel.values.byName(level),
          time: DateTime.fromMicrosecondsSinceEpoch(micros),
        );
        return true;
      }
      throw const FormatException();
    } on Object catch (_, stackTrace) {
      _reportMalformed(logger, stackTrace);
      return false;
    }
  }

  void _reportMalformed(ISpectLogger logger, StackTrace stackTrace) {
    if (_malformedHandled) return;
    _malformedHandled = true;
    logger.handle(
      exception: const FormatException('Invalid ispect_native log entry'),
      stackTrace: stackTrace,
      message: 'ispect_native could not read a native log entry',
    );
  }
}
