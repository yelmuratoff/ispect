import 'dart:convert';

import 'package:ispectify/ispectify.dart';
import 'package:ispectify/src/service_extensions/service_extension_handler.dart';
import 'package:test/test.dart';

import '../../ispect/skills/ispect-read-logs/scripts/ispect_session.dart'
    as ispect_script;
import '../skills/ispectify-read-logs/scripts/ispect_session.dart';

void main() {
  late ISpectLogger logger;
  late List<Json> session;

  setUp(() {
    final options = ISpectLoggerOptions(useConsoleLogs: false);
    logger = ISpectLogger(
      options: options,
      history: DefaultISpectLoggerHistory(
        options,
        history: [
          ISpectLogData(
            'started',
            key: ISpectLogType.info.key,
            logLevel: LogLevel.info,
          ),
          ISpectLogData(
            'GET /orders',
            key: ISpectLogType.httpRequest.key,
            logLevel: LogLevel.info,
            additionalData: const {
              TraceKeys.category: TraceCategoryIds.network,
              TraceKeys.correlationId: 'req-1',
            },
          ),
          ISpectLogData(
            'GET /orders failed',
            key: ISpectLogType.httpError.key,
            exception: Exception('timeout'),
            additionalData: const {
              TraceKeys.category: TraceCategoryIds.network,
              TraceKeys.correlationId: 'req-1',
              TraceKeys.durationMs: 5000,
              TraceKeys.success: false,
            },
          ),
          ISpectLogData(
            'retry later',
            key: ISpectLogType.warning.key,
            logLevel: LogLevel.warning,
          ),
        ],
      ),
    );
    session = readSession(LogExporter.toJsonLines(logger.history));
  });

  Json live(String method, [Map<String, String> parameters = const {}]) =>
      jsonDecode(
        ServiceExtensionHandler.handle(
          'ext.ispect.$method',
          parameters,
          logger: logger,
        ).result!,
      ) as Json;

  String idAt(int index) => session[index]['id']! as String;

  group('answers a saved session like the running app', () {
    test('for getLogs', () {
      final calls = <Map<String, String>>[
        {},
        {'limit': '2'},
        {'minLevel': 'warning'},
        {'keys': 'http-error, info'},
        {'query': 'ORDERS'},
        {'beforeId': idAt(2), 'limit': '1'},
        {'afterId': idAt(0), 'limit': '1'},
        {'detail': 'full', 'limit': '1'},
      ];
      for (final parameters in calls) {
        expect(
          answerSession(session, 'getLogs', parameters),
          live('getLogs', parameters),
          reason: '$parameters',
        );
      }
    });

    test('for getLog and getTrace', () {
      final id = {'id': idAt(2)};
      expect(answerSession(session, 'getLog', id), live('getLog', id));
      const trace = {'id': 'req-1'};
      expect(
        answerSession(session, 'getTrace', trace),
        live('getTrace', trace),
      );
    });

    test('for getSummary', () {
      final expected = live('getSummary')
        ..remove('protocolVersion')
        ..remove('capacity');
      expect(answerSession(session, 'getSummary', const {}), expected);
    });
  });

  group('derives the same steps as the running app', () {
    late ISpectLogger recorded;
    late List<Json> saved;

    ISpectLogData network(
      String key, {
      required Map<String, Object?> meta,
      String? target,
      bool success = false,
    }) =>
        ISpectLogData(
          'network',
          key: key,
          additionalData: <String, dynamic>{
            TraceKeys.category: TraceCategoryIds.network,
            TraceKeys.operation: 'POST',
            if (target != null) TraceKeys.target: target,
            TraceKeys.success: success,
            TraceKeys.meta: meta,
          },
        );

    setUp(() {
      recorded = ISpectLogger(
        options: ISpectLoggerOptions(useConsoleLogs: false),
      )
        ..route('Push | /home → /cart (Page)')
        ..route('Pop | /cart → /home (Modal)')
        ..route('Push | /home → Unknown (Page)')
        ..userAction(widget: 'FilledButton', elementId: 'pay')
        ..appLifecycle(AppLifecycleChange.memoryPressure)
        ..appChange('Text size set to 2.0', source: AppChangeSource.display)
        ..launchEnd(
          LaunchEnd(kind: LaunchEndKind.crash, endedAt: DateTime(2026)),
        )
        ..logData(
          network(
            'http-error',
            target: 'https://api.example.com/orders?user=7#top',
            meta: <String, dynamic>{
              NetworkJsonKeys.statusCode: 500,
              NetworkJsonKeys.networkRule: <String, dynamic>{
                'id': 'rule-1',
                'name': 'Offline',
              },
            },
          ),
        )
        ..logData(
          network(
            'http-response',
            meta: <String, dynamic>{
              NetworkJsonKeys.statusCode: 404,
              NetworkJsonKeys.requestData: <String, dynamic>{
                NetworkJsonKeys.url: 'https://api.example.com/carts',
              },
            },
          ),
        )
        ..logData(
          network(
            'http-response',
            target: 'https://api.example.com/ok',
            success: true,
            meta: <String, dynamic>{NetworkJsonKeys.statusCode: 200},
          ),
        )
        ..blocError(source: 'bloc', target: 'CartBloc', error: 'out of stock')
        ..handle(exception: const FormatException('bad'))
        ..nativeLog('native failure', source: 'tag', level: LogLevel.error)
        ..logData(
          ISpectLogData(
            'sign in failed with password=hunter2\nsecond line',
            logLevel: LogLevel.error,
          ),
        )
        ..logData(
          ISpectLogData(
            'Tapped InkWell',
            key: ISpectLogType.userAction.key,
            time: DateTime(2000),
          ),
        );
      saved = readSession(LogExporter.toJsonLines(recorded.history));
    });

    tearDown(() => recorded.dispose());

    Json liveSteps(Map<String, String> parameters) => jsonDecode(
          ServiceExtensionHandler.handle(
            ISpectServiceExtensions.getSteps,
            parameters,
            logger: recorded,
          ).result!,
        ) as Json;

    test('for every kind of step', () {
      final reply = answerSession(saved, 'steps', const {});
      final texts = [
        for (final step in reply['steps']! as List<Object?>)
          (step! as Json)['text']! as String,
      ];

      expect(reply, liveSteps(const {}));
      expect(
        ispect_script.answerSession(saved, 'steps', const {}),
        liveSteps(const {}),
      );
      expect(texts, hasLength(12));
      expect(
        texts,
        containsAll([
          'Last launch crashed',
          'Text size set to 2.0',
          'Tapped InkWell',
          'Opened /cart',
          'Returned to /home',
          'Tapped FilledButton [pay]',
          'Memory pressure',
          'POST /orders failed (500) (caused by ISpect rule "Offline")',
          'POST /carts failed (404)',
          'error CartBloc failed',
          'FormatException',
        ]),
      );
      expect(texts.first, 'Tapped InkWell');
      expect(texts.join(), isNot(contains('hunter2')));
    });

    test('within a limit', () {
      const parameters = {'limit': '3'};

      expect(
        answerSession(saved, 'getSteps', parameters),
        liveSteps(parameters),
      );
      expect(
        () => answerSession(saved, 'steps', const {'limit': '0'}),
        throwsFormatException,
      );
    });
  });

  test('keeps the ISpect rule marker in saved and text exports', () {
    const rule = {'id': 'rule-1', 'name': 'Offline', 'action': 'fail'};
    final logs = [
      ISpectLogData(
        'GET /orders failed',
        key: ISpectLogType.httpError.key,
        additionalData: const {
          TraceKeys.meta: {NetworkJsonKeys.networkRule: rule},
        },
      ),
    ];
    final saved = readSession(LogExporter.toJsonLines(logs));
    final record = jsonEncode(
      answerSession(saved, 'getLog', {'id': saved.single['id']! as String}),
    );

    expect(record, contains(jsonEncode(rule)));
    for (final document in [
      LogExporter.toText(logs),
      LogExporter.toMarkdown(logs),
    ]) {
      expect(document, contains(NetworkJsonKeys.networkRule));
      expect(document, contains('Offline'));
    }
  });

  test('counts every built-in error key as an error', () {
    final logs = [
      for (final type in ISpectLogType.builtIn)
        ISpectLogData('entry', key: type.key),
    ];
    final summary = answerSession(
      readSession(LogExporter.toJsonLines(logs)),
      'getSummary',
      const {},
    );

    expect(summary['errorCount'], logs.where((log) => log.isError).length);
  });

  test('reads the viewer export with metadata', () {
    final document = jsonEncode({
      'metadata': {'totalLogs': session.length},
      'logs': session,
    });

    expect(readSession(document), session);
  });

  test('skips broken lines and rejects a file without logs', () {
    final line = jsonEncode(session.first);
    expect(readSession('$line\n{"time":\n'), [session.first]);
    expect(() => readSession('{"a":1}'), throwsFormatException);
  });

  test('explains invalid calls', () {
    for (final (method, parameters) in [
      ('getLogs', {'limit': '0'}),
      ('getLogs', {'minLevel': 'loud'}),
      ('getLogs', {'afterId': idAt(0), 'beforeId': idAt(1)}),
      ('getLog', {'id': 'missing'}),
      ('getLog', <String, String>{}),
      ('clear', <String, String>{}),
    ]) {
      expect(
        () => answerSession(session, method, parameters),
        throwsFormatException,
        reason: '$method $parameters',
      );
    }
  });
}
