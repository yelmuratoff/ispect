import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect_native/ispect_native.dart';
import 'package:ispectify/ispectify.dart';

const channel = MethodChannel('ispect_native');
const requestsChannel = MethodChannel('ispect_native/requests');
const logsChannel = MethodChannel('ispect_native/logs');

const anrTime = 1798535519396;

const anrExit = <String, Object?>{
  'reason': 6,
  'status': 0,
  'timestamp': anrTime,
  'pid': 9027,
  'importance': 100,
  'description':
      'user request after error: Input dispatching timed out '
      '(bab0274 dev.ispect.spike_host/dev.ispect.spike_host.MainActivity is '
      'not responding. Waited 5005ms for MotionEvent).',
};

Map<String, Object?> exitOf({
  required int reason,
  required int pid,
  required int timestamp,
  int status = 0,
  int importance = 100,
  String? description,
}) => {
  'reason': reason,
  'status': status,
  'timestamp': timestamp,
  'pid': pid,
  'importance': importance,
  'description': description,
};

/// A device whose launches share one journal directory.
final class FakePlatform {
  FakePlatform() {
    TestWidgetsFlutterBinding.ensureInitialized();
    answerRequests();
    answerLogs();
    addTearDown(() {
      _setHandler(null);
      unregisterLogs();
      logsChannel.setMethodCallHandler(null);
      _messenger.setMockMethodCallHandler(requestsChannel, null);
      requestsChannel.setMethodCallHandler(null);
      root.deleteSync(recursive: true);
    });
  }

  final Directory root = Directory.systemTemp.createTempSync('ispect_native');
  int calls = 0;
  final List<MethodCall> requestCalls = [];

  TestDefaultBinaryMessenger get _messenger =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// Answers the calls of the requests channel, with an error when [fails].
  void answerRequests({bool fails = false}) =>
      _messenger.setMockMethodCallHandler(requestsChannel, (call) async {
        requestCalls.add(call);
        if (fails) throw PlatformException(code: 'unavailable');
        return null;
      });

  void unregisterRequests() =>
      _messenger.setMockMethodCallHandler(requestsChannel, null);

  final List<MethodCall> logCalls = [];

  /// Answers the calls of the logs channel after [answer] completes.
  void answerLogs([Future<void> Function(MethodCall call)? answer]) =>
      _messenger.setMockMethodCallHandler(logsChannel, (call) async {
        logCalls.add(call);
        await answer?.call(call);
        return null;
      });

  void unregisterLogs() =>
      _messenger.setMockMethodCallHandler(logsChannel, null);

  List<String> get logMethods => [for (final call in logCalls) call.method];

  /// The session of the last `start` call of the logs channel.
  String get logSession =>
      (logCalls.lastWhere((call) => call.method == 'start').arguments
              as Map<Object?, Object?>)['session']!
          as String;

  /// Sends one batch of native log entries and waits for the reply.
  Future<ByteData?> sendLogEntries(
    List<Object?> entries, {
    int dropped = 0,
    String? session,
  }) => _sendLogCall('entries', {
    'session': session ?? logSession,
    'entries': entries,
    'dropped': dropped,
  });

  /// Says that capture of [session] ended by itself.
  Future<ByteData?> sendLogsStopped({String? session}) =>
      _sendLogCall('stopped', {'session': session ?? logSession});

  Future<ByteData?> _sendLogCall(String method, Object? arguments) {
    final reply = Completer<ByteData?>();
    unawaited(
      _messenger.handlePlatformMessage(
        logsChannel.name,
        logsChannel.codec.encodeMethodCall(MethodCall(method, arguments)),
        reply.complete,
      ),
    );
    return reply.future;
  }

  /// The session of the last `listen` call.
  String get requestSession =>
      (requestCalls.last.arguments as Map<Object?, Object?>)['session']!
          as String;

  /// Sends one batch of native request events and waits for the reply.
  Future<ByteData?> sendRequestEvents(
    List<Object?> events, {
    int dropped = 0,
    String? session,
  }) => sendRequestBatch({
    'session': session ?? requestSession,
    'events': events,
    'dropped': dropped,
  });

  /// Sends [batch] as it is and waits for the reply.
  Future<ByteData?> sendRequestBatch(Map<String, Object?> batch) {
    final reply = Completer<ByteData?>();
    unawaited(
      _messenger.handlePlatformMessage(
        requestsChannel.name,
        requestsChannel.codec.encodeMethodCall(MethodCall('events', batch)),
        reply.complete,
      ),
    );
    return reply.future;
  }

  String get directory => '${root.path}/ispect_native';

  File get journal => File('$directory/launches.json');

  Map<String, Object?> get storedJournal =>
      jsonDecode(journal.readAsStringSync()) as Map<String, Object?>;

  void respond({
    required int pid,
    List<Map<String, Object?>> exits = const [],
    bool lowMemoryReported = false,
  }) => _setHandler((call) async {
    calls++;
    return <String, Object?>{
      'directory': directory,
      'pid': pid,
      'lowMemoryReported': lowMemoryReported,
      'exits': exits,
    };
  });

  void fail() =>
      _setHandler((call) async => throw PlatformException(code: 'unavailable'));

  void unregister() => _setHandler(null);

  /// Starts one launch of the app at [at] and returns it with its logger.
  Future<(ISpectNative, ISpectLogger)> launch({
    required int pid,
    required int at,
    List<Map<String, Object?>> exits = const [],
    bool lowMemoryReported = false,
    ILogHistory? history,
  }) async {
    respond(pid: pid, exits: exits, lowMemoryReported: lowMemoryReported);
    final logger = newLogger(history: history);
    final native = nativeAt(at);
    await native.start(logger);
    return (native, logger);
  }

  ISpectNative nativeAt(int time) => ISpectNative.testing(
    clock: () => DateTime.fromMillisecondsSinceEpoch(time),
  );

  ISpectLogger newLogger({ILogHistory? history}) {
    final logger = ISpectLogger(
      options: ISpectLoggerOptions(useConsoleLogs: false),
      history: history,
    );
    addTearDown(logger.dispose);
    return logger;
  }

  void _setHandler(Future<Object?> Function(MethodCall call)? handler) =>
      _messenger.setMockMethodCallHandler(channel, handler);
}

List<ISpectLogData> ends(ISpectLogger logger) => logger.history
    .where((log) => log.key == ISpectLogType.launchEnd.key)
    .toList();

List<ISpectLogData> errors(ISpectLogger logger) => logger.history
    .where((log) => log.key != ISpectLogType.launchEnd.key)
    .toList();
