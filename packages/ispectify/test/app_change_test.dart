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
    expect(ISpectLogType.appChange.key, 'app-change');
    expect(ISpectLogType.appChange.category, TraceCategoryIds.user);
    expect(ISpectLogType.builtIn, contains(ISpectLogType.appChange));
  });

  test('sources have stable ids', () {
    expect(AppChangeSource.values.map((source) => source.id), [
      'network-rule',
      'control',
      'display',
      'storage',
      'link',
    ]);
  });

  test('an entry carries the key, category, level and source', () {
    logger.appChange('Flag beta set to on', source: AppChangeSource.control);

    final log = logger.history.single;
    expect(log.key, 'app-change');
    expect(log.logLevel, LogLevel.info);
    expect(log.message, 'Flag beta set to on');
    expect(log.additionalData?[TraceKeys.category], TraceCategoryIds.user);
    expect(log.additionalData?[TraceKeys.meta], {'source': 'control'});
  });

  test('the message is redacted', () {
    const token = 'aaaabbbbccccddddeeeeffff00001111';

    logger.appChange('Opened Bearer $token', source: AppChangeSource.link);

    expect(logger.history.single.message, isNot(contains(token)));
  });
}
