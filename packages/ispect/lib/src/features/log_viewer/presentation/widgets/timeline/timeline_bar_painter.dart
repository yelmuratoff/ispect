import 'dart:math' as math;

import 'package:ispect/src/common/services/network_timeline_service.dart';
import 'package:material_ui/material_ui.dart';

/// Smallest width of a bar.
const timelineMinBarWidth = 6.0;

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

/// Draws one bar on a thin line that stands for the whole scale.
///
/// A bar whose end is not known or not shown fades out.
class TimelineBarPainter extends CustomPainter {
  const TimelineBarPainter({
    required this.bar,
    required this.color,
    required this.trackColor,
    required this.barHeight,
    required this.textDirection,
    this.isPending = false,
  });

  final TimelineBar bar;
  final Color color;
  final Color trackColor;
  final double barHeight;
  final TextDirection textDirection;
  final bool isPending;

  static const _trackHeight = 1.0;
  static const _fadedOpacity = 0.15;

  @override
  void paint(Canvas canvas, Size size) {
    if (textDirection == TextDirection.rtl) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    canvas.drawRect(
      Rect.fromLTWH(
        0,
        (size.height - _trackHeight) / 2,
        size.width,
        _trackHeight,
      ),
      Paint()..color = trackColor,
    );
    final bounds = timelineBarBounds(bar, size.width);
    final rect = Rect.fromLTWH(
      bounds.left,
      (size.height - barHeight) / 2,
      bounds.width,
      barHeight,
    );
    final fill = Paint()..color = color;
    if (isPending || bar.isCut) {
      fill.shader = LinearGradient(
        colors: [
          color,
          color,
          color.withValues(alpha: color.a * _fadedOpacity),
        ],
        stops: const [0, 0.4, 1],
      ).createShader(rect);
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(barHeight / 2)),
      fill,
    );
  }

  @override
  bool shouldRepaint(TimelineBarPainter oldDelegate) =>
      bar != oldDelegate.bar ||
      color != oldDelegate.color ||
      trackColor != oldDelegate.trackColor ||
      barHeight != oldDelegate.barHeight ||
      textDirection != oldDelegate.textDirection ||
      isPending != oldDelegate.isPending;
}
