import 'dart:async';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/bug_report/controllers/bug_report_controller.dart';
import 'package:ispect/src/features/bug_report/presentation/screens/bug_report_screen.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_setup.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/step_tile.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/steps_view.dart';
import 'package:ispect/src/features/replay/replay_player.dart';
import 'package:ispect/src/features/replay/screen_recorder.dart';
import 'package:ispect/src/features/screen_capture/screen_capture.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/ispect_texts_in.dart';

final class _FakeCapture implements ScreenCapture {
  int _taken = 0;

  @override
  Future<CapturedScreen?> take({
    required double pixelRatio,
    required int maxBytes,
    bool requestFrame = true,
  }) async {
    final image = ISpectReportImage.tryParse(
      Uint8List(33)
        ..setAll(0, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        ..setAll(8, [0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52])
        ..setAll(16, [0, 0, 0, ++_taken, 0, 0, 0, 1]),
    )!;
    return (image: image, recordTime: Duration.zero);
  }
}

void main() {
  final l10n = ISpectGeneratedLocalizationEn();
  const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
  late Directory cacheRoot;
  late ISpectLogger logger;
  late List<String> contents;
  late Completer<void>? gate;
  late bool fails;
  late BugReportController controller;

  setUpAll(() {
    cacheRoot = Directory.systemTemp.createTempSync('ispect-report-test-');
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, (_) async => cacheRoot.path);
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, null);
    cacheRoot.deleteSync(recursive: true);
  });

  setUp(() {
    logger = ISpectFlutter.init(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
    ISpect.initialize(logger, force: true);
    logger.clearHistory();
    contents = [];
    gate = null;
    fails = false;
    controller = BugReportController(
      share:
          (
            content, {
            required fileName,
            required pictures,
            required onShare,
          }) async {
            await gate?.future;
            if (fails) throw StateError('no share');
            contents.add(content);
            await onShare(const ISpectShareRequest(filePaths: ['report.json']));
          },
      save: (content, {required fileName}) async {
        contents.add(content);
        return '$fileName.json';
      },
    );
  });

  tearDown(() async {
    controller.dispose();
    ISpectNavigatorObserver.resetCurrent();
    await ISpect.dispose();
  });

  Finder whatHappened() => find.byType(TextField).first;
  Finder expected() => find.byType(TextField).at(1);
  Finder sendButton() => find.bySubtype<FilledButton>();

  Future<void> openForm(
    WidgetTester tester, {
    bool share = true,
    bool recording = true,
    bool recordScreen = false,
    Size size = const Size(400, 900),
    double textScale = 1,
    ISpectMetadataProvider? metadataProvider,
    bool settles = true,
    void Function(ISpectScopeModel model)? configure,
    Locale? locale,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final model = ISpectScopeModel(
      isISpectEnabled: true,
      options: ISpectOptions(
        recordUserActions: recording,
        recordScreen: recordScreen,
        onShare: share ? (_) async {} : null,
        metadataProvider: metadataProvider,
      ),
    );
    configure?.call(model);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: ISpectLocalization.localizationDelegates,
        supportedLocales: ISpectLocalization.supportedLocales,
        builder: (context, child) {
          final scaled = MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          );
          return locale == null
              ? scaled
              : Localizations.override(
                  context: context,
                  delegates: [ISpectTextsIn(locale)],
                  child: scaled,
                );
        },
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                BugReportScreen.route(model: model, controller: controller),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    if (settles) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }
  }

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  Future<void> unfold(WidgetTester tester, String part) async {
    final header = find.bySemanticsIdentifier('ispect-bug-report-$part');
    await tester.scrollUntilVisible(
      header,
      100,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await reveal(tester, header);
    await tester.tap(header);
    await tester.pumpAndSettle();
  }

  group('BugReportScreen', skip: !kISpectEnabled, () {
    const customFields = [
      ISpectReportChoice(
        id: 'severity',
        label: 'Severity',
        options: ['Blocker with a long name', 'Major', 'Minor'],
        isRequired: true,
      ),
      ISpectReportText(id: 'ticket', label: 'Ticket', hint: 'SHOP-123'),
    ];

    testWidgets('asks for a required field of the app before sending', (
      tester,
    ) async {
      await openForm(
        tester,
        configure: (model) =>
            model.options = model.options.copyWith(reportFields: customFields),
      );
      await tester.enterText(whatHappened(), 'Broken');
      await tester.tap(sendButton());
      await tester.pumpAndSettle();

      expect(contents, isEmpty);
      expect(find.text(l10n.bugReportFieldRequired), findsOneWidget);

      await tester.tap(
        find.bySemanticsIdentifier('ispect-bug-report-field-severity-1'),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.bugReportFieldRequired), findsNothing);
      await unfold(tester, 'details');
      final ticket = find.descendant(
        of: find.bySemanticsIdentifier('ispect-bug-report-field-ticket'),
        matching: find.byType(TextField),
      );
      await reveal(tester, ticket);
      await tester.enterText(ticket, 'SHOP-7');
      await tester.tap(sendButton());
      await tester.pumpAndSettle();

      final report = const LogsJsonService().getReportFromJson(
        contents.single,
      )!;
      expect(
        [for (final field in report.fields) field.value],
        ['Major', 'SHOP-7'],
      );
    });

    testWidgets('fits the fields of the app at 320 px with large text', (
      tester,
    ) async {
      await openForm(
        tester,
        size: const Size(320, 3000),
        textScale: 2,
        configure: (model) =>
            model.options = model.options.copyWith(reportFields: customFields),
      );

      await unfold(tester, 'details');
      await unfold(tester, 'included');

      expect(find.text('Severity'), findsOneWidget);
      expect(find.text('Ticket'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('asks only for what it needs until more is unfolded', (
      tester,
    ) async {
      await openForm(
        tester,
        configure: (model) =>
            model.options = model.options.copyWith(reportFields: customFields),
      );

      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Severity'), findsOneWidget);
      expect(find.text('${l10n.bugReportExpected} · Ticket'), findsOneWidget);

      await unfold(tester, 'details');

      expect(find.byType(TextField), findsNWidgets(3));
      expect(find.text('Ticket'), findsOneWidget);
    });

    testWidgets('shows the answers of the folded details', (tester) async {
      await openForm(
        tester,
        configure: (model) =>
            model.options = model.options.copyWith(reportFields: customFields),
      );
      await unfold(tester, 'details');
      await tester.enterText(expected(), 'The price\nstays');
      await tester.enterText(find.byType(TextField).at(2), ' SHOP-7 ');
      await unfold(tester, 'details');

      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('SHOP-7 · The price stays'), findsOneWidget);

      await unfold(tester, 'details');

      expect(find.text('The price\nstays'), findsOneWidget);
      expect(find.text(' SHOP-7 '), findsOneWidget);
    });

    testWidgets('unfolds the time window after a failed export', (
      tester,
    ) async {
      fails = true;
      await openForm(tester);
      await tester.enterText(whatHappened(), 'Broken');
      expect(find.text(l10n.bugReportWindow), findsNothing);

      await tester.tap(sendButton());
      await tester.pumpAndSettle();

      expect(
        find.text(l10n.bugReportWindow, skipOffstage: false),
        findsOneWidget,
      );
    });

    testWidgets('lists the changes taken at opening above the steps', (
      tester,
    ) async {
      late ISpectScopeModel model;
      await openForm(
        tester,
        size: const Size(400, 1600),
        configure: (value) => model = value..tools.display.textScale = 2,
      );

      await unfold(tester, 'included');
      model.tools.display.textScale = null;
      await tester.enterText(whatHappened(), 'Broken');
      await tester.pumpAndSettle();

      final change = find.text('Text size: 200%');
      expect(change, findsOneWidget);
      expect(
        tester.getTopLeft(find.text(l10n.bugReportChanges)).dy,
        lessThan(tester.getTopLeft(change).dy),
      );
      expect(
        tester.getTopLeft(change).dy,
        lessThan(
          tester
              .getTopLeft(
                find.text(
                  l10n.bugReportStepCount(controller.contents.steps.length),
                ),
              )
              .dy,
        ),
      );
    });

    testWidgets('has no changes section without changes', (tester) async {
      await openForm(tester, size: const Size(400, 1600));
      await unfold(tester, 'included');

      expect(find.text(l10n.bugReportChanges), findsNothing);
    });

    testWidgets('has no replay row while the screen is not recorded', (
      tester,
    ) async {
      await openForm(tester);
      await unfold(tester, 'included');

      expect(find.byType(Switch), findsNothing);
    });

    testWidgets('has no replay row without replay frames', (tester) async {
      await openForm(tester, recordScreen: true);
      await unfold(tester, 'included');

      expect(find.byType(SwitchListTile, skipOffstage: false), findsNothing);
    });

    Future<ScreenRecorder> recordTwoFrames(WidgetTester tester) async {
      final start = DateTime.now().subtract(const Duration(minutes: 2));
      var time = start;
      var isHostVisible = true;
      final recorder = ScreenRecorder(
        capture: _FakeCapture(),
        isHostVisible: () => isHostVisible,
        maxBytes: 1024,
        clock: () => time,
      )..start();
      await tester.pump(const Duration(seconds: 1));
      time = start.add(const Duration(seconds: 65));
      await tester.pump(const Duration(seconds: 1));
      isHostVisible = false;
      controller.dispose();
      controller = BugReportController(
        recorder: recorder,
        save: (content, {required fileName}) async {
          contents.add(content);
          return '$fileName.json';
        },
      );
      return recorder;
    }

    Future<Finder> revealReplayRow(WidgetTester tester) async {
      await unfold(tester, 'included');
      final row = find.byType(Switch);
      await tester.scrollUntilVisible(
        row,
        100,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await reveal(tester, row);
      return row;
    }

    testWidgets('tells the replay length and leaves it out on request', (
      tester,
    ) async {
      final recorder = await recordTwoFrames(tester);
      await openForm(tester, share: false, recordScreen: true);
      await tester.enterText(whatHappened(), 'Broken');
      final row = await revealReplayRow(tester);

      expect(find.text('1:05'), findsOneWidget);
      expect(tester.widget<Switch>(row).value, isTrue);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(row).value, isFalse);
      await tester.tap(sendButton());
      await tester.pumpAndSettle();

      expect(contents.single, isNot(contains('"frames"')));
      expect(
        const LogsJsonService().getReportFromJson(contents.single)!.frames,
        isEmpty,
      );
      recorder.stop();
    });

    testWidgets('plays the frames of the draft', (tester) async {
      final recorder = await recordTwoFrames(tester);
      logger.error('payment failed');
      await openForm(tester, share: false, recordScreen: true);
      await revealReplayRow(tester);
      final play = find.byTooltip(l10n.replayPlay);
      await reveal(tester, play);

      await tester.tap(play);
      await tester.pumpAndSettle();

      final layout = tester.widget<ReplayLayout>(find.byType(ReplayLayout));
      expect(layout.frames, hasLength(2));
      expect(layout.steps, controller.contents.steps);
      expect(tester.takeException(), isNull);
      recorder.stop();
    });

    testWidgets('takes a replay frame as the picture of the report', (
      tester,
    ) async {
      final recorder = await recordTwoFrames(tester);
      await openForm(
        tester,
        share: false,
        recordScreen: true,
        size: const Size(400, 1400),
      );
      expect(find.text(l10n.bugReportScreenshotUnavailable), findsOneWidget);

      await tester.tap(find.text(l10n.bugReportChooseFromReplay));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.bugReportUseFrame));
      await tester.pumpAndSettle();

      expect(find.byType(ReplayScreen), findsNothing);
      expect(
        controller.screenshot!.png,
        controller.replayFrames.first.image.png,
      );
      expect(find.text(l10n.bugReportEditScreenshot), findsOneWidget);
      expect(find.text(l10n.bugReportChooseFromReplay), findsOneWidget);

      await tester.tap(find.text(l10n.bugReportRemoveScreenshot));
      await tester.pumpAndSettle();

      expect(controller.screenshot, isNull);
      recorder.stop();
    });

    for (final locale in ISpectLocalization.supportedLocales) {
      testWidgets('fits 320 px with 200% text in $locale', (tester) async {
        final recorder = await recordTwoFrames(tester);
        logger.error('payment failed ' * 5);
        controller
          ..attachAbout(logger.history.last)
          ..whatHappened = 'Broken';
        await openForm(
          tester,
          recordScreen: true,
          locale: locale,
          size: const Size(320, 640),
          textScale: 2,
          configure: (model) => model.options = model.options.copyWith(
            onSendReport: (_) async => throw Exception('offline'),
          ),
        );
        controller.useReplayFrame(controller.replayFrames.first.image);
        await tester.pumpAndSettle();
        await unfold(tester, 'details');
        await unfold(tester, 'included');
        final send = find.bySemanticsIdentifier('ispect-bug-report-send');
        await tester.ensureVisible(send);
        await tester.pumpAndSettle();
        await tester.tap(send);
        await tester.pumpAndSettle();

        expect(controller.isNotSent, isTrue);
        expect(tester.takeException(), isNull);
        for (final button in [
          find.bySubtype<FilledButton>(),
          find.bySubtype<TextButton>(),
        ]) {
          for (final element in button.evaluate()) {
            final box = element.renderObject! as RenderBox;
            expect(box.size.width, lessThanOrEqualTo(320));
            expect(box.size.height, greaterThanOrEqualTo(48));
          }
        }
        recorder.stop();
      });
    }

    testWidgets('fits the replay row on a small screen with large text', (
      tester,
    ) async {
      final recorder = await recordTwoFrames(tester);
      await openForm(
        tester,
        share: false,
        recordScreen: true,
        size: const Size(360, 800),
        textScale: 2,
      );
      final row = await revealReplayRow(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('1:05'), findsOneWidget);
      expect(tester.widget<Switch>(row).value, isTrue);
      expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
      recorder.stop();
    });

    testWidgets('focuses the first of the labelled fields', (tester) async {
      await openForm(tester);

      expect(
        tester.widget<TextField>(whatHappened()).focusNode!.hasFocus,
        isTrue,
      );
      await unfold(tester, 'details');
      await unfold(tester, 'included');
      final labels = [
        l10n.bugReportWhatHappened,
        l10n.bugReportExpected,
        l10n.bugReportWindow,
      ].map((label) => tester.getTopLeft(find.text(label)).dy).toList();
      expect(labels, [...labels]..sort());
      final selected = tester
          .widgetList<ChoiceChip>(find.byType(ChoiceChip))
          .where((chip) => chip.selected);
      expect(
        (selected.single.label as Text).data,
        l10n.bugReportWindowMinutes(5),
      );
    });

    testWidgets('says what is included and unfolds the steps', (tester) async {
      logger.error('payment failed');
      await openForm(
        tester,
        metadataProvider: () => const ISpectMetadata(appName: 'Shop'),
      );

      expect(
        find.text(
          '${l10n.bugReportWindowMinutes(5)} · ${l10n.logCount(1)} · '
          '${l10n.errorCount(1)}',
        ),
        findsOneWidget,
      );
      await unfold(tester, 'included');

      expect(
        find.text('${l10n.logCount(1)} · ${l10n.errorCount(1)}'),
        findsOneWidget,
      );
      expect(find.text('App: Shop'), findsOneWidget);
      expect(find.textContaining(l10n.bugReportMasked), findsOneWidget);
      expect(find.textContaining(l10n.bugReportTextAsWritten), findsOneWidget);
      expect(find.byType(StepTile), findsNothing);

      await reveal(tester, find.text(l10n.bugReportStepCount(1)));
      await tester.tap(find.text(l10n.bugReportStepCount(1)));
      await tester.pumpAndSettle();

      expect(find.byType(StepTile), findsOneWidget);
    });

    testWidgets('announces that the app details are loading', (tester) async {
      final metadata = Completer<ISpectMetadata>();
      await openForm(
        tester,
        metadataProvider: () => metadata.future,
        settles: false,
      );
      await tester.tap(
        find.bySemanticsIdentifier('ispect-bug-report-included'),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.bySemanticsLabel(l10n.loading), findsOneWidget);
      expect(find.bySemanticsLabel(l10n.bugReportSending), findsNothing);

      metadata.complete(const ISpectMetadata(appName: 'Shop'));
      await tester.pumpAndSettle();

      expect(find.text('App: Shop'), findsOneWidget);
    });

    testWidgets('offers a longer window when there are no entries', (
      tester,
    ) async {
      await openForm(tester);
      expect(find.textContaining(l10n.bugReportNoEntries), findsOneWidget);
      await unfold(tester, 'included');

      expect(find.text(l10n.bugReportNoEntries), findsOneWidget);
      await reveal(tester, find.text(l10n.bugReportLongerWindow));
      await tester.tap(find.text(l10n.bugReportLongerWindow));
      await tester.pumpAndSettle();

      expect(controller.window, BugReportWindow.fifteenMinutes);
    });

    testWidgets('shows the setup lines of what is not configured', (
      tester,
    ) async {
      await openForm(tester, share: false, recording: false);

      expect(find.text(l10n.bugReportSave), findsOneWidget);
      expect(find.text(l10n.composerSend), findsNothing);
      await unfold(tester, 'included');
      final setup = find.text(l10n.bugReportSetup, skipOffstage: false);
      expect(find.text(stepsSetupLine, skipOffstage: false), findsNothing);
      await tester.dragUntilVisible(
        setup,
        find.byType(CustomScrollView),
        const Offset(0, -100),
      );
      await tester.pumpAndSettle();
      await tester.tap(setup);
      await tester.pumpAndSettle();
      expect(find.text(stepsSetupLine, skipOffstage: false), findsOneWidget);
      final position = tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(CustomScrollView),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      for (var i = 0; i < 3; i++) {
        position.jumpTo(position.maxScrollExtent);
        await tester.pumpAndSettle();
      }
      expect(find.text(bugReportShareSetupLine), findsOneWidget);
    });

    testWidgets(
      'asks for the text or a picture when nothing tells the problem',
      (tester) async {
        final recorder = await recordTwoFrames(tester);
        await openForm(tester, recordScreen: true);

        await tester.tap(sendButton());
        await tester.pumpAndSettle();

        expect(find.text(l10n.bugReportProblemRequired), findsOneWidget);
        expect(contents, isEmpty);
        recorder.stop();
      },
    );

    testWidgets('moves to the required field when it is empty', (tester) async {
      await openForm(tester);
      await unfold(tester, 'details');
      await tester.tap(expected());
      await tester.pumpAndSettle();

      await tester.tap(sendButton());
      await tester.pumpAndSettle();

      expect(find.text(l10n.bugReportWhatHappenedRequired), findsOneWidget);
      expect(
        tester.widget<TextField>(whatHappened()).focusNode!.hasFocus,
        isTrue,
      );
      expect(contents, isEmpty);
    });

    testWidgets('shows progress, then keeps the form until it is left', (
      tester,
    ) async {
      gate = Completer<void>();
      await openForm(tester);
      await tester.enterText(whatHappened(), 'Broken');

      await tester.tap(sendButton());
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(tester.widget<FilledButton>(sendButton()).onPressed, isNull);
      expect(tester.widget<TextField>(whatHappened()).readOnly, isTrue);
      expect(find.text('Broken'), findsOneWidget);

      gate!.complete();
      await tester.pumpAndSettle();

      expect(find.byType(BugReportScreen), findsOneWidget);
      expect(find.text(l10n.bugReportSent), findsNothing);
      expect(find.text('Broken'), findsOneWidget);
      expect(contents, hasLength(1));

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text(l10n.bugReportDraftCleared), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      expect(controller.whatHappened, isEmpty);
    });

    testWidgets('brings a shared draft back with undo', (tester) async {
      await openForm(tester);
      await tester.enterText(whatHappened(), 'Broken');
      await tester.tap(sendButton());
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.text(l10n.screenshotEditorUndo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('Broken'), findsOneWidget);
    });

    Future<void> shareAndLeave(WidgetTester tester) async {
      await openForm(tester);
      await tester.enterText(whatHappened(), 'Broken');
      await tester.tap(sendButton());
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text(l10n.bugReportDraftCleared), findsOneWidget);
    }

    testWidgets('keeps a shared draft when the form opens in time', (
      tester,
    ) async {
      await shareAndLeave(tester);

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();

      expect(find.text('Broken'), findsOneWidget);
      expect(find.text(l10n.bugReportDraftCleared), findsNothing);
    });

    testWidgets('another message does not clear a shared draft early', (
      tester,
    ) async {
      await shareAndLeave(tester);

      tester
          .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first)
          .hideCurrentSnackBar();
      await tester.pumpAndSettle();

      expect(controller.whatHappened, 'Broken');
      await tester.pump(const Duration(seconds: 11));
      expect(controller.whatHappened, isEmpty);
    });

    testWidgets('keeps a draft that was changed after sharing', (tester) async {
      await openForm(tester);
      await tester.enterText(whatHappened(), 'Broken');
      await tester.tap(sendButton());
      await tester.pumpAndSettle();
      await tester.enterText(whatHappened(), 'Broken again');
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text(l10n.bugReportDraftCleared), findsNothing);
      expect(controller.whatHappened, 'Broken again');
    });

    testWidgets('keeps the draft and says what to do after a failure', (
      tester,
    ) async {
      fails = true;
      await openForm(tester);
      await tester.enterText(whatHappened(), 'Broken');

      await tester.tap(sendButton());
      await tester.pumpAndSettle();

      expect(find.byType(BugReportScreen), findsOneWidget);
      expect(find.text(l10n.bugReportFailed), findsOneWidget);
      expect(find.text('Broken'), findsOneWidget);
    });

    Future<void> sendAndLeave(WidgetTester tester) async {
      gate = Completer<void>();
      await openForm(tester);
      await tester.enterText(whatHappened(), 'Broken');
      await tester.tap(sendButton());
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pageBack();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(BugReportScreen), findsNothing);
    }

    testWidgets('clears a draft that was shared after the form was left', (
      tester,
    ) async {
      await sendAndLeave(tester);

      gate!.complete();
      await tester.pumpAndSettle();

      expect(find.text(l10n.bugReportDraftCleared), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      expect(controller.whatHappened, isEmpty);
    });

    testWidgets('reports a failure after the form was left', (tester) async {
      fails = true;
      await sendAndLeave(tester);

      gate!.complete();
      await tester.pumpAndSettle();

      expect(find.text(l10n.bugReportFailed), findsOneWidget);
      expect(controller.whatHappened, 'Broken');
    });

    testWidgets('keeps a reopened form when its draft is shared', (
      tester,
    ) async {
      await sendAndLeave(tester);
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(BugReportScreen), findsOneWidget);

      gate!.complete();
      await tester.pumpAndSettle();

      expect(find.byType(BugReportScreen), findsOneWidget);
      expect(find.text(l10n.bugReportDraftCleared), findsNothing);
      expect(find.text('Broken'), findsOneWidget);
      expect(contents, hasLength(1));
    });

    testWidgets('saves the file where it cannot be shared', (tester) async {
      controller.dispose();
      controller = BugReportController(
        isWeb: true,
        share:
            (
              content, {
              required fileName,
              required pictures,
              required onShare,
            }) async => fail('a browser download does not reach onShare'),
        save: (content, {required fileName}) async {
          contents.add(content);
          return '$fileName.json';
        },
      );
      await openForm(tester);

      expect(find.text(l10n.bugReportSave), findsOneWidget);
      expect(find.text(l10n.composerSend), findsNothing);
      expect(find.text(l10n.bugReportShareSetup), findsNothing);
      await tester.enterText(whatHappened(), 'Broken');
      await tester.tap(sendButton());
      await tester.pumpAndSettle();

      expect(contents, hasLength(1));
      expect(
        find.text(l10n.bugReportSaved(controller.savedPath)),
        findsOneWidget,
      );
      expect(find.byType(BugReportScreen), findsNothing);
    });

    testWidgets('keeps the text of a closed form', (tester) async {
      await openForm(tester);
      await tester.enterText(whatHappened(), 'Half written');
      await tester.pageBack();
      await tester.pumpAndSettle();
      logger.info('after closing');

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('Half written'), findsOneWidget);
      expect(find.textContaining(l10n.logCount(1)), findsOneWidget);
    });

    testWidgets('fits a small screen with large text and a keyboard', (
      tester,
    ) async {
      logger.error('payment failed');
      await openForm(
        tester,
        share: false,
        recording: false,
        size: const Size(360, 800),
        textScale: 2,
      );
      await unfold(tester, 'details');
      await unfold(tester, 'included');
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(tester.getRect(sendButton()).bottom, lessThanOrEqualTo(500));
      expect(tester.getSize(sendButton()).height, greaterThanOrEqualTo(48));
    });
  });

  group('the panel', skip: !kISpectEnabled, () {
    Future<void> pumpApp(
      WidgetTester tester, {
      ISpectShareCallback? onShare,
      DraggablePanelController? panel,
    }) async {
      tester.view
        ..physicalSize = const Size(400, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: ISpectLocalization.localizationDelegates,
          supportedLocales: ISpectLocalization.supportedLocales,
          navigatorObservers: ISpectNavigatorObserver.observers(),
          builder: (context, child) => ISpectBuilder.wrap(
            controller: panel,
            options: ISpectOptions(recordUserActions: true, onShare: onShare),
            child: child!,
          ),
          home: const Scaffold(),
        ),
      );
      await tester.pumpAndSettle();
    }

    Offset stashedTab(WidgetTester tester) {
      final host = tester.renderObject(
        find.byWidgetPredicate((w) => w.runtimeType.toString() == 'PanelHost'),
      );
      bool isInPanel(Object target) {
        var node = target is RenderObject ? target : null;
        while (node != null) {
          if (identical(node, host)) return true;
          node = node.parent;
        }
        return false;
      }

      final rows = <double>[];
      for (var y = 0.0; y < 800; y += 4) {
        final result = HitTestResult();
        WidgetsBinding.instance.hitTestInView(
          result,
          Offset(390, y),
          tester.view.viewId,
        );
        if (result.path.any((entry) => isInPanel(entry.target))) rows.add(y);
      }
      return Offset(390, (rows.first + rows.last) / 2);
    }

    testWidgets('shares a report in three taps and the text', (tester) async {
      final sent = <String>[];
      bool isBusy() =>
          find.byType(LinearProgressIndicator).evaluate().isNotEmpty;
      await pumpApp(
        tester,
        onShare: (request) async =>
            sent.add(File(request.filePaths.single).readAsStringSync()),
      );

      await tester.tapAt(stashedTab(tester));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.bug_report_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(whatHappened(), 'Checkout is stuck');
      await tester.tap(sendButton());
      for (var i = 0; i < 2000 && (sent.isEmpty || isBusy()); i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }

      expect(
        sent,
        hasLength(1),
        reason: logger.history.map((log) => log.message).join('\n'),
      );
      final report = const LogsJsonService().getReportFromJson(sent.single)!;
      expect(report.whatHappened, 'Checkout is stuck');
      expect(find.byType(BugReportScreen), findsOneWidget);

      await tester.pump(const Duration(days: 1));
    });

    testWidgets('keeps one form however often it is asked for', (tester) async {
      final panel = DraggablePanelController();
      addTearDown(panel.dispose);
      await pumpApp(tester, panel: panel);
      final forms = find.byType(BugReportScreen, skipOffstage: false);

      Future<void> open() async {
        panel.expand();
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.bug_report_outlined));
        await tester.pumpAndSettle();
      }

      await open();
      await tester.enterText(whatHappened(), 'Once');
      await open();

      expect(forms, findsOneWidget);

      unawaited(
        Navigator.of(
          tester.element(forms),
        ).push(MaterialPageRoute<void>(builder: (_) => const Scaffold())),
      );
      await tester.pumpAndSettle();
      await open();

      expect(forms, findsOneWidget);
      expect(find.text('Once'), findsOneWidget);
    });

    testWidgets('keeps the draft and records nothing from the form', (
      tester,
    ) async {
      final panel = DraggablePanelController();
      addTearDown(panel.dispose);
      await pumpApp(tester, panel: panel);

      Future<void> open() async {
        panel.expand();
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.bug_report_outlined));
        await tester.pumpAndSettle();
      }

      await open();
      await tester.tap(whatHappened());
      await tester.enterText(whatHappened(), 'Typed in the form');
      await unfold(tester, 'included');
      await tester.tap(find.byType(ChoiceChip).first);
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await open();

      expect(find.text('Typed in the form'), findsOneWidget);
      expect(
        logger.history.where((log) => log.key == ISpectLogType.userAction.key),
        isEmpty,
      );
    });

    testWidgets('copies the text and keeps the form', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await openForm(tester);
      await tester.enterText(whatHappened(), 'Broken');

      await tester.tap(find.text(l10n.bugReportCopyText));
      await tester.pumpAndSettle();

      expect(copied, startsWith('### What went wrong?\n\nBroken'));
      expect(find.text(l10n.bugReportTextCopied), findsOneWidget);
      expect(find.byType(BugReportScreen), findsOneWidget);
      expect(controller.whatHappened, 'Broken');
    });

    testWidgets('asks for the description before copying', (tester) async {
      await openForm(tester);

      await tester.tap(find.text(l10n.bugReportCopyText));
      await tester.pumpAndSettle();

      expect(find.text(l10n.bugReportWhatHappenedRequired), findsOneWidget);
    });

    testWidgets('sends through the tracker and shows the link to copy', (
      tester,
    ) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await openForm(
        tester,
        configure: (model) => model.options = model.options.copyWith(
          onSendReport: (_) async => 'https://example.com/issues/7',
        ),
      );
      await tester.enterText(whatHappened(), 'Broken');

      expect(
        find.descendant(of: sendButton(), matching: find.text(l10n.share)),
        findsOneWidget,
      );
      await tester.tap(find.text(l10n.bugReportSendToTracker));
      await tester.pumpAndSettle();

      expect(find.byType(BugReportScreen), findsNothing);
      expect(find.text(l10n.bugReportSent), findsOneWidget);
      expect(find.text('https://example.com/issues/7'), findsOneWidget);
      await tester.tap(find.text(l10n.copy));
      await tester.pumpAndSettle();
      expect(copied, 'https://example.com/issues/7');
    });

    testWidgets('hides the link of a sent report after ten seconds', (
      tester,
    ) async {
      await openForm(
        tester,
        configure: (model) => model.options = model.options.copyWith(
          onSendReport: (_) async => 'https://example.com/issues/7',
        ),
      );
      await tester.enterText(whatHappened(), 'Broken');
      await tester.tap(find.text(l10n.bugReportSendToTracker));
      await tester.pumpAndSettle();
      expect(find.text('https://example.com/issues/7'), findsOneWidget);

      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();

      expect(find.text('https://example.com/issues/7'), findsNothing);
    });

    testWidgets('shares the file next to sending to the tracker', (
      tester,
    ) async {
      var sends = 0;
      await openForm(
        tester,
        configure: (model) => model.options = model.options.copyWith(
          onSendReport: (_) async {
            sends++;
            return null;
          },
        ),
      );
      await tester.enterText(whatHappened(), 'Broken');

      await tester.tap(find.text(l10n.share));
      await tester.pumpAndSettle();

      expect(sends, 0);
      expect(contents, hasLength(1));
    });

    testWidgets('names the tracker, and makes it the main action alone', (
      tester,
    ) async {
      await openForm(
        tester,
        share: false,
        configure: (model) => model.options = model.options.copyWith(
          onSendReport: (_) async => null,
          reportDestination: 'Jira',
        ),
      );

      expect(
        find.descendant(
          of: sendButton(),
          matching: find.text(l10n.bugReportSendTo('Jira')),
        ),
        findsOneWidget,
      );
    });

    testWidgets('says that the report was not sent and keeps the text', (
      tester,
    ) async {
      await openForm(
        tester,
        share: false,
        configure: (model) => model.options = model.options.copyWith(
          onSendReport: (_) async => throw Exception('offline'),
        ),
      );
      await tester.enterText(whatHappened(), 'Broken');

      expect(find.text(l10n.bugReportSave), findsOneWidget);
      await tester.tap(sendButton());
      await tester.pumpAndSettle();

      expect(find.text(l10n.bugReportNotSent), findsOneWidget);
      expect(find.text('Broken'), findsOneWidget);
    });
  });
}
