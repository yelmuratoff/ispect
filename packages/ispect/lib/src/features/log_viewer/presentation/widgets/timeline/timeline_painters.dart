import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:ispect/src/common/services/network_timeline_service.dart';
import 'package:material_ui/material_ui.dart';

/// Smallest width of a request bar.
const timelineMinBarWidth = 3.0;

/// Left edge and width of the bar that spans [from] to [to] on [trackWidth].
({double left, double width}) timelineBarBounds(
  double from,
  double to,
  double trackWidth,
) {
  final width = math.min(
    trackWidth,
    math.max(timelineMinBarWidth, (to - from) * trackWidth),
  );
  return (
    left: (from * trackWidth).clamp(0, math.max(0, trackWidth - width)),
    width: width,
  );
}

void _paintGaps(Canvas canvas, Size size, List<TimelineGap> gaps, Color color) {
  final width = size.width;
  final paint = Paint()..color = color;
  for (final gap in gaps) {
    canvas.drawRect(
      Rect.fromLTRB(gap.from * width, 0, gap.to * width, size.height),
      paint,
    );
  }
}

/// Draws one request: solid when it ended, dashed while pending, with a break
/// mark when cut.
class TimelineBarPainter extends CustomPainter {
  const TimelineBarPainter({
    required this.request,
    required this.gaps,
    required this.color,
    required this.gapColor,
    required this.breakColor,
    required this.barHeight,
  });

  final TimelineRequest request;
  final List<TimelineGap> gaps;
  final Color color;
  final Color gapColor;
  final Color breakColor;
  final double barHeight;

  static const _radius = Radius.circular(3);
  static const _dash = 4.0;
  static const _space = 3.0;

  @override
  void paint(Canvas canvas, Size size) {
    _paintGaps(canvas, size, gaps, gapColor);
    final bounds = timelineBarBounds(request.from, request.to, size.width);
    final bar = Rect.fromLTWH(
      bounds.left,
      (size.height - barHeight) / 2,
      bounds.width,
      barHeight,
    );
    final fill = Paint()..color = color;
    switch (request.status) {
      case TimelineStatus.success || TimelineStatus.error:
        canvas.drawRRect(RRect.fromRectAndRadius(bar, _radius), fill);
      case TimelineStatus.pending:
        for (var x = bar.left; x < bar.right; x += _dash + _space) {
          canvas.drawRect(
            Rect.fromLTRB(
              x,
              bar.top,
              math.min(x + _dash, bar.right),
              bar.bottom,
            ),
            fill,
          );
        }
    }
    if (request.isCut) {
      final stroke = Paint()
        ..color = breakColor
        ..strokeWidth = 2;
      for (final offset in const [8.0, 4.0]) {
        final x = math.max(bar.left, bar.right - offset);
        canvas.drawLine(
          Offset(x - 2, bar.bottom + 2),
          Offset(x + 2, bar.top - 2),
          stroke,
        );
      }
    }
  }

  @override
  bool shouldRepaint(TimelineBarPainter oldDelegate) =>
      request != oldDelegate.request ||
      gaps != oldDelegate.gaps ||
      color != oldDelegate.color ||
      gapColor != oldDelegate.gapColor ||
      breakColor != oldDelegate.breakColor ||
      barHeight != oldDelegate.barHeight;
}

/// Draws the frames or queries of one lane; a failed one is a taller cross.
class TimelineLanePainter extends CustomPainter {
  const TimelineLanePainter({
    required this.marks,
    required this.gaps,
    required this.color,
    required this.errorColor,
    required this.gapColor,
  });

  final List<TimelineMark> marks;
  final List<TimelineGap> gaps;
  final Color color;
  final Color errorColor;
  final Color gapColor;

  @override
  void paint(Canvas canvas, Size size) {
    _paintGaps(canvas, size, gaps, gapColor);
    final width = size.width;
    final mark = Paint()..color = color;
    final error = Paint()
      ..color = errorColor
      ..strokeWidth = 2;
    for (final entry in marks) {
      final x = entry.at * width;
      if (entry.isError) {
        canvas
          ..drawLine(Offset(x - 4, 0), Offset(x + 4, size.height), error)
          ..drawLine(Offset(x + 4, 0), Offset(x - 4, size.height), error);
      } else {
        canvas.drawRect(Rect.fromLTWH(x - 1, 2, 2, size.height - 4), mark);
      }
    }
  }

  @override
  bool shouldRepaint(TimelineLanePainter oldDelegate) =>
      marks != oldDelegate.marks ||
      gaps != oldDelegate.gaps ||
      color != oldDelegate.color ||
      errorColor != oldDelegate.errorColor ||
      gapColor != oldDelegate.gapColor;
}

/// Draws the time axis: where it starts and ends, and the time at which it goes
/// on after each collapsed gap, where that fits.
class TimelineAxisPainter extends CustomPainter {
  const TimelineAxisPainter({
    required this.gaps,
    required this.startLabel,
    required this.resumeLabels,
    required this.endLabel,
    required this.textStyle,
    required this.textScaler,
    required this.lineColor,
    required this.gapColor,
  });

  final List<TimelineGap> gaps;
  final String startLabel;

  /// The time at the end of each of [gaps].
  final List<String> resumeLabels;
  final String endLabel;
  final TextStyle textStyle;
  final TextScaler textScaler;
  final Color lineColor;
  final Color gapColor;

  static const _labelSpace = 8.0;

  @override
  void paint(Canvas canvas, Size size) {
    _paintGaps(canvas, size, gaps, gapColor);
    final width = size.width;
    final line = Paint()..color = lineColor;
    canvas.drawLine(
      Offset(0, size.height - 1),
      Offset(width, size.height - 1),
      line,
    );

    TextPainter label(String text) => TextPainter(
      text: TextSpan(text: text, style: textStyle),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout();

    final start = label(startLabel)..paint(canvas, Offset.zero);
    final end = label(endLabel);
    final endLeft = width - end.width;
    if (endLeft >= start.width + _labelSpace) {
      end.paint(canvas, Offset(endLeft, 0));
    }
    var taken = start.width + _labelSpace;
    for (final (index, gap) in gaps.indexed) {
      final left = gap.to * width + 2;
      final painter = label(resumeLabels[index]);
      if (left >= taken && left + painter.width + _labelSpace <= endLeft) {
        painter.paint(canvas, Offset(left, 0));
        taken = left + painter.width + _labelSpace;
      }
      painter.dispose();

      final center = (gap.from + gap.to) / 2 * width;
      final isFree = center - 5 >= start.width && center + 5 <= endLeft;
      if (isFree && (gap.to - gap.from) * width >= 12) {
        for (final offset in const [-4.0, 0.0, 4.0]) {
          canvas.drawCircle(
            Offset(center + offset, size.height / 2),
            1.2,
            line,
          );
        }
      }
    }
    start.dispose();
    end.dispose();
  }

  @override
  bool shouldRepaint(TimelineAxisPainter oldDelegate) =>
      gaps != oldDelegate.gaps ||
      startLabel != oldDelegate.startLabel ||
      !listEquals(resumeLabels, oldDelegate.resumeLabels) ||
      endLabel != oldDelegate.endLabel ||
      textStyle != oldDelegate.textStyle ||
      textScaler != oldDelegate.textScaler ||
      lineColor != oldDelegate.lineColor ||
      gapColor != oldDelegate.gapColor;
}
