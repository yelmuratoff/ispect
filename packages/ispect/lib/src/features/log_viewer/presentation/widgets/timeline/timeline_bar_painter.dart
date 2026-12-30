import 'dart:math' as math;

import 'package:ispect/src/common/services/network_timeline_service.dart';
import 'package:material_ui/material_ui.dart';

/// Smallest width of a bar.
const timelineMinBarWidth = 3.0;

/// Left edge and width of [bar] on a track [trackWidth] wide.
({double left, double width}) timelineBarBounds(
  TimelineBar bar,
  double trackWidth,
) {
  final width = math.min(
    trackWidth,
    math.max(timelineMinBarWidth, (bar.to - bar.from) * trackWidth),
  );
  return (
    left: (bar.from * trackWidth).clamp(0, math.max(0, trackWidth - width)),
    width: width,
  );
}

/// Draws one bar: solid, dashed while the end is not known, with a break mark
/// when cut.
class TimelineBarPainter extends CustomPainter {
  const TimelineBarPainter({
    required this.bar,
    required this.color,
    required this.breakColor,
    required this.barHeight,
    required this.textDirection,
    this.isPending = false,
  });

  final TimelineBar bar;
  final Color color;
  final Color breakColor;
  final double barHeight;
  final TextDirection textDirection;
  final bool isPending;

  static const _radius = Radius.circular(3);
  static const _dash = 4.0;
  static const _space = 3.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (textDirection == TextDirection.rtl) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final bounds = timelineBarBounds(bar, size.width);
    final rect = Rect.fromLTWH(
      bounds.left,
      (size.height - barHeight) / 2,
      bounds.width,
      barHeight,
    );
    final fill = Paint()..color = color;
    if (isPending) {
      for (var x = rect.left; x < rect.right; x += _dash + _space) {
        canvas.drawRect(
          Rect.fromLTRB(
            x,
            rect.top,
            math.min(x + _dash, rect.right),
            rect.bottom,
          ),
          fill,
        );
      }
    } else {
      canvas.drawRRect(RRect.fromRectAndRadius(rect, _radius), fill);
    }
    if (bar.isCut) {
      final stroke = Paint()
        ..color = breakColor
        ..strokeWidth = 2;
      for (final offset in const [8.0, 4.0]) {
        final x = math.max(rect.left, rect.right - offset);
        canvas.drawLine(
          Offset(x - 2, rect.bottom + 2),
          Offset(x + 2, rect.top - 2),
          stroke,
        );
      }
    }
  }

  @override
  bool shouldRepaint(TimelineBarPainter oldDelegate) =>
      bar != oldDelegate.bar ||
      color != oldDelegate.color ||
      breakColor != oldDelegate.breakColor ||
      barHeight != oldDelegate.barHeight ||
      textDirection != oldDelegate.textDirection ||
      isPending != oldDelegate.isPending;
}
