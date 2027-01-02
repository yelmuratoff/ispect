import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/services/network_transaction_service.dart';

/// How far back from its opening a bug report reaches.
enum BugReportWindow {
  oneMinute(Duration(minutes: 1)),
  fiveMinutes(Duration(minutes: 5)),
  fifteenMinutes(Duration(minutes: 15)),
  session(null);

  const BugReportWindow(this.duration);

  final Duration? duration;

  BugReportWindow? get longer =>
      index + 1 < values.length ? values[index + 1] : null;

  /// This window, or the shortest longer one that reaches back from [until] to
  /// [time].
  BugReportWindow widenedTo(DateTime time, {required DateTime until}) =>
      values.skip(index).firstWhere((window) {
        final duration = window.duration;
        return duration == null || !time.isBefore(until.subtract(duration));
      });
}

/// What a report would hold for the chosen window.
@immutable
final class BugReportContents {
  const BugReportContents({
    this.logs = const [],
    this.source = const [],
    this.steps = const [],
    this.requests = 0,
    this.errors = 0,
    this.from,
    this.frames = const [],
    this.replayDuration = Duration.zero,
  });

  /// Collects what happened in the [window] before [until]. The newest of
  /// [frames] fill the room that [markedFrames] leave.
  factory BugReportContents.collect({
    required List<ISpectLogData> source,
    required DateTime until,
    required BugReportWindow window,
    required bool Function(ISpectLogData log) isLeftOut,
    List<ISpectReplayFrame> frames = const [],
    List<ISpectReplayFrame> markedFrames = const [],
  }) {
    final duration = window.duration;
    final from = duration == null ? null : until.subtract(duration);
    bool isInWindow(DateTime time) => from == null || !time.isBefore(from);

    final logs = [
      for (final log in source)
        if (isInWindow(log.time) && !isLeftOut(log)) log,
    ];
    final steps = SessionSteps.of(logs);
    final framesInWindow = [
      for (final frame in _merged(frames, markedFrames))
        if (isInWindow(frame.time)) frame,
    ];
    return BugReportContents(
      frames: List.unmodifiable(framesInWindow),
      replayDuration: _durationOf(framesInWindow),
      logs: List.unmodifiable(logs),
      source: source,
      steps: List.unmodifiable(
        steps.length <= _maxSteps
            ? steps
            : steps.sublist(steps.length - _maxSteps),
      ),
      requests: NetworkTransactionService()
          .getGroupedEntries(logs, 0)
          .transactions
          .length,
      errors: logs.where((log) => log.isError).length,
      from: from,
    );
  }

  static const _maxSteps = 200;

  final List<ISpectLogData> logs;

  /// The logs of the whole launch that [logs] were taken from.
  final List<ISpectLogData> source;
  final List<SessionStep> steps;
  final int requests;
  final int errors;
  final DateTime? from;
  final List<ISpectReplayFrame> frames;

  /// The time between the earliest and the latest of [frames].
  final Duration replayDuration;

  static List<ISpectReplayFrame> _merged(
    List<ISpectReplayFrame> frames,
    List<ISpectReplayFrame> marked,
  ) {
    if (marked.isEmpty) return frames;
    final excess = frames.length + marked.length - ISpectBugReport.maxFrames;
    return [
      ...marked,
      ...frames.skip(math.max(0, excess)),
    ].sortedBy((frame) => frame.time);
  }

  static Duration _durationOf(List<ISpectReplayFrame> frames) {
    if (frames.isEmpty) return Duration.zero;
    var first = frames.first.time;
    var last = first;
    for (final frame in frames) {
      if (frame.time.isBefore(first)) first = frame.time;
      if (frame.time.isAfter(last)) last = frame.time;
    }
    return last.difference(first);
  }
}
