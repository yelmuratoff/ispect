import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:ispect/ispect.dart';

/// Moves through the frames of a replay and finds the step of each one.
class ReplayController extends ChangeNotifier {
  ReplayController({
    required List<ISpectReplayFrame> frames,
    required List<SessionStep> steps,
  }) : frames = List.unmodifiable(
         _sortedByTime<ISpectReplayFrame>(frames, (frame) => frame.time),
       ),
       steps = List.unmodifiable(steps) {
    _order = _sortedByTime([
      for (var index = 0; index < steps.length; index++) index,
    ], (index) => steps[index].time);
  }

  static const _maxGap = Duration(seconds: 2);

  /// The frames, oldest first.
  final List<ISpectReplayFrame> frames;

  /// The steps in the order they were given.
  final List<SessionStep> steps;

  late final List<int> _order;
  int _frameIndex = 0;
  int? _chosenStep;
  Timer? _timer;

  int get frameIndex => _frameIndex;

  ISpectReplayFrame? get frame => frames.isEmpty ? null : frames[_frameIndex];

  /// The index in [steps] of the current step, or null before the first one.
  int? get stepIndex {
    if (_chosenStep case final chosen?) return chosen;
    final shown = frame;
    if (shown == null) return null;
    int? current;
    for (final index in _order) {
      if (steps[index].time.isAfter(shown.time)) break;
      current = index;
    }
    return current;
  }

  bool get isPlaying => _timer != null;

  bool get canPlay => frames.length > 1;

  bool get hasPreviousStep => _stepPosition > 0;

  bool get hasNextStep => _stepPosition < _order.length - 1;

  int get _stepPosition {
    final current = stepIndex;
    return current == null ? -1 : _order.indexOf(current);
  }

  void play() {
    if (!canPlay || isPlaying) return;
    if (_frameIndex == frames.length - 1) {
      _frameIndex = 0;
      _chosenStep = null;
    }
    _schedule();
    notifyListeners();
  }

  void pause() {
    if (!isPlaying) return;
    _stop();
    notifyListeners();
  }

  void seekToFrame(int index) {
    if (frames.isEmpty) return;
    final wasPlaying = isPlaying;
    _stop();
    _frameIndex = index.clamp(0, frames.length - 1);
    _chosenStep = null;
    if (wasPlaying && _frameIndex < frames.length - 1) _schedule();
    notifyListeners();
  }

  /// Pauses on the screen as it was at the time of the step.
  void seekToStep(int index) {
    if (index < 0 || index >= steps.length) return;
    _stop();
    _frameIndex = _frameAt(steps[index].time);
    _chosenStep = index;
    notifyListeners();
  }

  /// Pauses on the latest step at [time], or on the picture shown then.
  void seekToTime(DateTime time) {
    final index = _order.lastWhereOrNull(
      (index) => !steps[index].time.isAfter(time),
    );
    if (index != null) return seekToStep(index);
    seekToFrame(_frameAt(time));
  }

  int _frameAt(DateTime time) {
    final next = frames.indexWhere((frame) => frame.time.isAfter(time));
    return switch (next) {
      -1 => frames.isEmpty ? 0 : frames.length - 1,
      0 => 0,
      _ => next - 1,
    };
  }

  void nextStep() {
    if (hasNextStep) seekToStep(_order[_stepPosition + 1]);
  }

  void previousStep() {
    if (hasPreviousStep) seekToStep(_order[_stepPosition - 1]);
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  void _schedule() {
    final gap = frames[_frameIndex + 1].time.difference(
      frames[_frameIndex].time,
    );
    _timer = Timer(gap > _maxGap ? _maxGap : gap, _advance);
  }

  void _advance() {
    _frameIndex++;
    _chosenStep = null;
    if (_frameIndex < frames.length - 1) {
      _schedule();
    } else {
      _timer = null;
    }
    notifyListeners();
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  static List<T> _sortedByTime<T>(
    List<T> items,
    DateTime Function(T item) timeOf,
  ) {
    final sorted = List.of(items);
    mergeSort<T>(sorted, compare: (a, b) => timeOf(a).compareTo(timeOf(b)));
    return sorted;
  }
}
