import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/replay/replay_controller.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwAD'
  'hgGAWjR9awAAAABJRU5ErkJggg==',
);
final _t0 = DateTime(2026, 1, 1, 12);

DateTime _at(double seconds) =>
    _t0.add(Duration(milliseconds: (seconds * 1000).round()));

ISpectReplayFrame _frame(double seconds) => ISpectReplayFrame(
  time: _at(seconds),
  image: ISpectReportImage.tryParse(_png)!,
);

SessionStep _step(double seconds) => SessionStep(
  logId: '$seconds',
  time: _at(seconds),
  kind: SessionStepKind.action,
  text: 'at $seconds',
);

ReplayController _controller({
  List<double> frames = const [5, 6, 8],
  List<double> steps = const [5.5, 6, 7, 20],
}) {
  final controller = ReplayController(
    frames: frames.map(_frame).toList(),
    steps: steps.map(_step).toList(),
  );
  addTearDown(controller.dispose);
  return controller;
}

void main() {
  test('sorts frames that are out of time order', () {
    final controller = _controller(frames: [8, 5, 6]);

    expect(controller.frames.map((frame) => frame.time), [
      _at(5),
      _at(6),
      _at(8),
    ]);
  });

  test('takes the last step at or before the shown frame', () {
    final controller = _controller();

    expect(controller.stepIndex, isNull);
    controller.seekToFrame(1);
    expect(controller.stepIndex, 1);
    controller.seekToFrame(2);
    expect(controller.stepIndex, 2);
  });

  test('finds the current step when steps are out of order', () {
    final controller = _controller(steps: [7, 6, 5.5])..seekToFrame(1);

    expect(controller.stepIndex, 1);
  });

  test('seeks to the latest step at a time', () {
    final controller = _controller()..seekToTime(_at(6));

    expect(controller.stepIndex, 1);
    expect(controller.frameIndex, 1);
    controller.seekToTime(_at(1));
    expect(controller.stepIndex, isNull);
    expect(controller.frameIndex, 0);
  });

  test('seeks to the picture at a time before every step', () {
    final controller = _controller(frames: [0, 5, 9], steps: [20])
      ..seekToTime(_at(6));

    expect(controller.frameIndex, 1);
  });

  test('seeks to the screen at the time of a step', () {
    final controller = _controller()..seekToStep(2);

    expect(controller.frameIndex, 1);
    expect(controller.stepIndex, 2);
    controller.seekToStep(3);
    expect(controller.frameIndex, 2);
    expect(controller.stepIndex, 3);
  });

  test('shows the first frame for a step before it', () {
    final controller = _controller(steps: [1])
      ..seekToFrame(2)
      ..seekToStep(0);

    expect(controller.frameIndex, 0);
    expect(controller.stepIndex, 0);
  });

  test('walks the steps in time order', () {
    final controller = _controller(steps: [7, 5.5]);

    expect(controller.hasPreviousStep, isFalse);
    controller.nextStep();
    expect(controller.stepIndex, 1);
    controller.nextStep();
    expect(controller.stepIndex, 0);
    expect(controller.hasNextStep, isFalse);
    controller.previousStep();
    expect(controller.stepIndex, 1);
  });

  testWidgets('keeps the time between frames, at most two seconds', (
    tester,
  ) async {
    final controller = _controller(frames: [0, 1, 60])..play();

    await tester.pump(const Duration(milliseconds: 999));
    expect(controller.frameIndex, 0);
    await tester.pump(const Duration(milliseconds: 1));
    expect(controller.frameIndex, 1);
    await tester.pump(const Duration(milliseconds: 1999));
    expect(controller.frameIndex, 1);
    await tester.pump(const Duration(milliseconds: 1));
    expect(controller.frameIndex, 2);
    expect(controller.isPlaying, isFalse);
  });

  testWidgets('starts again from the beginning after the last frame', (
    tester,
  ) async {
    final controller = _controller()
      ..seekToFrame(2)
      ..play();

    expect(controller.frameIndex, 0);
    expect(controller.isPlaying, isTrue);
    controller.pause();
    await tester.pump(const Duration(seconds: 5));
    expect(controller.frameIndex, 0);
  });

  testWidgets('passes frames that share a time', (tester) async {
    final controller = _controller(frames: [1, 1, 1])..play();

    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 1));

    expect(controller.frameIndex, 2);
    expect(controller.isPlaying, isFalse);
  });

  testWidgets('does not play one frame', (tester) async {
    final controller = _controller(frames: [1])..play();

    expect(controller.canPlay, isFalse);
    expect(controller.isPlaying, isFalse);
  });

  test('has no current step without steps', () {
    final controller = _controller(steps: [])..nextStep();

    expect(controller.stepIndex, isNull);
    expect(controller.hasNextStep, isFalse);
  });
}
