import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_about.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/report_image_view.dart';
import 'package:ispect/src/features/bug_report/services/session_file_loader.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/logs_screen.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_detail_view.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/step_tile.dart';
import 'package:ispect/src/features/replay/replay_player.dart';
import 'package:material_ui/material_ui.dart';

const _phone = Size(360, 800);
const _desktop = Size(1200, 900);
const _whatHappened = '<script>alert(1)</script>';
const _expected = 'See [the docs](https://example.com) **now**';

void main() {
  final l10n = ISpectGeneratedLocalizationEn();
  final t0 = DateTime(2026, 1, 1, 12);
  late ISpectLogger logger;

  setUp(() {
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    ISpect.initialize(logger);
    addTearDown(ISpect.dispose);
    logger.clearHistory();
  });

  Future<String> sessionJson(
    WidgetTester tester, {
    bool withReport = true,
    bool cutTap = false,
    List<String> activeChanges = const [],
    bool aboutFailure = false,
  }) async {
    logger
      ..logData(
        ISpectLogData(
          'Tap FilledButton "pay"',
          time: t0,
          key: ISpectLogType.userAction.key,
        ),
      )
      ..logData(
        ISpectLogData(
          'Payment failed',
          time: t0.add(const Duration(seconds: 1)),
          key: ISpectLogType.error.key,
          logLevel: LogLevel.error,
          exception: const FormatException('bad'),
        ),
      );
    final logs = logger.history;
    final content = await tester.runAsync(
      () => const LogsJsonService().exportToJson(
        cutTap ? logs.sublist(1) : logs,
        metadata: const ISpectMetadata(appName: 'Shop', device: 'Pixel 9'),
        report: withReport
            ? ISpectBugReport(
                whatHappened: _whatHappened,
                expected: _expected,
                createdAt: t0.add(const Duration(minutes: 1)),
                from: t0.subtract(const Duration(minutes: 4)),
                steps: SessionSteps.of(logs),
                activeChanges: activeChanges,
                about: aboutFailure ? SessionSteps.of(logs).last : null,
              )
            : null,
      ),
    );
    return content!;
  }

  Widget shell(Widget home) => ISpectScopeController(
    model: ISpectScopeModel(isISpectEnabled: true),
    child: MaterialApp(
      localizationsDelegates: ISpectLocalization.localizationDelegates,
      supportedLocales: ISpectLocalization.supportedLocales,
      home: home,
    ),
  );

  void resize(WidgetTester tester, Size size) {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> pumpSession(
    WidgetTester tester,
    String content, {
    Size size = _phone,
  }) async {
    resize(tester, size);
    await tester.pumpWidget(shell(ISpectSessionScreen(content: content)));
    await tester.pumpAndSettle();
  }

  double top(WidgetTester tester, Finder finder) =>
      tester.getTopLeft(finder).dy;

  testWidgets('lists the changes above the steps', (tester) async {
    await pumpSession(
      tester,
      await sessionJson(tester, activeChanges: ['Theme: dark']),
      size: _desktop,
    );

    expect(
      top(tester, find.text(l10n.bugReportChanges)),
      lessThan(top(tester, find.text('Theme: dark'))),
    );
    expect(
      top(tester, find.text('Theme: dark')),
      lessThan(top(tester, find.text(l10n.bugReportStepCount(2)))),
    );
  });

  for (final size in [_phone, _desktop]) {
    group('at ${size.width.toInt()} px', () {
      testWidgets('shows the report in order', (tester) async {
        await pumpSession(tester, await sessionJson(tester), size: size);

        final order = [
          find.text(l10n.bugReportWhatHappened),
          find.text(_whatHappened),
          find.text(l10n.bugReportExpected),
          find.text(_expected),
          find.text(l10n.sessionContext),
          find.text('Device: Pixel 9'),
          find.text(l10n.bugReportStepCount(2)),
          find.byType(StepTile).first,
        ].map((finder) => top(tester, finder)).toList();

        expect(order, [...order]..sort());
        expect(
          find.text('2026-01-01 11:56:00 – 2026-01-01 12:01:00'),
          findsOneWidget,
        );
        expect(find.byType(LogsScreen), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('opens all logs', (tester) async {
        await pumpSession(tester, await sessionJson(tester), size: size);

        await tester.tap(find.text(l10n.sessionOpenLogs));
        await tester.pumpAndSettle();

        expect(find.byType(LogsScreen), findsOneWidget);
        expect(find.byType(LogDetailView), findsNothing);
      });

      testWidgets('opens a step on its entry', (tester) async {
        await pumpSession(tester, await sessionJson(tester), size: size);

        await tester.tap(find.byType(StepTile).last);
        await tester.pumpAndSettle();

        final detail = tester.widget<LogDetailView>(find.byType(LogDetailView));
        expect(detail.activeData.id, logger.history.last.id);
      });

      testWidgets('does not link a step whose entry was cut', (tester) async {
        await pumpSession(
          tester,
          await sessionJson(tester, cutTap: true),
          size: size,
        );

        final tiles = tester.widgetList<StepTile>(find.byType(StepTile));
        expect(tiles.map((tile) => tile.onTap != null), [false, true]);
      });

      testWidgets('opens the logs directly without a report', (tester) async {
        await pumpSession(
          tester,
          await sessionJson(tester, withReport: false),
          size: size,
        );

        expect(find.byType(LogsScreen), findsOneWidget);
        expect(find.text(l10n.bugReportWhatHappened), findsNothing);
      });
    });
  }

  testWidgets('shows the error of a report and opens its entry', (
    tester,
  ) async {
    await pumpSession(
      tester,
      await sessionJson(tester, aboutFailure: true),
      size: _desktop,
    );

    expect(
      top(tester, find.text(l10n.error)),
      lessThan(top(tester, find.text(l10n.bugReportWhatHappened))),
    );
    await tester.tap(find.byType(BugReportAbout));
    await tester.pumpAndSettle();

    final detail = tester.widget<LogDetailView>(find.byType(LogDetailView));
    expect(detail.activeData.id, logger.history.last.id);
  });

  testWidgets('opens a report whose error cannot be read', (tester) async {
    final content = await sessionJson(tester, aboutFailure: true);
    final document = jsonDecode(content) as Map<String, Object?>;
    (document['report']! as Map<String, Object?>)['about'] = 'broken';

    await pumpSession(tester, jsonEncode(document), size: _desktop);

    expect(find.byType(BugReportAbout), findsNothing);
    expect(find.text(_whatHappened), findsOneWidget);
  });

  testWidgets('shows loading before the file is decoded', (tester) async {
    final content = await sessionJson(tester);
    resize(tester, _phone);

    await tester.pumpWidget(shell(ISpectSessionScreen(content: content)));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('says that a file does not parse', (tester) async {
    await pumpSession(tester, '{"logs": [');

    expect(find.text(l10n.sessionInvalid), findsOneWidget);
  });

  testWidgets('says that a session has no entries', (tester) async {
    await pumpSession(tester, '{"logs":[],"metadata":{"platform":"ispect"}}');

    expect(find.text(l10n.sessionEmpty), findsOneWidget);
  });

  testWidgets('notes skipped entries and a truncated file', (tester) async {
    await pumpSession(
      tester,
      jsonEncode({
        'logs': [
          1,
          {'message': 'kept', 'time': t0.toIso8601String()},
        ],
        'metadata': {'platform': 'ispect', 'truncated': true},
      }),
    );

    expect(
      find.text('${l10n.sessionSkippedEntries(1)}\n${l10n.sessionTruncated}'),
      findsOneWidget,
    );
    expect(find.byType(LogsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows the screenshot after the texts', (tester) async {
    final screenshot = ISpectReportImage.tryParse(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwAD'
        'hgGAWjR9awAAAABJRU5ErkJggg==',
      ),
    );
    final content = await tester.runAsync(
      () => const LogsJsonService().exportToJson(
        const [],
        report: ISpectBugReport(
          whatHappened: _whatHappened,
          expected: _expected,
          createdAt: t0,
          screenshot: screenshot,
        ),
      ),
    );

    await pumpSession(tester, content!);

    final order = [
      find.text(_expected),
      find.byType(ReportImageView),
      find.text(l10n.sessionContext),
    ].map((finder) => top(tester, finder)).toList();
    expect(order, [...order]..sort());
  });

  for (final size in [_phone, _desktop]) {
    testWidgets('plays the replay at ${size.width.toInt()} px', (tester) async {
      final image = ISpectReportImage.tryParse(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwAD'
          'hgGAWjR9awAAAABJRU5ErkJggg==',
        ),
      )!;
      final content = await tester.runAsync(
        () => const LogsJsonService().exportToJson(
          const [],
          report: ISpectBugReport(
            whatHappened: _whatHappened,
            expected: _expected,
            createdAt: t0,
            frames: [ISpectReplayFrame(time: t0, image: image)],
          ),
        ),
      );

      await pumpSession(tester, content!, size: size);

      expect(find.byType(ReplayPlayer), findsOneWidget);
      expect(find.text(_whatHappened), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('has no player without frames', (tester) async {
    await pumpSession(tester, await sessionJson(tester));

    expect(find.byType(ReplayPlayer), findsNothing);
    expect(find.byTooltip(l10n.replayShowMoment), findsNothing);
  });

  testWidgets('notes a picture that was left out', (tester) async {
    await pumpSession(
      tester,
      jsonEncode({
        'logs': <Object?>[],
        'report': {
          'version': 1,
          'createdAt': t0.toIso8601String(),
          'from': null,
          'whatHappened': 'Broken',
          'expected': '',
          'steps': <Object?>[],
          'screenshot': {'png': 'not a picture'},
        },
      }),
    );

    expect(find.text(l10n.sessionSkippedImages(1)), findsOneWidget);
    expect(find.text('Broken'), findsOneWidget);
    expect(find.byType(ReportImageView), findsNothing);
  });

  testWidgets('notes a report that cannot be read', (tester) async {
    await pumpSession(
      tester,
      jsonEncode({
        'logs': [
          {'message': 'kept', 'time': t0.toIso8601String()},
        ],
        'report': {'version': 99},
        'metadata': {'platform': 'ispect'},
      }),
    );

    expect(find.text(l10n.sessionReportUnreadable), findsOneWidget);
    expect(find.byType(LogsScreen), findsOneWidget);
  });

  testWidgets('a pasted report opens on the report', (tester) async {
    final content = await sessionJson(tester);
    resize(tester, const Size(1200, 3200));
    await tester.pumpWidget(shell(const LogsScreen(options: ISpectOptions())));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.more_horiz_rounded).first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(l10n.importLogs).last);
    await tester.tap(find.text(l10n.importLogs).last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, content);
    await tester.pump();
    await tester.tap(find.text(l10n.process));
    await tester.pumpAndSettle();

    expect(find.byType(ISpectSessionScreen), findsOneWidget);
    expect(find.text(_whatHappened), findsOneWidget);
    expect(find.byType(JsonScreen), findsNothing);
  });

  test('decodes a large file', () async {
    final padding =
        'x' *
        DiagnosticProcessingPolicy.balanced.backgroundProcessingThresholdBytes;

    final file = await loadSessionFile(
      '{"logs":[{"message":"a","time":"2026-01-01T00:00:00"}],'
      '"metadata":{"platform":"ispect"},"padding":"$padding"}',
    );

    expect(file.logs.single.message, 'a');
    expect(file.report, isNull);
  });

  test('recognizes a session', () {
    expect(
      isISpectSession({'logs': <Object?>[], 'report': <String, Object?>{}}),
      isTrue,
    );
    expect(
      isISpectSession({
        'logs': <Object?>[],
        'metadata': {'platform': 'ispect'},
      }),
      isTrue,
    );
    expect(isISpectSession({'logs': <Object?>[]}), isFalse);
    expect(
      isISpectSession({'logs': 1, 'report': <String, Object?>{}}),
      isFalse,
    );
    expect(isISpectSession(<Object?>[]), isFalse);
  });
}
