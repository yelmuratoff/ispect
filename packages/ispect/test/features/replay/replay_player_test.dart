import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/step_tile.dart';
import 'package:ispect/src/features/replay/replay_controller.dart';
import 'package:ispect/src/features/replay/replay_player.dart';
import 'package:material_ui/material_ui.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwAD'
  'hgGAWjR9awAAAABJRU5ErkJggg==',
);
final _t0 = DateTime(2026, 1, 1, 12);

List<ISpectReplayFrame> _frames(int count) => [
  for (var index = 0; index < count; index++)
    ISpectReplayFrame(
      time: _t0.add(Duration(seconds: index)),
      image: ISpectReportImage.tryParse(_png)!,
    ),
];

List<SessionStep> _steps(int count) => [
  for (var index = 0; index < count; index++)
    SessionStep(
      logId: '$index',
      time: _t0.add(Duration(seconds: index)),
      kind: SessionStepKind.action,
      text: 'Step $index',
    ),
];

Finder _identified(String identifier) => find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.identifier == identifier,
);

final _selected = find.byWidgetPredicate(
  (widget) => widget is StepTile && widget.isSelected,
);

void main() {
  final l10n = ISpectGeneratedLocalizationEn();

  Widget shell(Widget home, {double textScale = 1}) => ISpectScopeController(
    model: ISpectScopeModel(isISpectEnabled: true),
    child: MaterialApp(
      localizationsDelegates: ISpectLocalization.localizationDelegates,
      supportedLocales: ISpectLocalization.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(body: home),
    ),
  );

  void resize(WidgetTester tester, Size size) {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> pumpLayout(
    WidgetTester tester, {
    Size size = const Size(360, 800),
    double textScale = 1,
    int frames = 40,
    int steps = 40,
    List<Widget> header = const [],
    VoidCallback? Function(SessionStep step)? onOpenStep,
    DateTime? startAt,
  }) async {
    resize(tester, size);
    await tester.pumpWidget(
      shell(
        ReplayLayout(
          frames: _frames(frames),
          steps: _steps(steps),
          header: header,
          onOpenStep: onOpenStep,
          startAt: startAt,
        ),
        textScale: textScale,
      ),
    );
    await tester.pump();
  }

  testWidgets('opens at a moment with its step in view', (tester) async {
    await pumpLayout(tester, startAt: _steps(40)[30].time);
    await tester.pump();

    final shown = tester
        .widgetList<StepTile>(find.byType(StepTile))
        .where((tile) => tile.isSelected);
    expect(shown.single.number, 31);
  });

  testWidgets('shows the steps alone when there is no picture', (tester) async {
    await pumpLayout(tester, frames: 0, startAt: _steps(40)[30].time);
    await tester.pump();

    expect(find.byType(ReplayPlayer), findsNothing);
    expect(_identified('ispect-step-show-moment'), findsNothing);
    expect(
      tester
          .widgetList<StepTile>(find.byType(StepTile))
          .where((tile) => tile.isSelected),
      hasLength(1),
    );
  });

  ReplayController controllerOf(WidgetTester tester) =>
      tester.widget<ReplayPlayer>(find.byType(ReplayPlayer)).controller;

  Future<void> play(WidgetTester tester, int seconds) async {
    await tester.tap(_identified('ispect-replay-play'));
    for (var second = 0; second < seconds; second++) {
      await tester.pump(const Duration(seconds: 1));
    }
  }

  group('decoding', () {
    late List<ui.Image> images;
    late List<Completer<ui.Image>> requests;
    late ReplayController controller;

    Future<void> pumpPlayer(WidgetTester tester) async {
      images = [
        for (var width = 1; width <= 2; width++)
          (await tester.runAsync(
            () => createTestImage(width: width, cache: false),
          ))!,
      ];
      for (final image in images) {
        addTearDown(image.dispose);
      }
      requests = [];
      controller = ReplayController(frames: _frames(3), steps: const []);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        shell(
          ReplayPlayer(
            controller: controller,
            decode: (_) {
              final request = Completer<ui.Image>();
              requests.add(request);
              return request.future;
            },
          ),
        ),
      );
    }

    ui.Image? shown(WidgetTester tester) =>
        tester.widget<RawImage>(find.byType(RawImage)).image;

    testWidgets('keeps the old frame until the next one is ready', (
      tester,
    ) async {
      await pumpPlayer(tester);
      requests.last.complete(images[0].clone());
      await tester.pumpAndSettle();

      controller.seekToFrame(1);
      await tester.pump();
      expect(shown(tester)!.width, 1);

      requests.last.complete(images[1].clone());
      await tester.pumpAndSettle();
      expect(shown(tester)!.width, 2);
    });

    testWidgets('keeps the previous frame when one cannot be decoded', (
      tester,
    ) async {
      await pumpPlayer(tester);
      requests.last.complete(images[0].clone());
      await tester.pumpAndSettle();

      controller.seekToFrame(1);
      requests.last.completeError(Exception('broken'));
      await tester.pumpAndSettle();

      expect(shown(tester)!.width, 1);
      expect(find.text(l10n.reportImageInvalid), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('says that the first frame cannot be shown', (tester) async {
      await pumpPlayer(tester);
      requests.last.completeError(Exception('broken'));
      await tester.pumpAndSettle();

      expect(find.text(l10n.reportImageInvalid), findsOneWidget);
    });

    testWidgets('decodes only the latest of the frames passed meanwhile', (
      tester,
    ) async {
      await pumpPlayer(tester);
      controller
        ..seekToFrame(1)
        ..seekToFrame(2);
      expect(requests, hasLength(1));

      requests.last.complete(images[0].clone());
      await tester.pump();

      expect(requests, hasLength(2));
    });
  });

  testWidgets('plays nothing until Play is pressed', (tester) async {
    await pumpLayout(tester);
    await tester.pump(const Duration(seconds: 10));

    expect(controllerOf(tester).frameIndex, 0);
    await play(tester, 2);
    expect(controllerOf(tester).frameIndex, 2);
    expect(find.byTooltip(l10n.replayPause), findsOneWidget);
  });

  testWidgets('toggles play with space while it has focus', (tester) async {
    await pumpLayout(tester);
    await tester.tap(_identified('ispect-replay-picture'));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(controllerOf(tester).isPlaying, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(controllerOf(tester).isPlaying, isFalse);
  });

  testWidgets('names every control and reads the slider', (tester) async {
    await pumpLayout(tester);

    for (final identifier in const [
      'ispect-replay-previous-step',
      'ispect-replay-play',
      'ispect-replay-next-step',
      'ispect-replay-slider',
    ]) {
      expect(_identified(identifier), findsOneWidget);
    }
    expect(find.byTooltip(l10n.replayPreviousStep), findsOneWidget);
    expect(find.byTooltip(l10n.replayPlay), findsOneWidget);
    expect(find.byTooltip(l10n.replayNextStep), findsOneWidget);
    final slider = tester.widget<Slider>(find.byType(Slider));
    expect(
      slider.semanticFormatterCallback!(2),
      l10n.replayFrameValue('12:00:02', 3, 40),
    );
  });

  testWidgets('moves between steps with the buttons', (tester) async {
    await pumpLayout(tester);

    await tester.tap(_identified('ispect-replay-next-step'));
    await tester.pump();
    expect(controllerOf(tester).stepIndex, 1);

    await tester.tap(_identified('ispect-replay-previous-step'));
    await tester.pump();
    expect(controllerOf(tester).stepIndex, 0);
  });

  testWidgets('opens a step on tap and seeks with its button', (tester) async {
    final opened = <String>[];
    await pumpLayout(
      tester,
      onOpenStep: (step) =>
          () => opened.add(step.logId),
    );

    await tester.tap(find.text('Step 2'));
    expect(opened, ['2']);
    expect(controllerOf(tester).frameIndex, 0);

    await tester.tap(find.byTooltip(l10n.replayShowMoment).at(2));
    await tester.pump();
    expect(controllerOf(tester).frameIndex, 2);
    expect(tester.widget<StepTile>(_selected).step.logId, '2');
    expect(opened, ['2']);
  });

  testWidgets('pauses when another screen covers it', (tester) async {
    await pumpLayout(tester);
    await play(tester, 1);
    final controller = controllerOf(tester);

    unawaited(
      Navigator.of(
        tester.element(find.byType(ReplayPlayer)),
      ).push(MaterialPageRoute<void>(builder: (_) => const Scaffold())),
    );
    await tester.pump();
    await tester.pump();

    expect(controller.isPlaying, isFalse);
    await tester.pumpAndSettle();
  });

  testWidgets('keeps the current step in view while playing', (tester) async {
    await pumpLayout(tester);

    await play(tester, 25);

    expect(tester.widget<StepTile>(_selected).step.logId, '25');
    controllerOf(tester).pause();
  });

  testWidgets('leaves the steps alone for three seconds after a scroll', (
    tester,
  ) async {
    await pumpLayout(tester);
    await play(tester, 25);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, 3000));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Step 0'), findsOneWidget);
    expect(_selected, findsNothing);

    for (var second = 0; second < 3; second++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(_selected, findsOneWidget);
    controllerOf(tester).pause();
  });

  testWidgets('puts the player beside the steps at 1200 px', (tester) async {
    await pumpLayout(tester, size: const Size(1200, 900));
    final player = find.byType(ReplayPlayer);
    final before = tester.getTopLeft(player);

    expect(
      tester.getTopRight(player).dx,
      lessThanOrEqualTo(tester.getTopLeft(find.byType(StepTile).first).dx),
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pump();

    expect(tester.getTopLeft(player), before);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pins the player above the steps at 360 px and 200% text', (
    tester,
  ) async {
    await pumpLayout(tester, textScale: 2);
    final player = find.byType(ReplayPlayer);
    final before = tester.getTopLeft(player);

    expect(tester.getSize(player).height, lessThanOrEqualTo(800 * 0.45));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pump();

    expect(tester.getTopLeft(player), before);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scrolls the player away on a landscape phone', (tester) async {
    await pumpLayout(tester, size: const Size(800, 360));
    final player = find.byType(ReplayPlayer, skipOffstage: false);
    final before = tester.getTopLeft(player);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
    await tester.pump();

    expect(tester.getTopLeft(player).dy, lessThan(before.dy));
    expect(tester.takeException(), isNull);
  });

  Future<void> expectReplayStaysInView(
    WidgetTester tester, {
    List<Widget> header = const [],
  }) async {
    await pumpLayout(tester, size: const Size(800, 360), header: header);

    await play(tester, 5);

    expect(controllerOf(tester).stepIndex, 5);
    for (final identifier in const [
      'ispect-replay-picture',
      'ispect-replay-play',
    ]) {
      final rect = tester.getRect(_identified(identifier));
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(360));
    }
    controllerOf(tester).pause();
  }

  testWidgets('stays in view while playing on a landscape phone', (
    tester,
  ) async {
    await expectReplayStaysInView(tester);
  });

  testWidgets('stays in view while playing above a header', (tester) async {
    await expectReplayStaysInView(
      tester,
      header: const [SliverToBoxAdapter(child: SizedBox(height: 600))],
    );
  });

  testWidgets('pauses and opens the current frame in full size', (
    tester,
  ) async {
    final image = (await tester.runAsync(
      () => createTestImage(width: 2, cache: false),
    ))!;
    addTearDown(image.dispose);
    final controller = ReplayController(frames: _frames(3), steps: const []);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      shell(
        ReplayPlayer(
          controller: controller,
          decode: (_) async => image.clone(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    controller.play();
    await tester.pump();

    await tester.tap(find.byTooltip(l10n.replayEnlarge));
    await tester.pumpAndSettle();

    expect(controller.isPlaying, isFalse);
    expect(find.byType(InteractiveViewer), findsOneWidget);
  });

  testWidgets('shows one frame without steps and cannot play', (tester) async {
    await pumpLayout(tester, frames: 1, steps: 0);

    expect(find.byType(StepTile), findsNothing);
    expect(
      tester
          .widget<IconButton>(
            find.descendant(
              of: _identified('ispect-replay-play'),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
    expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
    expect(tester.takeException(), isNull);
  });
}
