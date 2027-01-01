import 'dart:developer' show ServiceExtensionResponse, registerExtension;
import 'dart:io';
import 'dart:isolate';

import 'package:ispectify/ispectify.dart';
import 'package:ispectify/ispectify_isolate.dart';
import 'package:ispectify/src/service_extensions/service_extension_handler.dart';
import 'package:test/test.dart';

final class _ProductionObserver extends ISpectObserver {
  int calls = 0;

  @override
  void onLog(ISpectLogData data) {
    calls++;
  }
}

final class _CountingStorage extends ISpectStorage {
  _CountingStorage() : super(id: 'pins', name: 'Pins', allowsChanges: true);

  int calls = 0;

  @override
  Future<List<String>> keys() async {
    calls++;
    return const [];
  }

  @override
  Future<Object?> read(String key) async {
    calls++;
    return null;
  }

  @override
  Future<void> write(String key, Object value) async {
    calls++;
  }

  @override
  Future<void> delete(String key) async {
    calls++;
  }
}

final class _ExchangeSettings extends BaseNetworkInterceptorSettings {
  const _ExchangeSettings();

  @override
  BaseNetworkInterceptorSettings copyWith({
    bool? enabled,
    bool? enableRedaction,
    DiagnosticCaptureMode? captureMode,
    DiagnosticResourceLimits? resourceLimits,
    bool inheritResourceLimits = false,
    bool? logRequests,
    bool? logResponses,
    bool? printResponseData,
    bool? printResponseHeaders,
    bool? printResponseMessage,
    bool? printErrorData,
    bool? printErrorHeaders,
    bool? printErrorMessage,
    bool? printRequestData,
    bool? printRequestHeaders,
    AnsiPen? requestPen,
    AnsiPen? responsePen,
    AnsiPen? errorPen,
  }) =>
      this;
}

