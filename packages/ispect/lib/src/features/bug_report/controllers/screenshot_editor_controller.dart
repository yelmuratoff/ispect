import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/screen_capture/screen_capture.dart';

/// What a drag does in the screenshot editor.
enum ScreenshotTool { draw, hide }

/// Something drawn over a screenshot, in picture coordinates.
sealed class ScreenshotMark {
  const ScreenshotMark();
}

/// A free line.
final class DrawnLine extends ScreenshotMark {
  DrawnLine(List<Offset> points) : points = List.of(points);

  final List<Offset> points;
}

/// An opaque rectangle that replaces what is under it.
final class HiddenArea extends ScreenshotMark {
  const HiddenArea(this.rect);

  final Rect rect;
}

/// Keeps the marks of a screenshot and writes them into a new picture.
class ScreenshotEditorController extends ChangeNotifier {
  ScreenshotEditorController(this.image);

  static const _tapShare = 10;
  static const _stepShare = 50;
  static const _lineShare = 120;
  static const _minLineWidth = 2.0;
  static const _edgeFactor = 2.0;
  static const _lineColor = Color(0xFFE53935);
  static const _edgeColor = Color(0xFFFFFFFF);
  static const _hiddenColor = Color(0xFF000000);

  final ISpectReportImage image;

  final List<ScreenshotMark> _marks = [];
  ScreenshotTool _tool = ScreenshotTool.draw;
  Offset? _anchor;
  bool _isSaving = false;
  bool _hasFailed = false;
  bool _isDisposed = false;

  Size get size => Size(image.width.toDouble(), image.height.toDouble());

  /// How far one key press or screen reader action moves or resizes an area.
  double get step => math.max(1, size.width / _stepShare);

  ScreenshotTool get tool => _tool;

  set tool(ScreenshotTool value) {
    if (_isSaving || value == _tool) return;
    end();
    _tool = value;
    _notify();
  }

  List<ScreenshotMark> get marks => List.unmodifiable(_marks);

  /// The hidden areas with their places in [marks].
  List<({int index, Rect rect})> get hiddenAreas => [
    for (final (index, mark) in _marks.indexed)
      if (mark case HiddenArea(:final rect)) (index: index, rect: rect),
  ];

  bool get canUndo => !_isSaving && _marks.isNotEmpty;

  bool get isSaving => _isSaving;

  bool get hasFailed => _hasFailed;

  void undo() {
    if (!canUndo) return;
    _anchor = null;
    _marks.removeLast();
    _notify();
  }

  void beginAt(Offset point) {
    if (_isSaving) return;
    end();
    final start = _inside(point);
    _anchor = start;
    _marks.add(switch (_tool) {
      ScreenshotTool.draw => DrawnLine([start]),
      ScreenshotTool.hide => HiddenArea(Rect.fromPoints(start, start)),
    });
    _notify();
  }

  void extendTo(Offset point) {
    final anchor = _anchor;
    if (_isSaving || anchor == null) return;
    final next = _inside(point);
    switch (_marks.last) {
      case DrawnLine(:final points):
        points.add(next);
      case HiddenArea():
        _marks.last = HiddenArea(Rect.fromPoints(anchor, next));
    }
    _notify();
  }

  void end() {
    if (_anchor == null) return;
    _anchor = null;
    if (_marks.lastOrNull case HiddenArea(:final rect) when rect.isEmpty) {
      _marks.removeLast();
      _notify();
    }
  }

  /// Hides a square of a tenth of the width around [point].
  void hideAt(Offset point) {
    if (_isSaving) return;
    end();
    final side = math.min(size.width / _tapShare, size.height);
    _marks.add(
      HiddenArea(
        Rect.fromLTWH(
          (point.dx - side / 2).clamp(0.0, size.width - side),
          (point.dy - side / 2).clamp(0.0, size.height - side),
          side,
          side,
        ),
      ),
    );
    _notify();
  }

  void moveArea(int index, Offset delta) {
    final rect = _areaAt(index);
    if (rect == null) return;
    _marks[index] = HiddenArea(
      Rect.fromLTWH(
        (rect.left + delta.dx).clamp(0.0, size.width - rect.width),
        (rect.top + delta.dy).clamp(0.0, size.height - rect.height),
        rect.width,
        rect.height,
      ),
    );
    _notify();
  }

