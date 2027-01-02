import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/widgets/ispect_modal_tracker.dart';
import 'package:ispect/src/features/bug_report/presentation/screens/bug_report_screen.dart';
import 'package:ispect/src/features/replay/screen_recorder.dart';
import 'package:ispect/src/features/screen_capture/screen_capture.dart';
import 'package:material_ui/material_ui.dart';

const _second = Duration(seconds: 1);
const _fast = Duration(milliseconds: 5);
const _slow = Duration(milliseconds: 40);
const _maxBytes = 4 * 1024 * 1024;

ISpectReportImage _image(int width) => ISpectReportImage.tryParse(
  Uint8List(33)
    ..setAll(0, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
    ..setAll(8, [0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52])
    ..setAll(16, [0, 0, width >> 8, width & 0xFF, 0, 0, 0, 1]),
)!;

typedef _Call = ({double pixelRatio, int maxBytes, bool requestFrame});

final class _FakeCapture implements ScreenCapture {
  final calls = <_Call>[];
  Duration recordTime = _fast;
  int? width;
  Completer<void>? gate;

  @override
  Future<CapturedScreen?> take({
    required double pixelRatio,
    required int maxBytes,
    bool requestFrame = true,
  }) async {
    calls.add((
      pixelRatio: pixelRatio,
      maxBytes: maxBytes,
      requestFrame: requestFrame,
    ));
    final image = _image(width ?? calls.length);
    await gate?.future;
    return (image: image, recordTime: recordTime);
  }
}

final class _CountingCapture implements ScreenCapture {
  _CountingCapture(this._capture);

  final ScreenCapture _capture;
  final taken = <CapturedScreen?>[];

  @override
  Future<CapturedScreen?> take({
    required double pixelRatio,
    required int maxBytes,
    bool requestFrame = true,
  }) async {
    final captured = await _capture.take(
      pixelRatio: pixelRatio,
      maxBytes: maxBytes,
      requestFrame: requestFrame,
    );
    taken.add(captured);
    return captured == null
        ? null
        : (image: captured.image, recordTime: Duration.zero);
  }
}

void main() {
  final start = DateTime(2026, 3, 4, 12);
  late DateTime now;
  late _FakeCapture capture;
  late bool isHostVisible;

  setUp(() {
    now = start;
    capture = _FakeCapture();
    isHostVisible = true;
    ISpect.initialize(
      ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false)),
    );
    ISpect.logger.clearHistory();
  });

  tearDown(ISpect.dispose);

  ScreenRecorder recorderOf({int maxBytes = _maxBytes}) => ScreenRecorder(
    capture: capture,
    isHostVisible: () => isHostVisible,
    maxBytes: maxBytes,
    clock: () => now,
  );

  List<int> widths(ScreenRecorder recorder) => [
    for (final frame in recorder.framesBetween(null, DateTime(2100)))
      frame.image.width,
  ];

  Future<void> tick(WidgetTester tester, [int count = 1]) async {
    for (var index = 0; index < count; index++) {
      now = now.add(_second);
      await tester.pump(_second);
    }
  }

  void setLifecycle(WidgetTester tester, List<AppLifecycleState> states) =>
      states.forEach(tester.binding.handleAppLifecycleStateChanged);

  void pause(WidgetTester tester) => setLifecycle(tester, [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]);

  void resume(WidgetTester tester) => setLifecycle(tester, [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]);

  group('ScreenRecorder', skip: !kISpectEnabled, () {
    testWidgets('takes a frame at half scale after each interval', (
      tester,
    ) async {
      final recorder = recorderOf()..start();

      await tester.pump(const Duration(milliseconds: 999));
      expect(capture.calls, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));

      expect(capture.calls, [
        (pixelRatio: 0.5, maxBytes: _maxBytes, requestFrame: false),
      ]);
      await tick(tester);
      expect(capture.calls, hasLength(2));
      recorder.stop();
    });

    testWidgets('takes one frame at a time', (tester) async {
      capture.gate = Completer<void>();
      final recorder = recorderOf()..start();

      await tick(tester, 5);
      expect(capture.calls, hasLength(1));

      capture.gate!.complete();
      capture.gate = null;
      await tester.pump();
      await tick(tester);
      expect(capture.calls, hasLength(2));
      recorder.stop();
    });

    testWidgets('waits a hundred times the cost of the last frame', (
      tester,
    ) async {
      capture.recordTime = const Duration(milliseconds: 20);
      final recorder = recorderOf()..start();
      await tick(tester);

      await tick(tester);
      expect(capture.calls, hasLength(1));
      await tick(tester);

      expect(capture.calls, hasLength(2));
      recorder.stop();
    });

    testWidgets('stops after two slow frames in a row, with one warning', (
      tester,
    ) async {
      capture.recordTime = _slow;
      final recorder = recorderOf()..start();

      await tick(tester, 20);
      recorder
        ..stop()
        ..start();
      await tick(tester, 20);

      expect(capture.calls, hasLength(2));
      expect(
        ISpect.logger.history.where(
          (log) => log.message!.contains('Screen replay stopped'),
        ),
        hasLength(1),
      );
      recorder.stop();
    });

    testWidgets('goes on when a slow frame is followed by a fast one', (
      tester,
    ) async {
      final recorder = recorderOf()..start();

      for (final cost in [_slow, _fast, _slow, _fast]) {
        capture.recordTime = cost;
        final taken = capture.calls.length;
        while (capture.calls.length == taken) {
          await tick(tester);
        }
      }
      await tick(tester);

      expect(capture.calls, hasLength(5));
      recorder.stop();
    });

    testWidgets('records nothing while ISpect covers the host', (tester) async {
      isHostVisible = false;
      final recorder = recorderOf()..start();

      await tick(tester, 3);
      expect(capture.calls, isEmpty);

      isHostVisible = true;
      await tick(tester);
      expect(widths(recorder), [1]);
      recorder.stop();
    });

    testWidgets('records nothing while the app is not resumed', (tester) async {
      final recorder = recorderOf()..start();
      pause(tester);

      await tick(tester, 3);
      expect(capture.calls, isEmpty);

      resume(tester);
      await tick(tester);
      expect(widths(recorder), [1]);
      recorder.stop();
    });

    testWidgets('drops a frame when the app leaves while it is taken', (
      tester,
    ) async {
      capture.gate = Completer<void>();
      final recorder = recorderOf()..start();
      await tick(tester);

      pause(tester);
      capture.gate!.complete();
      capture.gate = null;
      await tester.pump();
      expect(widths(recorder), isEmpty);

      resume(tester);
      await tick(tester);
      expect(widths(recorder), [2]);
      recorder.stop();
    });

    testWidgets('drops a frame when ISpect opens while it is taken', (
      tester,
    ) async {
      capture.gate = Completer<void>();
      final recorder = recorderOf()..start();
      await tick(tester);

      isHostVisible = false;
      capture.gate!.complete();
      capture.gate = null;
      await tester.pump();
      expect(widths(recorder), isEmpty);

      isHostVisible = true;
      await tick(tester);
      expect(widths(recorder), [2]);
      recorder.stop();
    });

    testWidgets('does not store the same picture twice in a row', (
      tester,
    ) async {
      capture.width = 7;
      final recorder = recorderOf()..start();

      await tick(tester, 3);
      capture.width = 8;
      await tick(tester);
      capture.width = 7;
      await tick(tester);

      expect(widths(recorder), [7, 8, 7]);
      recorder.stop();
    });

    testWidgets('keeps the newest 300 frames', (tester) async {
      final recorder = recorderOf()..start();

      await tick(tester, 302);

      expect(widths(recorder), [for (var i = 3; i <= 302; i++) i]);
      recorder.stop();
    });

    testWidgets('keeps the frames within its bytes', (tester) async {
      final recorder = recorderOf(maxBytes: 100)..start();

      await tick(tester, 5);

      expect(widths(recorder), [3, 4, 5]);
      recorder.stop();
    });

    testWidgets('gives the frames of a time range', (tester) async {
      final recorder = recorderOf()..start();
      await tick(tester, 4);

      final frames = recorder.framesBetween(
        start.add(const Duration(seconds: 2)),
        start.add(const Duration(seconds: 3)),
      );

      expect([for (final frame in frames) frame.image.width], [2, 3]);
      recorder.stop();
    });

    testWidgets('stopping forgets the frames and drops a late one', (
      tester,
    ) async {
      final recorder = recorderOf()..start();
      await tick(tester, 2);
      capture.gate = Completer<void>();
      await tick(tester);

      recorder.stop();
      expect(widths(recorder), isEmpty);
      capture.gate!.complete();
      await tester.pump();
      await tick(tester, 3);

      expect(widths(recorder), isEmpty);
      expect(capture.calls, hasLength(3));
    });

    testWidgets('asks for no frame in an idle app', (tester) async {
      var rootReads = 0;
      await tester.pumpWidget(const SizedBox.expand());
      final recorder = ScreenRecorder(
        capture: ScreenCapture(
          root: () {
            rootReads++;
            return null;
          },
        ),
        isHostVisible: () => true,
        maxBytes: _maxBytes,
      )..start();

      await tester.pump(const Duration(seconds: 30));

      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(rootReads, 0);
      recorder.stop();
    });

    testWidgets('keeps one frame of a screen whose secret changes', (
      tester,
    ) async {
      final key = GlobalKey();
      Widget screen(String secret) => Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox.expand(
          key: key,
          child: Center(child: Text(secret)),
        ),
      );
      final real = _CountingCapture(
        ScreenCapture(
          root: () => key.currentContext?.findRenderObject() as RenderBox?,
        ),
      );
      await tester.pumpWidget(screen('0000'));
      final recorder = ScreenRecorder(
        capture: real,
        isHostVisible: () => true,
        maxBytes: _maxBytes,
      )..start();

      for (final secret in ['aaaa', 'bbbb', 'cccc']) {
        final taken = real.taken.length;
        await tester.pump(_second);
        await tester.pumpWidget(screen(secret));
        for (var i = 0; real.taken.length == taken && i < 500; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();
        }
      }

      expect(real.taken, hasLength(3));
      expect(real.taken, everyElement(isNotNull));
      expect(widths(recorder), [400]);
      recorder.stop();
    });

    testWidgets('turning the option on and off keeps the host state', (
      tester,
    ) async {
      Widget app({required bool recordScreen}) => MaterialApp(
        localizationsDelegates: ISpectLocalization.localizationDelegates,
        supportedLocales: ISpectLocalization.supportedLocales,
        builder: (_, child) => ISpectBuilder.wrap(
          options: ISpectOptions(recordScreen: recordScreen),
          child: child!,
        ),
        home: const Scaffold(body: TextField()),
      );

      await tester.pumpWidget(app(recordScreen: false));
      await tester.pumpAndSettle();
      final state = tester.state(find.byType(TextField));
      await tester.pumpWidget(app(recordScreen: true));
      await tester.pumpAndSettle();
      await tester.pumpWidget(app(recordScreen: false));
      await tester.pumpAndSettle();

      expect(tester.state(find.byType(TextField)), same(state));
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('ISpectBuilder screen recording', skip: !kISpectEnabled, () {
    late DraggablePanelController panel;
    late ValueNotifier<double> hostWidth;
    late ValueNotifier<bool> hasModal;

    setUp(() {
      panel = DraggablePanelController();
      hostWidth = ValueNotifier<double>(40);
      hasModal = ValueNotifier<bool>(false);
    });

    tearDown(() {
      panel.dispose();
      hostWidth.dispose();
      hasModal.dispose();
    });

    Future<void> pumpApp(
      WidgetTester tester, {
      required bool recordScreen,
    }) async {
      tester.view
        ..physicalSize = const Size(400, 900)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: ISpectLocalization.localizationDelegates,
          supportedLocales: ISpectLocalization.supportedLocales,
          builder: (_, child) => ISpectBuilder.wrap(
            controller: panel,
            options: ISpectOptions(recordScreen: recordScreen),
            child: child!,
          ),
          home: Scaffold(
            body: ListenableBuilder(
              listenable: Listenable.merge([hostWidth, hasModal]),
              builder: (_, __) => Column(
                children: [
                  SizedBox(
                    width: hostWidth.value,
                    height: 100,
                    child: const ColoredBox(color: Colors.red),
                  ),
                  if (hasModal.value)
                    const ISpectModalGuard(child: SizedBox.shrink()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> draw(WidgetTester tester, double width) async {
      hostWidth.value = width;
      await tester.pump();
      for (var round = 0; round < 2; round++) {
        await tester.pump(const Duration(seconds: 10));
        tester.binding.scheduleFrame();
        await tester.pump();
        for (var i = 0; i < 30; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();
        }
      }
    }

    Future<void> openForm(WidgetTester tester) async {
      panel.expand();
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.bug_report_outlined));
      await tester.pumpAndSettle();
      await tester.tap(
        find.bySemanticsIdentifier('ispect-bug-report-included'),
      );
      await tester.pumpAndSettle();
    }

    void expectReplayOf(WidgetTester tester, int frames) {
      expect(
        find.bySemanticsIdentifier('ispect-bug-report-replay'),
        findsOneWidget,
      );
      final form = tester.widget<BugReportScreen>(find.byType(BugReportScreen));
      expect(form.controller.replayFrames, hasLength(frames));
    }

    testWidgets('shows the frames of the host in the report form', (
      tester,
    ) async {
      await pumpApp(tester, recordScreen: true);
      await draw(tester, 40);
      await draw(tester, 80);

      await openForm(tester);

      expectReplayOf(tester, 2);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('records nothing while the option is off', (tester) async {
      await pumpApp(tester, recordScreen: false);
      await draw(tester, 40);
      await draw(tester, 80);

      await openForm(tester);

      expect(find.byType(BugReportScreen), findsOneWidget);
      expect(find.byType(SwitchListTile, skipOffstage: false), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('adds no frame while an ISpect route is open', (tester) async {
      await pumpApp(tester, recordScreen: true);
      await draw(tester, 40);
      await openForm(tester);

      await draw(tester, 80);
      await draw(tester, 120);
      await draw(tester, 40);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await draw(tester, 40);
      await draw(tester, 160);
      await openForm(tester);

      expectReplayOf(tester, 2);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('adds no frame while an ISpect modal is open', (tester) async {
      await pumpApp(tester, recordScreen: true);
      await draw(tester, 40);

      hasModal.value = true;
      await tester.pump();
      await draw(tester, 80);
      await draw(tester, 120);
      await draw(tester, 40);
      hasModal.value = false;
      await tester.pump();
      await draw(tester, 160);
      await openForm(tester);

      expectReplayOf(tester, 2);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('starts empty when the option is turned on again', (
      tester,
    ) async {
      await pumpApp(tester, recordScreen: true);
      await draw(tester, 40);
      await draw(tester, 80);

      await pumpApp(tester, recordScreen: false);
      await pumpApp(tester, recordScreen: true);
      await openForm(tester);

      expect(find.byType(SwitchListTile, skipOffstage: false), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('unmounts while a capture waits for a frame', (tester) async {
      await pumpApp(tester, recordScreen: true);
      await tester.pump(const Duration(seconds: 10));

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));

      expect(tester.takeException(), isNull);
    });
  });

  test('screen recording is an option that is off by default', () {
    const off = ISpectOptions();
    final on = off.copyWith(recordScreen: true);

    expect(off.recordScreen, isFalse);
    expect(on.recordScreen, isTrue);
    expect(on.copyWith().recordScreen, isTrue);
    expect(on, isNot(off));
    expect(on.hashCode, isNot(off.hashCode));
    expect(on.toString(), contains('recordScreen: true'));
  });
}