void main() {
  test(
    'omitted flag keeps trace context off for every host',
    () {
      const policy = TraceContextPolicy(hosts: ['api.example.com']);

      expect(policy.allows(Uri.parse('https://api.example.com')), isFalse);
    },
    skip: kISpectEnabled
        ? 'This regression exercises a build without ISPECT_ENABLED.'
        : false,
  );

  test(
    'direct logger remains disabled when ISPECT_ENABLED is omitted',
    () {
      expect(kISpectEnabled, isFalse);

      final logger = ISpectLogger(
        options: ISpectLoggerOptions(
          useConsoleLogs: false,
        ),
      );
      addTearDown(logger.dispose);

      final observer = _ProductionObserver();
      logger
        ..addObserver(observer)
        ..configure(options: ISpectLoggerOptions())
        ..enable()
        ..info(
          'synthetic production diagnostic',
          additionalData: const {'token': 'synthetic-secret'},
        )
        ..good('synthetic good diagnostic')
        ..track('synthetic analytics diagnostic')
        ..print('synthetic print diagnostic')
        ..route('synthetic route diagnostic')
        ..provider('synthetic provider diagnostic')
        ..handle(exception: Exception('synthetic exception'));

      expect(logger.options.enabled, isFalse);
      expect(logger.history, isEmpty);
      expect(logger.hasObservers, isFalse);
      expect(observer.calls, 0);
    },
    skip: kISpectEnabled
        ? 'This regression exercises a build without ISPECT_ENABLED.'
        : false,
  );

  test(
    'testing and fake loggers cannot bypass the compile-time gate',
    () {
      expect(kISpectEnabled, isFalse);

      final testing = ISpectLogger.testing();
      final fake = FakeISpectLogger();
      addTearDown(testing.dispose);
      addTearDown(fake.dispose);

      testing.info('testing-secret');
      fake.info('fake-secret');

      expect(testing.options.enabled, isFalse);
      expect(testing.history, isEmpty);
      expect(fake.options.enabled, isFalse);
      expect(fake.traces, isEmpty);
    },
    skip: kISpectEnabled
        ? 'This regression exercises a build without ISPECT_ENABLED.'
        : false,
  );

  test(
    'direct history APIs cannot bypass the compile-time gate',
    () async {
      expect(kISpectEnabled, isFalse);

      final memoryHistory = DefaultISpectLoggerHistory(
        ISpectLoggerOptions(),
        history: [ISpectLogData('seeded-secret')],
      )
        ..add(ISpectLogData('direct-secret'))
        ..addForTesting(ISpectLogData('testing-secret'));

      expect(memoryHistory.history, isEmpty);

      final root = await Directory.systemTemp.createTemp(
        'ispect-disabled-history-',
      );
      addTearDown(() => root.delete(recursive: true));
      var providerCalls = 0;
      final fileHistory = RollingFileLogHistory.testing(
        ISpectLoggerOptions(),
        directoryProvider: () async {
          providerCalls++;
          return root.path;
        },
        options: const FileLogHistoryOptions(enableAutoSave: false),
      );
      addTearDown(fileHistory.dispose);

      fileHistory.add(ISpectLogData('persistence-secret'));
      await fileHistory.saveToDailyFile();
      await fileHistory.importFromJson('{malformed-production-secret');

      expect(fileHistory.history, isEmpty);
      expect(await fileHistory.exportToJson(), '[]');
      expect(providerCalls, 0);
      expect(await root.list().toList(), isEmpty);
    },
    skip: kISpectEnabled
        ? 'This regression exercises a build without ISPECT_ENABLED.'
        : false,
  );

  test(
    'VM service extensions register and answer nothing when compiled out',
    () {
      expect(kISpectEnabled, isFalse);

      final logger = ISpectLogger();
      addTearDown(logger.dispose);
      ISpectServiceExtensions.register(() => logger);

      expect(
        () => registerExtension(
          ISpectServiceExtensions.getSummary,
          (_, __) async => ServiceExtensionResponse.result('{}'),
        ),
        returnsNormally,
      );
      final response = ServiceExtensionHandler.handle(
        ISpectServiceExtensions.getSummary,
        const {},
        logger: logger,
      );

      expect(response.result, isNull);
      expect(response.errorDetail, contains('ISPECT_ENABLED'));

      expect(
        () => registerExtension(
          ISpectServiceExtensions.getSteps,
          (_, __) async => ServiceExtensionResponse.result('{}'),
        ),
        returnsNormally,
      );
      final steps = ServiceExtensionHandler.handle(
        ISpectServiceExtensions.getSteps,
        const {},
        logger: logger,
      );
      expect(steps.result, isNull);
      expect(steps.errorDetail, contains('ISPECT_ENABLED'));
    },
    skip: kISpectEnabled
        ? 'This regression exercises a build without ISPECT_ENABLED.'
        : false,
  );

  test(
    'server-sent events are not recorded when compiled out',
    () {
      final logger = ISpectLogger();
      addTearDown(logger.dispose);
      const source = Stream<List<int>>.empty();

      expect(
        identical(
          recordSseStream(source, logger: logger, logSource: 'test'),
          source,
        ),
        isTrue,
      );
    },
    skip: kISpectEnabled
        ? 'This regression exercises a build without ISPECT_ENABLED.'
        : false,
  );

  test(
    'no request is registered as in flight when compiled out',
    () {
      final uri = Uri.parse('https://example.com');
      InFlightRequests.begin('id', 'GET', uri);

      expect(InFlightRequests.contains('GET', uri), isFalse);
      expect(InFlightRequests.claim('GET', uri), isNull);
    },
    skip: kISpectEnabled
        ? 'This regression exercises a build without ISPECT_ENABLED.'
        : false,
  );

  test(
    'no action is recorded and no step is derived when compiled out',
    () {
      final logger = ISpectLogger();
      addTearDown(logger.dispose);
      logger
        ..userAction(widget: 'FilledButton')
        ..appLifecycle(AppLifecycleChange.background)
        ..appChange('Flag set', source: AppChangeSource.control)
        ..launchEnd(
          LaunchEnd(kind: LaunchEndKind.crash, endedAt: DateTime(2026)),
        )
        ..nativeLog('synthetic native', source: 'tag', level: LogLevel.info)
        ..mark(note: 'synthetic mark');

      expect(logger.history, isEmpty);
      expect(
        SessionSteps.of([
          ISpectLogData('Tapped FilledButton', key: 'user-action'),
          ISpectLogData('Flag set', key: 'app-change'),
          ISpectLogData('Marked moment', key: 'mark'),
          ISpectLogData('Last launch crashed', key: 'launch-end'),
        ]),
        isEmpty,
      );
    },
    skip: kISpectEnabled
        ? 'This regression exercises a build without ISPECT_ENABLED.'
        : false,
  );

  test(
    'no mock rule is drafted when compiled out',
    () {
      final log = ISpectLogData(
        'synthetic response',
        additionalData: const {
          TraceKeys.operation: 'GET',
          TraceKeys.target: 'https://example.com',
          TraceKeys.meta: {NetworkJsonKeys.statusCode: 200},
        },
      );

      expect(
        NetworkRuleDraft.fromTransaction(
          NetworkTransaction(requestId: 'id', request: log, response: log),
        ),
        isNull,
      );
    },
    skip: kISpectEnabled
        ? 'This regression exercises a build without ISPECT_ENABLED.'
        : false,
  );

  test(
    'network rules keep and change nothing when compiled out',
    () async {
      expect(kISpectEnabled, isFalse);

      final rules = ISpectNetworkRules()
        ..put(const NetworkRule.offline())
        ..attach('synthetic-client');

      expect(rules.rules, isEmpty);
      expect(rules.clients, isEmpty);
      expect(rules.isActive, isFalse);
      expect(
        rules.take(
          NetworkRuleRequest(
            method: 'GET',
            uri: Uri.parse('https://example.com'),
          ),
        ),
        isNull,
      );
      expect(await rules.changes.isEmpty, isTrue);
      expect(
        await rules.pause(
          const NetworkRuleHit(
            NetworkRule(
              id: 'pause',
              name: 'Pause',
              match: NetworkRuleMatch(),
              action: NetworkPauseAction(),
            ),
          ),
          NetworkReplayRequest(
            method: 'GET',
            uri: Uri.parse('https://example.com'),
          ),
        ),
        isA<ContinuePausedRequest>(),
      );
      expect(rules.paused, isEmpty);
    },
    skip: kISpectEnabled
        ? 'This regression exercises a build without ISPECT_ENABLED.'
        : false,
  );

  test(
    'pinned rules never touch the storage when compiled out',
    () async {
      expect(kISpectEnabled, isFalse);

      final storage = _CountingStorage();
      final rules = ISpectNetworkRules();
      await rules.restorePinned(storage);
      rules.put(const NetworkRule.offline());

      expect(await rules.setPinned('offline', pinned: true), isFalse);
      rules
        ..remove('offline')
        ..reset()
        ..unload();
      await pumpEventQueue();

      expect(rules.canPin, isFalse);
      expect(rules.isPinned('offline'), isFalse);
      expect(storage.calls, 0);
    },
    skip: kISpectEnabled
        ? 'This regression exercises a build without ISPECT_ENABLED.'
        : false,
  );

  test(
    'launch log lookup reads no history when compiled out',
    () async {
      expect(kISpectEnabled, isFalse);

      var directoryRequests = 0;
      final history = RollingFileLogHistory(
        ISpectLoggerOptions(useConsoleLogs: false),
        directoryProvider: () async {
          directoryRequests++;
          return 'unused';
        },
      );
      addTearDown(history.dispose);

      expect(
        await history.logsOfLaunch(
          LaunchEnd(
            kind: LaunchEndKind.crash,
            endedAt: DateTime(2026, 3, 2),
            startedAt: DateTime(2026, 3, 2),
            launchId: history.launchId,
          ),
        ),
        isEmpty,
      );
      expect(directoryRequests, 0);
    },
    skip: kISpectEnabled
        ? 'This regression exercises a build without ISPECT_ENABLED.'
        : false,
  );

  test(
    'an HTTP exchange writes nothing when compiled out',
    () {
      expect(kISpectEnabled, isFalse);

      final logger = ISpectLogger();
      addTearDown(logger.dispose);
      NetworkExchangeLog(
        logger: logger,
        settings: const _ExchangeSettings(),
        source: 'test-client',
        method: 'GET',
        uri: Uri.parse('https://api.example.com'),
      )
        ..request()
        ..response(statusCode: 200, duration: Duration.zero)
        ..failure('synthetic failure', duration: Duration.zero);

      expect(logger.history, isEmpty);
    },
    skip: kISpectEnabled
        ? 'This regression exercises a build without ISPECT_ENABLED.'
        : false,
  );

  test(
    'isolate log bridge opens no port and forwards nothing when compiled out',
    () async {
      expect(kISpectEnabled, isFalse);

      final logger = ISpectLogger();
      addTearDown(logger.dispose);
      expect(ISpectIsolateLogReceiver.open(logger), isNull);

      final port = ReceivePort();
      addTearDown(port.close);
      ISpectIsolateLogForwarder(port.sendPort)
          .onLog(ISpectLogData('synthetic production diagnostic'));

      expect(
        await port.first.timeout(
          const Duration(milliseconds: 50),
          onTimeout: () => null,
        ),
        isNull,
      );
    },
    skip: kISpectEnabled
        ? 'This regression exercises a build without ISPECT_ENABLED.'
        : false,
  );
}
