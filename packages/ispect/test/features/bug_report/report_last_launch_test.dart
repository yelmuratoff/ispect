import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/bug_report/controllers/bug_report_controller.dart';
import 'package:ispect/src/features/bug_report/presentation/screens/bug_report_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_launch_end_source.dart';
import '../../helpers/memory_report_store.dart';

void main() {
  final l10n = ISpectGeneratedLocalizationEn();
  final now = DateTime(2026, 3, 4, 12);
  final crashedAt = DateTime(2026, 3, 3, 18);

  LaunchEnd end(LaunchEndKind kind, {String? detail}) =>
      LaunchEnd(kind: kind, endedAt: crashedAt, detail: detail);

  ISpectLogData log(String text, DateTime time) =>
      ISpectLogData(text, time: time, key: ISpectLogType.info.key);

  late ISpectLogger logger;
  late List<ISpectReportRequest> sent;

  Future<String?> onSendReport(ISpectReportRequest request) async {
    sent.add(request);
    return null;
  }

  setUp(() {
    logger = ISpectFlutter.init(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
    ISpect.initialize(logger, force: true);
    logger.clearHistory();
    sent = [];
  });

  tearDown(ISpect.dispose);

  group('BugReportController', skip: !kISpectEnabled, () {
    late List<ISpectLogData> stored;
    late bool failsToLoad;
    late Completer<void>? gate;
    late BugReportController controller;

    setUp(() {
      stored = [
        log('long ago', crashedAt.subtract(const Duration(minutes: 30))),
        log('last words', crashedAt.subtract(const Duration(minutes: 2))),
      ];
      failsToLoad = false;
      gate = null;
      controller = BugReportController(
        clock: () => now,
        launchLogs: (_) async {
          await gate?.future;
          if (failsToLoad) throw StateError('unreadable');
          return stored;
        },
      );
      logger.logData(log('this launch', now));
    });

    tearDown(() => controller.dispose());

    Future<void> crash({String? detail}) => controller.checkLastLaunch(
      FakeLaunchEndSource(last: end(LaunchEndKind.crash, detail: detail)),
    );

    List<String?> messages() => [
      for (final entry in controller.contents.logs) entry.message,
    ];

    test('offers only launches that crashed or hung', () async {
      for (final kind in LaunchEndKind.values) {
        await controller.checkLastLaunch(FakeLaunchEndSource(last: end(kind)));

        expect(
          controller.crashedLaunch != null,
          kind != LaunchEndKind.lowMemory && kind != LaunchEndKind.killed,
          reason: kind.id,
        );
      }
    });

    test('asks the same source once', () async {
      final source = FakeLaunchEndSource(last: end(LaunchEndKind.crash));

      await controller.checkLastLaunch(source);
      await controller.checkLastLaunch(source);

      expect(source.lastLaunchCalls, 1);
    });

    test('marks the crash as new until the form opens', () async {
      await crash();
      expect(controller.hasNewCrash, isTrue);

      controller.open();

      expect(controller.hasNewCrash, isFalse);
      expect(controller.crashedLaunch, isNotNull);
    });

    test('reports the logs, the time and the reason of that launch', () async {
      await crash(detail: 'SIGSEGV');
      controller.open(activeChanges: ['Theme: dark']);

      await controller.reportLastLaunch();
      expect(messages(), ['last words', 'Last launch crashed: SIGSEGV']);
      controller.whatHappened = 'It closed by itself';
      await controller.send(onSendReport: onSendReport);

      final report = sent.single.report;
      expect(report.about!.text, 'Last launch crashed: SIGSEGV');
      expect(report.errorCode, isNotNull);
      expect(report.activeChanges, isEmpty);
      expect(report.until, crashedAt);
      expect(
        sent.single.markdown,
        contains('2026-03-03 17:55:00 – 2026-03-03 18:00:00'),
      );
      expect(sent.single.sessionJson, isNot(contains('this launch')));
      expect(controller.crashedLaunch, isNull);
      expect(controller.isAboutLastLaunch, isFalse);
    });

    test('widens the window to the last log before the crash', () async {
      stored = [log('quiet', crashedAt.subtract(const Duration(minutes: 10)))];
      await crash();
      controller.open();

      await controller.reportLastLaunch();

      expect(controller.window, BugReportWindow.fifteenMinutes);
      expect(messages(), hasLength(2));
    });

    test('goes back to this launch', () async {
      await crash();
      controller.open(activeChanges: ['Theme: dark']);
      await controller.reportLastLaunch();

      controller.reportThisLaunch();

      expect(controller.isAboutLastLaunch, isFalse);
      expect(controller.activeChanges, ['Theme: dark']);
      expect(messages(), ['this launch']);
    });

    test('still reports the reason without stored logs', () async {
      failsToLoad = true;
      await crash();
      controller.open();

      await controller.reportLastLaunch();

      expect(controller.isAboutLastLaunch, isTrue);
      expect(controller.hasLaunchLogs, isFalse);
      expect(messages(), ['Last launch crashed']);
    });

    test('ignores logs that arrive after the form was closed', () async {
      gate = Completer<void>();
      await crash();
      controller.open();
      final loading = controller.reportLastLaunch();

      controller.close(controller.opening);
      gate!.complete();
      await loading;

      expect(controller.isAboutLastLaunch, isFalse);
      expect(controller.isLoadingLaunch, isFalse);
    });

    test('is not sent before the logs are loaded', () async {
      gate = Completer<void>();
      await crash();
      controller
        ..open()
        ..whatHappened = 'It crashed';
      final loading = controller.reportLastLaunch();

      expect(
        await controller.send(onSendReport: onSendReport),
        BugReportOutcome.busy,
      );
      expect((await controller.copyText()).outcome, BugReportOutcome.busy);
      expect(sent, isEmpty);

      gate!.complete();
      await loading;
      await controller.send(onSendReport: onSendReport);

      expect(sent.single.sessionJson, contains('last words'));
    });

    test('is not kept before the logs are loaded', () async {
      await controller.useStore(MemoryReportStore());
      gate = Completer<void>();
      await crash();
      controller
        ..open()
        ..whatHappened = 'It crashed';
      await controller.send(onSendReport: (_) => throw StateError('offline'));
      expect(controller.canKeep, isTrue);
      final loading = controller.reportLastLaunch();

      expect(await controller.keepForLater(), BugReportOutcome.busy);

      gate!.complete();
      await loading;
      expect(await controller.keepForLater(), BugReportOutcome.kept);
    });

    test('gives way to an error attached while the logs load', () async {
      gate = Completer<void>();
      await crash();
      controller.open();
      final loading = controller.reportLastLaunch();

      controller.attachAbout(
        ISpectLogData(
          'failure',
          time: now,
          key: ISpectLogType.error.key,
          logLevel: LogLevel.error,
        ),
      );
      expect(controller.isLoadingLaunch, isFalse);
      gate!.complete();
      await loading;

      expect(controller.isAboutLastLaunch, isFalse);
      expect(controller.about!.text, 'failure');
    });

    test('leaves the last launch for an error of this one', () async {
      await crash();
      controller.open();
      await controller.reportLastLaunch();

      controller.attachAbout(
        ISpectLogData(
          'failure',
          time: now,
          key: ISpectLogType.error.key,
          logLevel: LogLevel.error,
        ),
      );

      expect(controller.isAboutLastLaunch, isFalse);
      expect(controller.about!.text, 'failure');
    });

    test('keeps the offer when a report about this launch is sent', () async {
      await crash();
      controller
        ..open()
        ..whatHappened = 'Broken';

      await controller.send(onSendReport: onSendReport);

      expect(controller.crashedLaunch, isNotNull);
    });
  });

  group('the form', skip: !kISpectEnabled, () {
    for (final (name, size, scale) in [
      ('a phone', const Size(400, 1600), 1.0),
      ('320 px with large text', const Size(320, 3200), 2.0),
    ]) {
      testWidgets('switches to the last launch and back on $name', (
        tester,
      ) async {
        tester.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: ISpectLocalization.localizationDelegates,
            supportedLocales: ISpectLocalization.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: ISpectBuilder.wrap(
                options: ISpectOptions(
                  launchEnds: FakeLaunchEndSource(
                    last: end(LaunchEndKind.nativeCrash),
                  ),
                ),
                child: child!,
              ),
            ),
            home: const Scaffold(body: Text('host')),
          ),
        );
        await tester.pumpAndSettle();
        ISpect.openBugReport();
        await tester.pumpAndSettle();
        final action = find.bySemanticsIdentifier(
          'ispect-bug-report-switch-launch',
        );

        expect(find.byType(BugReportScreen), findsOneWidget);
        expect(find.text(l10n.launchEndNativeCrash), findsOneWidget);
        await tester.tap(action);
        await tester.pumpAndSettle();

        expect(find.text(l10n.bugReportAboutLastLaunch), findsOneWidget);
        expect(find.text(l10n.launchLogsMissing), findsOneWidget);
        expect(find.text(l10n.bugReportScreenshotUnavailable), findsNothing);
        await tester.tap(action);
        await tester.pumpAndSettle();

        expect(find.text(l10n.bugReportAboutLastLaunch), findsNothing);
        expect(find.text(l10n.bugReportLastLaunch), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
