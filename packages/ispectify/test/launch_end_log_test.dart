import 'package:ispectify/ispectify.dart';
import 'package:ispectify/src/models/log_id.dart';
import 'package:test/test.dart';

void main() {
  final endedAt = DateTime.utc(2026, 3, 2, 9, 41, 7);
  late ISpectLogger logger;

  setUp(() {
    ISpectRedaction.reset();
    logger = ISpectLogger(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
  });

  tearDown(() => logger.dispose());

  test('is a built-in warning of the user category', () {
    const type = ISpectLogType.launchEnd;

    expect(type.key, 'launch-end');
    expect(type.category, TraceCategoryIds.user);
    expect(type.level, LogLevel.warning);
    expect(type.isError, isFalse);
    expect(ISpectLogType.builtIn, contains(type));
  });

  test('says how the launch ended', () {
    const messages = {
      LaunchEndKind.notResponding: 'Last launch stopped responding (ANR)',
      LaunchEndKind.watchdog: 'Last launch was stopped by the system watchdog',
      LaunchEndKind.crash: 'Last launch crashed',
      LaunchEndKind.nativeCrash: 'Last launch crashed in native code',
      LaunchEndKind.lowMemory: 'Last launch was killed: low memory',
      LaunchEndKind.killed: 'Last launch was killed by the system',
    };
    final launchId = LogId.generate();

    for (final kind in LaunchEndKind.values) {
      logger.launchEnd(
        LaunchEnd(kind: kind, endedAt: endedAt, launchId: launchId),
      );
      final log = logger.history.last;

      expect(log.key, 'launch-end');
      expect(log.logLevel, LogLevel.warning);
      expect(log.isError, isFalse);
      expect(log.message, messages[kind]);
      expect(log.additionalData?[TraceKeys.meta], {
        'kind': kind.id,
        'endedAt': '2026-03-02T09:41:07.000Z',
        'launchId': launchId,
      });
    }
  });

  test('adds the detail after the message', () {
    logger
      ..launchEnd(
        LaunchEnd(
          kind: LaunchEndKind.nativeCrash,
          endedAt: endedAt,
          detail: 'signal 11 (SIGSEGV)',
        ),
      )
      ..launchEnd(
        LaunchEnd(
          kind: LaunchEndKind.lowMemory,
          endedAt: endedAt,
          detail: 'foreground',
        ),
      );

    expect(logger.history.map((log) => log.message), [
      'Last launch crashed in native code: signal 11 (SIGSEGV)',
      'Last launch was killed: low memory - foreground',
    ]);
    expect(logger.history.first.additionalData?[TraceKeys.meta], {
      'kind': 'native-crash',
      'endedAt': '2026-03-02T09:41:07.000Z',
    });
  });

  test('is a failed lifecycle step of the current session', () {
    logger.launchEnd(LaunchEnd(kind: LaunchEndKind.crash, endedAt: endedAt));

    final step = SessionSteps.of(logger.history).single;

    expect(step.kind, SessionStepKind.lifecycle);
    expect(step.text, 'Last launch crashed');
    expect(step.isFailure, isTrue);
  });

  test('records nothing when the logger is disabled', () {
    logger
      ..disable()
      ..launchEnd(LaunchEnd(kind: LaunchEndKind.crash, endedAt: endedAt));

    expect(logger.history, isEmpty);
  });
}
