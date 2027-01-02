import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/bug_report/controllers/bug_report_controller.dart';
import 'package:ispect/src/features/bug_report/controllers/marked_moments.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_marks.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/step_tile.dart';
import 'package:ispect/src/features/screen_capture/screen_capture.dart';
import 'package:material_ui/material_ui.dart';

final class _FakeCapture implements ScreenCapture {
  Completer<void>? gate;
  bool fails = false;
  int _taken = 0;

  @override
  Future<CapturedScreen?> take({
    required double pixelRatio,
    required int maxBytes,
    bool requestFrame = true,
  }) async {
    await gate?.future;
    if (fails) throw StateError('no picture');
    return (
      image: ISpectReportImage.tryParse(
        Uint8List(33)
          ..setAll(0, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
          ..setAll(8, [0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52])
          ..setAll(16, [0, 0, 0, ++_taken, 0, 0, 0, 1]),
      )!,
      recordTime: Duration.zero,
    );
  }
}

void main() {
  final l10n = ISpectGeneratedLocalizationEn();
  late ISpectLogger logger;
  late _FakeCapture capture;
  late List<ISpectReportRequest> sent;
  late DateTime Function() clock;
  late BugReportController controller;

  setUp(() {
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    ISpect.initialize(logger, force: true);
    logger.clearHistory();
    addTearDown(ISpect.dispose);
    capture = _FakeCapture();
    sent = [];
    clock = DateTime.now;
    controller = BugReportController(capture: capture, clock: () => clock());
    addTearDown(controller.dispose);
  });

  Future<void> send() async {
    controller.whatHappened = 'Broken';
    final outcome = await controller.send(
      onSendReport: (request) async {
        sent.add(request);
        return null;
      },
    );
    expect(outcome, BugReportOutcome.sent);
  }

  group('MarkedMoments', skip: !kISpectEnabled, () {
    test('a report may finish after the form is disposed', () async {
      final answer = Completer<String?>();
      final controller = BugReportController(capture: capture);
      controller.marks.mark(note: 'Here');
      await pumpEventQueue();
      controller
        ..open()
        ..whatHappened = 'Broken';
      final sending = controller.send(onSendReport: (_) => answer.future);
      await pumpEventQueue();

      controller.dispose();
      answer.complete(null);

      expect(await sending, BugReportOutcome.sent);
    });

    test('a moment can take the place of the text', () async {
      controller.marks.mark(note: 'Here');
      await pumpEventQueue();
      controller.open();

      expect(
        await controller.send(onSendReport: (_) async => null),
        BugReportOutcome.sent,
      );
    });

    test('a moment keeps the time, the screen and a picture', () async {
      logger.route('Push | /home → /cart (Page)');

      expect(controller.marks.mark(), isTrue);
      await pumpEventQueue();

      final moment = controller.marks.moments.single;
      expect(moment.label, '/cart');
      expect(moment.frame?.time, moment.time);
      expect(logger.history.last.message, 'Marked moment (/cart)');
    });

    test('a note replaces the screen in the label', () {
      logger.route('Push | /home → /cart (Page)');
      controller.marks.mark(note: 'Wrong total');

      expect(controller.marks.moments.single.label, 'Wrong total');
    });

    test('only the newest moments are kept', () {
      for (var index = 0; index <= MarkedMoments.maxMoments; index++) {
        controller.marks.mark(note: '$index');
      }

      expect(controller.marks.moments, hasLength(MarkedMoments.maxMoments));
      expect(controller.marks.moments.first.label, '1');
    });

    test('a moment stays without a picture when the capture fails', () async {
      capture.fails = true;
      controller.marks.mark();
      await pumpEventQueue();

      expect(controller.marks.moments.single.frame, isNull);
    });

    test('a picture that arrives after the removal is dropped', () async {
      final gate = capture.gate = Completer<void>();
      controller.marks.mark();
      controller.marks.remove([controller.marks.moments.single.logId]);
      gate.complete();
      await pumpEventQueue();

      expect(controller.marks.moments, isEmpty);
    });
  });

  group('a report with marked moments', skip: !kISpectEnabled, () {
    test('carries the moment and its picture without the recorder', () async {
      controller.marks.mark(note: 'Wrong total');
      await pumpEventQueue();
      controller.open();
      await send();

      final request = sent.single;
      expect(request.markdown, contains('### ${l10n.bugReportMarks}'));
      expect(request.markdown, contains('Wrong total'));
      expect(request.report.frames, hasLength(1));
    });

    test('shares its picture next to the file unless it is off', () async {
      final shared = <List<Uint8List>>[];
      final controller = BugReportController(
        capture: capture,
        share:
            (
              content, {
              required fileName,
              required pictures,
              required onShare,
            }) async => shared.add(pictures),
      );
      addTearDown(controller.dispose);
      controller.marks.mark(note: 'Wrong total');
      await pumpEventQueue();
      controller.open();

      await controller.send(onShare: (_) async {});
      controller.includesReplay = false;
      await controller.send(onShare: (_) async {});

      expect(shared.first, hasLength(1));
      expect(shared.last, isEmpty);
    });

    test('takes in a picture that arrives while the form is open', () async {
      final gate = capture.gate = Completer<void>();
      controller.marks.mark();
      controller.open();
      expect(controller.replayFrames, isEmpty);

      gate.complete();
      await pumpEventQueue();

      expect(controller.replayFrames, hasLength(1));
    });

    test('leaves the picture out with the replay turned off', () async {
      controller.marks.mark();
      await pumpEventQueue();
      controller
        ..open()
        ..includesReplay = false;
      await send();

      expect(sent.single.report.frames, isEmpty);
    });

    test('widens the window to the oldest moment', () {
      controller.marks.mark();
      clock = () => DateTime.now().add(const Duration(minutes: 10));
      controller.open();

      expect(controller.window, BugReportWindow.fifteenMinutes);
      expect(controller.markedMoments, hasLength(1));
    });

    test('a moment outside the chosen window waits for the next one', () async {
      controller.marks.mark();
      clock = () => DateTime.now().add(const Duration(minutes: 10));
      controller
        ..open()
        ..selectWindow(BugReportWindow.oneMinute);
      expect(controller.markedMoments, isEmpty);
      await send();

      expect(controller.marks.moments, hasLength(1));
    });

    test('a sent moment is not in the next report', () async {
      controller.marks.mark();
      controller.open();
      await send();
      expect(controller.marks.moments, isEmpty);

      controller.open();

      expect(controller.contents.steps, isEmpty);
    });

    test('a removed moment leaves the steps, logs and pictures', () async {
      controller.marks.mark();
      await pumpEventQueue();
      controller.open();

      controller.removeMark(controller.markedMoments.single);

      expect(controller.contents.steps, isEmpty);
      expect(controller.contents.logs, isEmpty);
      expect(controller.replayFrames, isEmpty);
    });
  });

  group('marking in the app', skip: !kISpectEnabled, () {
    Widget host({bool isEnabled = true}) => MaterialApp(
      localizationsDelegates: ISpectLocalization.localizationDelegates,
      supportedLocales: ISpectLocalization.supportedLocales,
      builder: (context, app) => ISpectBuilder.wrap(
        isISpectEnabled: isEnabled,
        options: ISpectOptions(
          panelBuilder: (context, data) => Stack(
            children: [
              data.child!,
              for (final action in data.actions)
                if (action.label == l10n.markMoment)
                  Align(
                    alignment: Alignment.topLeft,
                    child: TextButton(
                      onPressed: action.onPressed,
                      child: Text('mark ${action.badge?.label}'),
                    ),
                  ),
            ],
          ),
        ),
        child: app!,
      ),
      home: const Scaffold(body: Text('host')),
    );

    testWidgets('does nothing without a host or while ISpect is off', (
      tester,
    ) async {
      expect(ISpect.markMoment(), isFalse);

      await tester.pumpWidget(host(isEnabled: false));
      await tester.pumpAndSettle();

      expect(ISpect.markMoment(), isFalse);
      expect(
        logger.history.where((log) => log.key == ISpectLogType.mark.key),
        isEmpty,
      );
    });

    testWidgets('the panel counts moments and the form lists them', (
      tester,
    ) async {
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();

      await tester.tap(find.text('mark null'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text(l10n.momentMarked), findsOneWidget);
      expect(find.text('mark 1'), findsOneWidget);
      expect(ISpect.markMoment(note: 'Wrong total'), isTrue);
      await tester.pump();
      expect(find.text('mark 2'), findsOneWidget);

      expect(ISpect.openBugReport(), isTrue);
      await tester.pumpAndSettle();
      expect(find.byType(BugReportMarks), findsOneWidget);
      expect(find.text('Wrong total'), findsOneWidget);

      await tester.ensureVisible(find.text('Wrong total'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Wrong total'));
      await tester.pumpAndSettle();
      final shown = tester
          .widgetList<StepTile>(find.byType(StepTile))
          .where((tile) => tile.isSelected)
          .single;
      expect(shown.step.text, contains('Wrong total'));
      Navigator.of(tester.element(find.byType(StepTile).first)).pop();
      await tester.pumpAndSettle();

      for (var left = 2; left > 0; left--) {
        final remove = find.byTooltip(l10n.bugReportRemoveMark).first;
        await tester.ensureVisible(remove);
        await tester.pumpAndSettle();
        await tester.tap(remove);
        await tester.pumpAndSettle();
      }

      expect(find.byType(BugReportMarks), findsNothing);
    });
  });
}
