import 'package:ispectify/ispectify.dart';
import 'package:test/test.dart';

void main() {
  late ISpectLogger logger;

  setUp(() {
    ISpectRedaction.reset();
    logger = ISpectLogger(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
  });

  tearDown(() async {
    ISpectRedaction.reset();
    await logger.dispose();
  });

  test('is a built-in type of the user category with a console color', () {
    const type = ISpectLogType.nativeLog;

    expect(type.key, 'native-log');
    expect(type.category, TraceCategoryIds.user);
    expect(type.isError, isFalse);
    expect(ISpectLogType.builtIn, contains(type));
    expect(type.defaultPen, isNot(same(ConsoleUtils.fallbackPen)));
  });

  test('keeps the level, the time and the source', () {
    final time = DateTime.utc(2026, 3, 2, 9, 41, 7);

    logger.nativeLog(
      'first\nsecond',
      source: 'Activity:Main',
      level: LogLevel.warning,
      time: time,
    );
    final log = logger.history.single;

    expect(log.key, 'native-log');
    expect(log.message, 'first\nsecond');
    expect(log.logLevel, LogLevel.warning);
    expect(log.time, time);
    expect(log.additionalData?[TraceKeys.category], TraceCategoryIds.user);
    expect(log.additionalData?[TraceKeys.meta], {'source': 'Activity:Main'});
  });

  test('masks secrets while redaction is on', () {
    logger.nativeLog(
      'Authorization: Bearer abcdef1234567890abcdef password=hunter2secret',
      source: 'password=source-secret',
      level: LogLevel.info,
    );
    final log = logger.history.single;

    expect(log.message, isNot(contains('abcdef1234567890abcdef')));
    expect(log.message, isNot(contains('hunter2secret')));
    expect('${log.additionalData}', isNot(contains('source-secret')));
  });

  test('keeps the text while redaction is off', () {
    ISpectRedaction.configure(enabled: false);

    logger.nativeLog(
      'Authorization: Bearer abcdef1234567890abcdef password=hunter2secret',
      source: 'password=source-secret',
      level: LogLevel.info,
    );
    final log = logger.history.single;

    expect(log.message, contains('abcdef1234567890abcdef'));
    expect(log.message, contains('hunter2secret'));
    expect('${log.additionalData}', contains('source-secret'));
  });

  test('is never printed, but reaches history and stream', () async {
    final printed = <String>[];
    final console = ISpectLogger(
      logger: ISpectBaseLogger(
        output: (message, {logLevel, error, stackTrace, time}) =>
            printed.add(message),
      ),
      options: ISpectLoggerOptions(),
    );
    addTearDown(console.dispose);
    final streamed = <String?>[];
    final subscription = console.stream.listen((log) => streamed.add(log.key));
    addTearDown(subscription.cancel);

    console
      ..info('printed entry')
      ..nativeLog('native entry', source: 'tag', level: LogLevel.info);
    await pumpEventQueue();

    expect(printed.join('\n'), contains('printed entry'));
    expect(printed.join('\n'), isNot(contains('native entry')));
    expect(console.history.map((log) => log.key), ['info', 'native-log']);
    expect(streamed, ['info', 'native-log']);
  });

  test('prints nothing when an observer fails on it', () {
    final printed = <String>[];
    final console = ISpectLogger(
      logger: ISpectBaseLogger(
        output: (message, {logLevel, error, stackTrace, time}) =>
            printed.add(message),
      ),
      options: ISpectLoggerOptions(),
    )..addObserver(_ThrowingObserver());
    addTearDown(console.dispose);

    console
      ..nativeLog('plain', source: 'tag', level: LogLevel.info)
      ..nativeLog('failed', source: 'tag', level: LogLevel.error);

    expect(printed, isEmpty);
    expect(console.history.map((log) => log.message), ['plain', 'failed']);

    console.info('other entry');

    expect(printed.join('\n'), contains('Observer callback failed safely'));
  });

  test('is not a failed step of the session', () {
    logger.nativeLog('failed', source: 'tag', level: LogLevel.error);

    expect(SessionSteps.of(logger.history), isEmpty);
  });

  test('records nothing when the logger is disabled', () {
    logger
      ..disable()
      ..nativeLog('text', source: 'tag', level: LogLevel.info);

    expect(logger.history, isEmpty);
  });
}

final class _ThrowingObserver extends ISpectObserver {
  @override
  void onLog(ISpectLogData data) => throw StateError('synthetic failure');

  @override
  void onError(ISpectLogData data) => throw StateError('synthetic failure');
}
