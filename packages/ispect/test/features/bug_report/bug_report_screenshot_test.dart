import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/bug_report/controllers/bug_report_controller.dart';
import 'package:ispect/src/features/bug_report/presentation/screens/bug_report_screen.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/report_image_view.dart';
import 'package:ispect/src/features/screen_capture/screen_capture.dart';
import 'package:material_ui/material_ui.dart';

const _onePixel =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
    'WjR9awAAAABJRU5ErkJggg==';

void main() {
  final l10n = ISpectGeneratedLocalizationEn();
  const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
  late Directory cacheRoot;
  late GlobalKey hostKey;
  late ValueNotifier<Color> hostColor;
  late List<String> contents;
  late BugReportController controller;

  setUpAll(() {
    cacheRoot = Directory.systemTemp.createTempSync('ispect-screenshot-test-');
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, (_) async => cacheRoot.path);
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, null);
    cacheRoot.deleteSync(recursive: true);
  });

  void start({DiagnosticResourceLimits? limits}) {
    final logger = ISpectFlutter.init(
      options: ISpectLoggerOptions(
        useConsoleLogs: false,
        resourceLimits: limits ?? DiagnosticResourceLimits.balanced,
      ),
    );
    ISpect.initialize(logger, force: true);
    logger.clearHistory();
  }

  BugReportController createController({RenderBox? Function()? root}) =>
      BugReportController(
        capture: ScreenCapture(
          root:
              root ??
              () => hostKey.currentContext?.findRenderObject() as RenderBox?,
        ),
        share:
            (
              content, {
              required fileName,
              required pictures,
              required onShare,
            }) async {
              contents.add(content);
            },
        save: (content, {required fileName}) async {
          contents.add(content);
          return '$fileName.json';
        },
      );

  setUp(() {
    start();
    hostKey = GlobalKey();
    hostColor = ValueNotifier(const Color(0xFFFF0000));
    contents = [];
    controller = createController();
  });

  tearDown(() async {
    controller.dispose();
    hostColor.dispose();
    await ISpect.dispose();
  });

  Future<void> waitFor(WidgetTester tester, bool Function() isDone) async {
    for (var attempt = 0; attempt < 500 && !isDone(); attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(isDone(), isTrue);
  }

  bool isCaptured() => controller.screenshotState != ScreenshotState.capturing;

  Future<void> pumpHost(
    WidgetTester tester, {
    Size size = const Size(400, 900),
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final model = ISpectScopeModel(
      isISpectEnabled: true,
      options: ISpectOptions(onShare: (_) async {}),
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: ISpectLocalization.localizationDelegates,
        supportedLocales: ISpectLocalization.supportedLocales,
        builder: (context, child) => ISpectScopeController(
          model: model,
          child: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                RepaintBoundary(
                  key: hostKey,
                  child: ValueListenableBuilder<Color>(
                    valueListenable: hostColor,
                    builder: (_, color, __) => SizedBox.square(
                      dimension: 100,
                      child: ColoredBox(color: color),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    BugReportScreen.route(model: model, controller: controller),
                  ),
                  child: const Text('open'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> openForm(WidgetTester tester) async {
    await tester.tap(find.text('open'));
    await tester.pump();
    await waitFor(tester, isCaptured);
    await tester.pumpAndSettle();
  }

  Future<void> closeForm(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  Future<Map<String, dynamic>> sendReport(WidgetTester tester) async {
    controller.whatHappened = 'Broken';
    unawaited(controller.send());
    await waitFor(tester, () => contents.isNotEmpty);
    await tester.pumpAndSettle();
    final document = jsonDecode(contents.single) as Map<String, dynamic>;
    return document['report'] as Map<String, dynamic>;
  }

  group('bug report screenshot', skip: !kISpectEnabled, () {
    testWidgets('opens at once and shows progress', (tester) async {
      await pumpHost(tester);

      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(BugReportScreen), findsOneWidget);
      expect(find.text(l10n.bugReportCapturing), findsOneWidget);
      expect(find.text(l10n.bugReportAddScreenshot), findsNothing);

      await waitFor(tester, isCaptured);
      await tester.pumpAndSettle();

      expect(find.text(l10n.bugReportAddScreenshot), findsOneWidget);
      expect(find.text(l10n.bugReportScreenshotCovered), findsNothing);
    });

    testWidgets('adds, removes and adds the picture again', (tester) async {
      await pumpHost(tester);
      await openForm(tester);
      expect(controller.screenshot, isNull);

      await press(tester, l10n.bugReportAddScreenshot);

      expect(find.byType(ReportImageView), findsOneWidget);
      expect(find.text(l10n.bugReportScreenshotCovered), findsOneWidget);
      expect(find.text(l10n.bugReportUseCurrentScreen), findsNothing);

      await press(tester, l10n.bugReportRemoveScreenshot);

      expect(find.byType(ReportImageView), findsNothing);
      expect(find.text(l10n.bugReportAddScreenshot), findsOneWidget);
    });

    testWidgets('sends the added picture and clears it', (tester) async {
      await pumpHost(tester);
      await openForm(tester);
      await press(tester, l10n.bugReportAddScreenshot);
      final png = controller.screenshot!.png;

      final report = await sendReport(tester);

      expect((report['screenshot'] as Map)['png'], base64Encode(png));
      expect(controller.screenshot, isNull);
    });

    testWidgets('sends only the edited picture', (tester) async {
      await pumpHost(tester);
      await openForm(tester);
      await press(tester, l10n.bugReportAddScreenshot);
      final original = controller.screenshot!.png;

      await press(tester, l10n.bugReportEditScreenshot);
      await press(tester, l10n.screenshotEditorHide);
      await press(tester, l10n.screenshotEditorAddArea);
      await tester.tap(find.text(l10n.screenshotEditorDone));
      await waitFor(
        tester,
        () => find.text(l10n.screenshotEditorDone).evaluate().isEmpty,
      );
      await tester.pumpAndSettle();
      final edited = controller.screenshot!.png;
      expect(edited, isNot(original));

      await press(tester, l10n.bugReportRemoveScreenshot);
      await press(tester, l10n.bugReportAddScreenshot);
      final report = await sendReport(tester);

      expect((report['screenshot'] as Map)['png'], base64Encode(edited));
      expect(contents.single, isNot(contains(base64Encode(original))));
    });

    testWidgets('leaves the picture out unless it was added', (tester) async {
      await pumpHost(tester);
      await openForm(tester);
      expect(controller.candidate, isNotNull);

      final report = await sendReport(tester);

      expect(report, isNot(contains('screenshot')));
    });

    testWidgets('keeps the added picture and drops the candidate', (
      tester,
    ) async {
      await pumpHost(tester);
      await openForm(tester);
      await press(tester, l10n.bugReportAddScreenshot);

      await closeForm(tester);

      expect(controller.screenshot, isNotNull);
      expect(controller.candidate, isNull);
    });

    testWidgets('offers the current screen over a kept draft', (tester) async {
      await pumpHost(tester);
      await openForm(tester);
      await press(tester, l10n.bugReportAddScreenshot);
      final first = controller.screenshot!.png;
      await closeForm(tester);

      await openForm(tester);
      expect(find.text(l10n.bugReportUseCurrentScreen), findsNothing);
      await closeForm(tester);

      hostColor.value = const Color(0xFF00FF00);
      await tester.pump();
      await openForm(tester);
      await press(tester, l10n.bugReportUseCurrentScreen);

      expect(controller.screenshot!.png, isNot(first));
      expect(find.text(l10n.bugReportUseCurrentScreen), findsNothing);
    });

    testWidgets('ignores a capture of an earlier opening', (tester) async {
      await pumpHost(tester);

      controller.open();
      await tester.pump();
      controller.close(controller.opening);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();

      expect(controller.candidate, isNull);
      expect(controller.screenshotState, ScreenshotState.unavailable);
    });

    testWidgets('says that the screen could not be captured', (tester) async {
      controller.dispose();
      controller = createController(root: () => null);
      await pumpHost(tester);

      await openForm(tester);

      expect(find.text(l10n.bugReportScreenshotUnavailable), findsOneWidget);
      expect(find.text(l10n.bugReportAddScreenshot), findsNothing);
    });

    testWidgets('gives up on a capture that does not finish', (tester) async {
      await pumpHost(tester);

      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();

      expect(find.text(l10n.bugReportScreenshotUnavailable), findsOneWidget);
    });

    testWidgets('gives the picture an eighth of the document', (tester) async {
      await ISpect.dispose();
      start(
        limits: const DiagnosticResourceLimits(
          maxCapturedValueBytes: 128,
          maxLogRecordBytes: 256,
          maxExportDocumentBytes: 512,
        ),
      );
      await pumpHost(tester);

      await openForm(tester);

      expect(controller.screenshotState, ScreenshotState.unavailable);
    });

    testWidgets('fits 360 px with large text', (tester) async {
      await pumpHost(tester, size: const Size(360, 800), textScale: 2);
      await openForm(tester);
      final add = find.widgetWithText(
        OutlinedButton,
        l10n.bugReportAddScreenshot,
      );
      await tester.ensureVisible(add);
      await tester.pumpAndSettle();
      expect(tester.getSize(add).height, greaterThanOrEqualTo(48));

      await press(tester, l10n.bugReportAddScreenshot);
      await tester.ensureVisible(find.text(l10n.bugReportRemoveScreenshot));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('opens the picture full screen with zoom', (tester) async {
      await pumpHost(tester);
      await openForm(tester);
      await press(tester, l10n.bugReportAddScreenshot);
      await tester.ensureVisible(find.byType(ReportImageView));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ReportImageView));
      await tester.pumpAndSettle();

      final viewer = tester.widget<InteractiveViewer>(
        find.byType(InteractiveViewer),
      );
      Matrix4 matrix() => viewer.transformationController!.value;
      await tester.tap(find.byTooltip(l10n.reportImageZoomIn));
      await tester.pump();
      expect(matrix().getMaxScaleOnAxis(), 1.5);

      final before = matrix().getTranslation().x;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      expect(matrix().getTranslation().x, lessThan(before));

      await tester.tap(find.byTooltip(l10n.reportImageZoomOut));
      await tester.pump();
      expect(matrix().getMaxScaleOnAxis(), 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsNothing);
    });

    testWidgets('says that a picture cannot be shown', (tester) async {
      final broken = ISpectReportImage.tryParse(
        Uint8List.fromList([
          ...base64Decode(_onePixel).take(33),
          ...List.filled(16, 0),
        ]),
      )!;

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: ISpectLocalization.localizationDelegates,
          supportedLocales: ISpectLocalization.supportedLocales,
          home: Scaffold(
            body: ReportImageView(image: broken, semanticsLabel: 'picture'),
          ),
        ),
      );
      await waitFor(
        tester,
        () => find.text(l10n.reportImageInvalid).evaluate().isNotEmpty,
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('sends a picture without the text of the host', (tester) async {
      tester.view
        ..physicalSize = const Size(400, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(ISpectNavigatorObserver.resetCurrent);
      final panel = DraggablePanelController();
      addTearDown(panel.dispose);
      Uint8List? picture;
      final sent = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: ISpectLocalization.localizationDelegates,
          supportedLocales: ISpectLocalization.supportedLocales,
          builder: (context, child) => ISpectBuilder.wrap(
            controller: panel,
            options: ISpectOptions(
              onShare: (request) async {
                sent.add(File(request.filePaths.first).readAsStringSync());
                picture = File(request.filePaths.last).readAsBytesSync();
              },
            ),
            child: child!,
          ),
          home: const Scaffold(body: Text('hunter2-secret')),
        ),
      );
      await tester.pumpAndSettle();
      panel.expand();
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.bug_report_outlined));
      await tester.pump();
      await waitFor(
        tester,
        () => find.text(l10n.bugReportAddScreenshot).evaluate().isNotEmpty,
      );
      await tester.pumpAndSettle();
      await press(tester, l10n.bugReportAddScreenshot);

      await tester.enterText(find.byType(TextField).first, 'Broken');
      await tester.tap(find.bySubtype<FilledButton>());
      for (var i = 0; i < 2000 && sent.isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }

      expect(sent.single, isNot(contains('hunter2-secret')));
      expect(
        picture,
        const LogsJsonService().getReportFromJson(sent.single)!.screenshot!.png,
      );
      await tester.pump(const Duration(days: 1));
    });
  });
}
