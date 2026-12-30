import 'package:flutter_test/flutter_test.dart';
import 'package:integrations_example/sentry.dart';
import 'package:ispect/ispect.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

const _secret = 'raw-secret-value';

class _Transport implements Transport {
  int sent = 0;

  @override
  Future<SentryId?> send(SentryEnvelope envelope) async {
    sent++;
    return envelope.header.eventId;
  }
}

class _FailingHub implements Hub {
  int calls = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls++;
    return Future<void>.error(StateError('Sentry is down'));
  }
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  late ISpectLogger logger;
  late _Transport transport;
  late List<SentryEvent> events;
  late Hub hub;

  setUp(() {
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    transport = _Transport();
    events = [];
    final options = SentryOptions(dsn: 'https://public@example.com/1');
    options.transport = transport;
    options.beforeSend = (event, hint) {
      events.add(event);
      return event;
    };
    hub = Hub(options);
  });

  tearDown(() async {
    await hub.close();
    await logger.dispose();
  });

  Future<List<Breadcrumb>> breadcrumbs() async {
    await _settle();
    await hub.captureMessage('probe');
    return events.last.breadcrumbs ?? [];
  }

  test('maps the levels of logs at or above info', () async {
    logger.addObserver(ISpectSentryObserver(hub: hub));

    logger.critical('critical entry');
    logger.error('error entry');
    logger.warning('warning entry');
    logger.info('info entry');
    logger.debug('debug entry');
    logger.verbose('verbose entry');

    final crumbs = await breadcrumbs();
    expect(crumbs.map((crumb) => crumb.level), [
      SentryLevel.fatal,
      SentryLevel.error,
      SentryLevel.warning,
      SentryLevel.info,
    ]);
    expect(crumbs.last.category, ISpectLogType.info.key);
    expect(crumbs.last.message, 'info entry');
  });

  test('follows minLevel', () async {
    logger.addObserver(
      ISpectSentryObserver(hub: hub, minLevel: LogLevel.warning),
    );

    logger.info('info entry');
    logger.warning('warning entry');

    final crumbs = await breadcrumbs();
    expect(crumbs.map((crumb) => crumb.message), ['warning entry']);
  });

  test('a breadcrumb holds no payload and no secret', () async {
    logger.addObserver(ISpectSentryObserver(hub: hub));

    logger.info(
      'login password=$_secret',
      additionalData: {'body': 'payload-value', 'token': _secret},
    );

    final crumb = (await breadcrumbs()).single;
    expect(crumb.data, isNull);
    expect(crumb.message, isNot(contains(_secret)));
    expect(crumb.message, isNot(contains('payload-value')));
  });

  test('reports no error by default', () async {
    logger.addObserver(ISpectSentryObserver(hub: hub));

    logger.handle(exception: StateError('broken'));
    logger.error('error entry');
    await _settle();

    expect(transport.sent, 0);
  });

  test('reports a redacted error with reportErrors', () async {
    logger.addObserver(ISpectSentryObserver(hub: hub, reportErrors: true));

    logger.handle(exception: StateError('password=$_secret'));
    await _settle();

    expect(transport.sent, 1);
    final event = events.single;
    final report = [
      '${event.throwable}',
      for (final exception in event.exceptions ?? <SentryException>[])
        '${exception.value}',
      for (final crumb in event.breadcrumbs ?? <Breadcrumb>[])
        '${crumb.message}',
    ].join(' ');
    expect(report, isNot(contains(_secret)));
  });

  test('does not call a failing Sentry again for its failure', () async {
    final failing = _FailingHub();
    var failures = 0;
    logger.addObserver(
      ISpectSentryObserver(
        hub: failing,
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
    expect(logger.history, hasLength(2));
  });
}
