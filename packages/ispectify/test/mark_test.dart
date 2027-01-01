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

  tearDown(() => logger.dispose());

  test('the log type is a built-in user type', () {
    expect(ISpectLogType.mark.key, 'mark');
    expect(ISpectLogType.mark.category, TraceCategoryIds.user);
    expect(ISpectLogType.builtIn, contains(ISpectLogType.mark));
  });

  test('an entry names the note and the screen, and is returned', () {
    final entry = logger.mark(note: ' Wrong total ', screen: '/cart');

    final log = logger.history.single;
    expect(log.id, entry?.id);
    expect(log.key, 'mark');
    expect(log.message, 'Wrong total (/cart)');
  });

  test('a moment without a note has a text of its own', () {
    logger.mark(note: '  ');

    expect(logger.history.single.message, 'Marked moment');
  });

  test('the note and the screen are redacted', () {
    const token = 'aaaabbbbccccddddeeeeffff00001111';

    logger.mark(note: 'Bearer $token', screen: '/open?token=$token');

    expect(logger.history.single.message, isNot(contains(token)));
  });

  test('nothing is logged while the logger is off', () {
    logger.disable();

    expect(logger.mark(), isNull);
    expect(logger.history, isEmpty);
  });

  test('a moment becomes a step that is not a failure', () {
    logger.mark(screen: '/cart');

    final step = SessionSteps.of(logger.history).single;

    expect(step.kind, SessionStepKind.mark);
    expect(step.text, 'Marked moment (/cart)');
    expect(step.isFailure, isFalse);
    expect(SessionStep.tryParse(step.toJson())?.kind, SessionStepKind.mark);
  });
}