  void resizeArea(int index, Offset delta) {
    final rect = _areaAt(index);
    if (rect == null) return;
    final minWidth = math.min(step, rect.width);
    final minHeight = math.min(step, rect.height);
    final width = (rect.width + delta.dx).clamp(minWidth, size.width);
    final height = (rect.height + delta.dy).clamp(minHeight, size.height);
    _marks[index] = HiddenArea(
      Rect.fromLTWH(
        math.min(rect.left, size.width - width),
        math.min(rect.top, size.height - height),
        width,
        height,
      ),
    );
    _notify();
  }

  /// Writes the picture with its marks to a new PNG of at most [maxBytes].
  /// Returns null while another call runs and when the picture cannot be written.
  Future<ISpectReportImage?> flatten({required int maxBytes}) async {
    if (!kISpectEnabled || _isSaving) return null;
    end();
    _isSaving = true;
    _hasFailed = false;
    _notify();

    ISpectReportImage? result;
    Image? marked;
    try {
      final source = marked = await _renderMarked();
      result = await ScreenCapture.encode(
        (scale) => _scaled(source, scale),
        maxBytes: maxBytes,
      );
    } on Object catch (error) {
      ISpect.loggerIfInitialized?.warning(
        'Screenshot edit failed: ${error.runtimeType}',
      );
    } finally {
      marked?.dispose();
    }

    _isSaving = false;
    _hasFailed = result == null;
    _notify();
    return result;
  }

  /// Paints [marks] on a canvas in picture coordinates, hidden areas last.
  static void paintMarks(
    Canvas canvas,
    Iterable<ScreenshotMark> marks,
    Size size,
  ) {
    final width = math.max(_minLineWidth, size.width / _lineShare);
    for (final mark in marks) {
      if (mark is! DrawnLine) continue;
      _paintLine(canvas, mark.points, _edgeColor, width * _edgeFactor);
      _paintLine(canvas, mark.points, _lineColor, width);
    }
    final hidden = Paint()
      ..color = _hiddenColor
      ..blendMode = BlendMode.src
      ..isAntiAlias = false;
    for (final mark in marks) {
      if (mark is! HiddenArea) continue;
      final rect = mark.rect;
      canvas.drawRect(
        Rect.fromLTRB(
          rect.left.floorToDouble(),
          rect.top.floorToDouble(),
          rect.right.ceilToDouble(),
          rect.bottom.ceilToDouble(),
        ).intersect(Offset.zero & size),
        hidden,
      );
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  static void _paintLine(
    Canvas canvas,
    List<Offset> points,
    Color color,
    double width,
  ) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    if (points.length == 1) {
      canvas.drawCircle(
        points.single,
        width / 2,
        paint..style = PaintingStyle.fill,
      );
      return;
    }
    canvas.drawPath(Path()..addPolygon(points, false), paint);
  }

  Future<Image> _renderMarked() async {
    final codec = await instantiateImageCodec(image.png);
    try {
      final source = (await codec.getNextFrame()).image;
      try {
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder)
          ..drawImage(source, Offset.zero, Paint());
        paintMarks(canvas, _marks, size);
        final picture = recorder.endRecording();
        try {
          return picture.toImageSync(source.width, source.height);
        } finally {
          picture.dispose();
        }
      } finally {
        source.dispose();
      }
    } finally {
      codec.dispose();
    }
  }

  static Image _scaled(Image source, double scale) {
    if (scale == 1) return source.clone();
    final recorder = PictureRecorder();
    Canvas(recorder)
      ..scale(scale)
      ..drawImage(source, Offset.zero, Paint());
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(
        math.max(1, (source.width * scale).floor()),
        math.max(1, (source.height * scale).floor()),
      );
    } finally {
      picture.dispose();
    }
  }

  Rect? _areaAt(int index) {
    if (_isSaving || index < 0 || index >= _marks.length) return null;
    return switch (_marks[index]) {
      HiddenArea(:final rect) => rect,
      DrawnLine() => null,
    };
  }

  Offset _inside(Offset point) =>
      Offset(point.dx.clamp(0.0, size.width), point.dy.clamp(0.0, size.height));

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }
}
