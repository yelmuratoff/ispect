import 'package:flutter_test/flutter_test.dart';
import 'package:integrations_example/crashlytics.dart';
import 'package:ispect/ispect.dart';

const _secret = 'raw-secret-value';

class _Crashlytics implements ISpectCrashlytics {
  final lines = <String>[];
  final errors = <Object>[];

  @override
  Future<void> log(String message) async => lines.add(message);

  @override
  Future<void> recordError(Object error, StackTrace? stackTrace) async =>
      errors.add(error);
}

class _FailingCrashlytics implements ISpectCrashlytics {
  _FailingCrashlytics(this.logger);

  final ISpectLogger logger;
  int calls = 0;

  @override
  Future<void> log(String message) async {
    calls++;
    await null;
    logger.warning('Crashlytics is down');
    throw StateError('Crashlytics is down');
  }

  @override
  Future<void> recordError(Object error, StackTrace? stackTrace) async {
    calls++;
  }
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  late ISpectLogger logger;
  late _Crashlytics crashlytics;

  setUp(() {
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    crashlytics = _Crashlytics();
  });

  tearDown(() => logger.dispose());

  test('writes the level and key of logs at or above info', () async {
    logger.addObserver(ISpectCrashlyticsObserver(crashlytics: crashlytics));

    logger.critical('critical entry');
    logger.info('info entry');
    logger.debug('debug entry');
    await _settle();

    expect(crashlytics.lines, [
      '[critical] ${ISpectLogType.critical.key}: critical entry',
      '[info] ${ISpectLogType.info.key}: info entry',
    ]);
  });

  test('follows minLevel', () async {
    logger.addObserver(
      ISpectCrashlyticsObserver(
        crashlytics: crashlytics,
        minLevel: LogLevel.error,
      ),
    );

    logger.warning('warning entry');
    logger.error('error entry');
    await _settle();

    expect(crashlytics.lines, [
      '[error] ${ISpectLogType.error.key}: error entry',
    ]);
  });

  test('writes no payload and no secret', () async {
    logger.addObserver(ISpectCrashlyticsObserver(crashlytics: crashlytics));

    logger.info(
      'login password=$_secret',
      additionalData: {'body': 'payload-value', 'token': _secret},
    );
    await _settle();

    expect(crashlytics.lines.single, isNot(contains(_secret)));
    expect(crashlytics.lines.single, isNot(contains('payload-value')));
  });

  test('records no error by default', () async {
    logger.addObserver(ISpectCrashlyticsObserver(crashlytics: crashlytics));

    logger.handle(exception: StateError('broken'));
    await _settle();

    expect(crashlytics.errors, isEmpty);
  });

  test('records a redacted error with reportErrors', () async {
    logger.addObserver(
      ISpectCrashlyticsObserver(crashlytics: crashlytics, reportErrors: true),
    );

    logger.handle(exception: StateError('password=$_secret'));
    await _settle();

    expect(crashlytics.errors, hasLength(1));
    expect('${crashlytics.errors.single}', isNot(contains(_secret)));
    expect(crashlytics.lines.join(), isNot(contains(_secret)));
  });

  test('does not call a failing Crashlytics again for its failure', () async {
    final failing = _FailingCrashlytics(logger);
    var failures = 0;
    logger.addObserver(
      ISpectCrashlyticsObserver(
        crashlytics: failing,
        reportErrors: true,
        onFailure: (error, stackTrace) {
          failures++;
          logger.handle(exception: error, stackTrace: stackTrace);
        },
      ),
    );

    logger.info('info entry');
    await _settle();

    expect(failing.calls, 1);
    expect(failures, 1);
    expect(logger.history, hasLength(3));
  });
}
