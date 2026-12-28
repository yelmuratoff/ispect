import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:ispect/src/common/services/network_timeline_service.dart';
import 'package:material_ui/material_ui.dart';

/// Width kept free to the right of every track for the error icon.
const timelineIconSlot = 16.0;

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
  final width = math.max(0, size.width - timelineIconSlot);
  final paint = Paint()..color = color;
  for (final gap in gaps) {
    canvas.drawRect(
      Rect.fromLTRB(gap.from * width, 0, gap.to * width, size.height),
      paint,
    );
  }
}

/// Draws one request: solid when it succeeded, notched when it failed, dashed
/// while pending, with a break mark when cut.
class TimelineBarPainter extends CustomPainter {
  const TimelineBarPainter({
    required this.request,
    required this.gaps,
    required this.color,
    required this.gapColor,
    required this.breakColor,
  });

  final TimelineRequest request;
  final List<TimelineGap> gaps;
  final Color color;
  final Color gapColor;
  final Color breakColor;

  static const _dash = 4.0;
  static const _space = 3.0;

  @override
  void paint(Canvas canvas, Size size) {
    _paintGaps(canvas, size, gaps, gapColor);
    final bounds = timelineBarBounds(
      request.from,
      request.to,
      math.max(0, size.width - timelineIconSlot),
    );
    final bar = Rect.fromLTWH(bounds.left, 2, bounds.width, size.height - 4);
    final fill = Paint()..color = color;
    switch (request.status) {
      case TimelineStatus.success:
        canvas.drawRect(bar, fill);
      case TimelineStatus.error:
        final notch = math.min(bar.height / 2, bar.width / 2);
        canvas.drawPath(
          Path()
            ..moveTo(bar.left, bar.top)
            ..lineTo(bar.right, bar.top)
            ..lineTo(bar.right - notch, bar.center.dy)
            ..lineTo(bar.right, bar.bottom)
            ..lineTo(bar.left, bar.bottom)
            ..close(),
          fill,
        );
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
        canvas.drawLine(Offset(x - 2, size.height), Offset(x + 2, 0), stroke);
      }
    }
  }

  @override
  bool shouldRepaint(TimelineBarPainter oldDelegate) =>
      request != oldDelegate.request ||
      gaps != oldDelegate.gaps ||
      color != oldDelegate.color ||
      gapColor != oldDelegate.gapColor ||
      breakColor != oldDelegate.breakColor;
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
    final width = math.max(0, size.width - timelineIconSlot);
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

/// Draws the time axis with the length of each idle gap that fits.
class TimelineAxisPainter extends CustomPainter {
  const TimelineAxisPainter({
    required this.gaps,
    required this.gapLabels,
    required this.endLabel,
    required this.textStyle,
    required this.textScaler,
    required this.lineColor,
    required this.gapColor,
  });

  final List<TimelineGap> gaps;
  final List<String> gapLabels;
  final String endLabel;
  final TextStyle textStyle;
  final TextScaler textScaler;
  final Color lineColor;
  final Color gapColor;

  @override
  void paint(Canvas canvas, Size size) {
    _paintGaps(canvas, size, gaps, gapColor);
    final width = math.max<double>(0, size.width - timelineIconSlot);
    canvas.drawLine(
      Offset(0, size.height - 1),
      Offset(width, size.height - 1),
      Paint()..color = lineColor,
    );

    TextPainter label(String text) => TextPainter(
      text: TextSpan(text: text, style: textStyle),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout();

    final start = label('0ms')..paint(canvas, Offset.zero);
    final end = label(endLabel);
    final endLeft = math.max<double>(0, width - end.width);
    end.paint(canvas, Offset(endLeft, 0));
    var taken = start.width + 4;
    for (final (index, gap) in gaps.indexed) {
      final painter = label(gapLabels[index]);
      final left = (gap.from + gap.to) / 2 * width - painter.width / 2;
      if (left >= taken && left + painter.width + 4 <= endLeft) {
        painter.paint(canvas, Offset(left, 0));
        taken = left + painter.width + 4;
      }
      painter.dispose();
    }
    start.dispose();
    end.dispose();
  }

  @override
  bool shouldRepaint(TimelineAxisPainter oldDelegate) =>
      gaps != oldDelegate.gaps ||
      !listEquals(gapLabels, oldDelegate.gapLabels) ||
      endLabel != oldDelegate.endLabel ||
      textStyle != oldDelegate.textStyle ||
      textScaler != oldDelegate.textScaler ||
      lineColor != oldDelegate.lineColor ||
      gapColor != oldDelegate.gapColor;
}
