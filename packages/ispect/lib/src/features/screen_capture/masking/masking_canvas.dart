import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialInkController;

const Color maskColor = Color(0xFF9AA0A6);

const int _shapeLimit = 2;
const int _clipLimit = 2;

const Set<Type> _trustedShapes = <Type>{
  RoundedRectangleBorder,
  RoundedSuperellipseBorder,
  ContinuousRectangleBorder,
  BeveledRectangleBorder,
  StadiumBorder,
  CircleBorder,
  OvalBorder,
};

bool isTrustedClipper(CustomClipper<Path>? clipper) =>
    clipper is ShapeBorderClipper &&
    clipper.runtimeType == ShapeBorderClipper &&
    _trustedShapes.contains(clipper.shape.runtimeType);

Rect nodeBounds(RenderObject node, Offset offset) =>
    node is RenderBox ? offset & node.size : node.paintBounds.shift(offset);

bool _isTrustedDecoration(Decoration? decoration) {
  if (decoration == null) return true;
  if (decoration is BoxDecoration && decoration.runtimeType == BoxDecoration) {
    final border = decoration.border;
    return border == null ||
        border.runtimeType == Border ||
        border.runtimeType == BorderDirectional;
  }
  return decoration is ShapeDecoration &&
      decoration.runtimeType == ShapeDecoration &&
      _trustedShapes.contains(decoration.shape.runtimeType);
}

bool _isTrustedPainter(CustomPainter? painter) =>
    painter == null || painter.runtimeType == ScrollbarPainter;

enum _Trust { none, outline, full }

_Trust _trustOf(RenderObject node) {
  if (node is MaterialInkController) return _Trust.outline;
  return _isTrustedNode(node) ? _Trust.full : _Trust.none;
}

bool _isTrustedNode(RenderObject node) {
  final type = node.runtimeType;
  if (type == RenderPhysicalModel) return true;
  if (node is RenderPhysicalShape && type == RenderPhysicalShape) {
    return isTrustedClipper(node.clipper);
  }
  if (node is RenderDecoratedBox && type == RenderDecoratedBox) {
    return _isTrustedDecoration(node.decoration);
  }
  if (node is RenderDecoratedSliver && type == RenderDecoratedSliver) {
    return _isTrustedDecoration(node.decoration);
  }
  if (node is RenderTable && type == RenderTable) {
    final border = node.border;
    return (border == null || border.runtimeType == TableBorder) &&
        node.rowDecorations.every(_isTrustedDecoration);
  }
  if (node is RenderCustomPaint && type == RenderCustomPaint) {
    return _isTrustedPainter(node.painter) &&
        _isTrustedPainter(node.foregroundPainter);
  }
  return false;
}

bool _isIconText(RenderParagraph paragraph) {
  final text = paragraph.text.toPlainText(includeSemanticsLabels: false);
  return text.isNotEmpty &&
      text.runes.every(
        (rune) => (rune >= 0xE000 && rune <= 0xF8FF) || rune >= 0xF0000,
      );
}

Paint _plainPaint(Paint paint) => Paint()
  ..color = paint.shader == null ? paint.color : maskColor
  ..style = paint.style
  ..strokeWidth = paint.strokeWidth
  ..strokeCap = paint.strokeCap
  ..strokeJoin = paint.strokeJoin
  ..isAntiAlias = paint.isAntiAlias;

Paint _withoutImage(Paint paint) =>
    paint.shader == null || paint.shader is ui.Gradient
    ? paint
    : _plainPaint(paint);

Paint _maskPaint() => Paint()..color = maskColor;

Rect _pointBounds(List<Offset> points, double strokeWidth) {
  var bounds = Rect.fromPoints(points.first, points.first);
  for (final point in points) {
    bounds = bounds.expandToInclude(Rect.fromPoints(point, point));
  }
  return bounds.inflate(strokeWidth / 2 + .5);
}

final class _NodeScope {
  _NodeScope({
    required this.node,
    required this.bounds,
    required this.transform,
    required this.saveCount,
  }) : trust = _trustOf(node);

  final RenderObject node;
  final Rect bounds;
  final Float64List transform;
  final int saveCount;
  final _Trust trust;
  final List<VoidCallback> pending = <VoidCallback>[];
  int shapes = 0;
  int clips = 0;
  bool isBlocked = false;
  Rect? covered;
  Rect? drawnCover;
}

/// A canvas that replaces every operation able to carry content before it
/// reaches [target].
final class MaskingCanvas implements Canvas {
  MaskingCanvas(this.target);

  final Canvas target;

  _NodeScope? _scope;
  bool _revealsContent = false;

  _NodeScope get _current => _scope!;

  RenderObject get node => _current.node;

  bool get revealsContent => _revealsContent;

  bool get _drawsExactly => _revealsContent || _current.trust == _Trust.full;

  bool get _drawsOutlines =>
      !_revealsContent && _current.trust == _Trust.outline;

  bool get _isLimited => !_revealsContent && _current.trust == _Trust.none;

  void countClip({bool isDifference = false}) {
    if (!_isLimited) return;
    final scope = _current;
    scope.clips++;
    if (scope.clips > _clipLimit || isDifference) scope.isBlocked = true;
  }

  void paintNode(
    RenderObject node,
    Offset offset,
    VoidCallback paint, {
    required bool reveals,
  }) {
    flush();
    final parent = _scope;
    final parentReveals = _revealsContent;
    final scope = _NodeScope(
      node: node,
      bounds: nodeBounds(node, offset),
      transform: target.getTransform(),
      saveCount: target.getSaveCount(),
    );
    _scope = scope;
    _revealsContent = parentReveals || reveals;
    paint();
    _finish(scope);
    _scope = parent;
    _revealsContent = parentReveals;
  }

  void flushPending() {
    final scope = _scope;
    if (scope == null) return;
    for (final paint in scope.pending) {
      paint();
    }
    scope.pending.clear();
  }

  void flush() {
    final scope = _scope;
    if (scope == null || scope.isBlocked) return;
    flushPending();
    final covered = scope.covered;
    if (scope.shapes > _shapeLimit &&
        covered != null &&
        covered != scope.drawnCover) {
      _coverDevice(covered);
      scope.drawnCover = covered;
    }
  }

  void blockRect(Rect rect) {
    flush();
    target.drawRect(rect, _maskPaint());
  }

  void blockNode() {
    flush();
    final scope = _current;
    _withTransform(
      scope.transform,
      () => target.drawRect(scope.bounds, _maskPaint()),
    );
  }

  void _finish(_NodeScope scope) {
    if (!scope.isBlocked) {
      flush();
      return;
    }
    target.restoreToCount(scope.saveCount);
    final bounds = MatrixUtils.transformRect(
      Matrix4.fromFloat64List(scope.transform),
      scope.bounds,
    );
    final covered = scope.covered;
    _coverDevice(covered == null ? bounds : bounds.expandToInclude(covered));
  }

  void _coverDevice(Rect rect) =>
      _inDevice(() => target.drawRect(rect, _maskPaint()));

  void _inDevice(VoidCallback paint) {
    final inverse = Matrix4.fromFloat64List(target.getTransform())..invert();
    target
      ..save()
      ..transform(inverse.storage);
    paint();
    target.restore();
  }

  void _withTransform(Float64List transform, VoidCallback paint) =>
      _inDevice(() {
        target.transform(transform);
        paint();
      });

  void _emit(Rect bounds, VoidCallback paint, {int weight = 1}) {
    final scope = _current;
    if (!_isLimited) {
      paint();
      return;
    }
    if (scope.isBlocked) return;
    final device = MatrixUtils.transformRect(
      Matrix4.fromFloat64List(target.getTransform()),
      bounds,
    ).intersect(target.getDestinationClipBounds());
    if (device.width > 0 && device.height > 0) {
      scope.covered = scope.covered?.expandToInclude(device) ?? device;
    }
    scope.shapes += weight;
    if (scope.shapes > _shapeLimit) {
      scope.pending.clear();
      return;
    }
    final transform = target.getTransform();
    scope.pending.add(() => _withTransform(transform, paint));
  }

  void _shape(Rect bounds, Paint paint, void Function(Paint paint) draw) {
    if (_revealsContent) {
      draw(paint);
      return;
    }
    if (paint.color.a == 0 && paint.shader == null) return;
    if (!_isLimited) {
      draw(_withoutImage(paint));
      return;
    }
    final plain = _plainPaint(paint);
    _emit(
      plain.style == PaintingStyle.stroke
          ? bounds.inflate(plain.strokeWidth / 2 + .1)
          : bounds,
      () => draw(plain),
    );
  }

  void _content(Rect bounds) =>
      _emit(bounds, () => target.drawRect(bounds, _maskPaint()));

  void _clip(VoidCallback apply, {bool isDifference = false}) {
    flushPending();
    countClip(isDifference: isDifference);
    if (isDifference && _drawsOutlines) return;
    apply();
  }

  @override
  void drawParagraph(ui.Paragraph paragraph, Offset offset) {
    final node = _current.node;
    if (_revealsContent ||
        (node is RenderParagraph &&
            node.runtimeType == RenderParagraph &&
            _isIconText(node))) {
      flushPending();
      target.drawParagraph(paragraph, offset);
      return;
    }
    if (node is RenderParagraph || node is RenderEditable) {
      blockNode();
      return;
    }
    final width = paragraph.width.isFinite
        ? paragraph.width
        : paragraph.longestLine;
    _content(offset & Size(width, paragraph.height));
  }

  @override
  void drawPicture(ui.Picture picture) {
    if (_revealsContent) {
      target.drawPicture(picture);
      return;
    }
    blockNode();
  }

  @override
  void drawImage(ui.Image image, Offset offset, Paint paint) {
    if (_revealsContent) {
      target.drawImage(image, offset, paint);
      return;
    }
    _image(offset & Size(image.width.toDouble(), image.height.toDouble()));
  }

  @override
  void drawImageRect(ui.Image image, Rect src, Rect dst, Paint paint) {
    if (_revealsContent) {
      target.drawImageRect(image, src, dst, paint);
      return;
    }
    _image(dst);
  }

  @override
  void drawImageNine(ui.Image image, Rect center, Rect dst, Paint paint) {
    if (_revealsContent) {
      target.drawImageNine(image, center, dst, paint);
      return;
    }
    _image(dst);
  }

  void _image(Rect destination) {
    if (_current.node is RenderImage) {
      blockNode();
      return;
    }
    _content(destination);
  }

  @override
  void drawAtlas(
    ui.Image atlas,
    List<ui.RSTransform> transforms,
    List<Rect> rects,
    List<Color>? colors,
    BlendMode? blendMode,
    Rect? cullRect,
    Paint paint,
  ) {
    if (_revealsContent) {
      target.drawAtlas(
        atlas,
        transforms,
        rects,
        colors,
        blendMode,
        cullRect,
        paint,
      );
      return;
    }
    blockNode();
  }

  @override
  void drawRawAtlas(
    ui.Image atlas,
    Float32List rstTransforms,
    Float32List rects,
    Int32List? colors,
    BlendMode? blendMode,
    Rect? cullRect,
    Paint paint,
  ) {
    if (_revealsContent) {
      target.drawRawAtlas(
        atlas,
        rstTransforms,
        rects,
        colors,
        blendMode,
        cullRect,
        paint,
      );
      return;
    }
    blockNode();
  }

  @override
  void drawVertices(ui.Vertices vertices, BlendMode blendMode, Paint paint) {
    if (_revealsContent) {
      target.drawVertices(vertices, blendMode, paint);
      return;
    }
    blockNode();
  }

  @override
  void drawPoints(ui.PointMode pointMode, List<Offset> points, Paint paint) {
    if (_drawsExactly) {
      target.drawPoints(
        pointMode,
        points,
        _revealsContent ? paint : _withoutImage(paint),
      );
      return;
    }
    if (_drawsOutlines || points.isEmpty) return;
    _emit(
      _pointBounds(points, paint.strokeWidth),
      () {},
      weight: _shapeLimit + 1,
    );
  }

  @override
  void drawRawPoints(ui.PointMode pointMode, Float32List points, Paint paint) =>
      drawPoints(pointMode, [
        for (var i = 0; i + 1 < points.length; i += 2)
          Offset(points[i], points[i + 1]),
      ], paint);

  @override
  void drawPath(Path path, Paint paint) {
    final bounds = path.getBounds();
    final exact = _drawsExactly;
    _shape(
      bounds,
      paint,
      (paint) =>
          exact ? target.drawPath(path, paint) : target.drawRect(bounds, paint),
    );
  }

  @override
  void drawRect(Rect rect, Paint paint) =>
      _shape(rect, paint, (paint) => target.drawRect(rect, paint));

  @override
  void drawRRect(RRect rrect, Paint paint) =>
      _shape(rrect.outerRect, paint, (paint) => target.drawRRect(rrect, paint));

  @override
  void drawDRRect(RRect outer, RRect inner, Paint paint) => _shape(
    outer.outerRect,
    paint,
    (paint) => target.drawDRRect(outer, inner, paint),
  );

  @override
  void drawRSuperellipse(ui.RSuperellipse rsuperellipse, Paint paint) => _shape(
    rsuperellipse.outerRect,
    paint,
    (paint) => target.drawRSuperellipse(rsuperellipse, paint),
  );

  @override
  void drawOval(Rect rect, Paint paint) =>
      _shape(rect, paint, (paint) => target.drawOval(rect, paint));

  @override
  void drawCircle(Offset c, double radius, Paint paint) => _shape(
    Rect.fromCircle(center: c, radius: radius),
    paint,
    (paint) => target.drawCircle(c, radius, paint),
  );

  @override
  void drawArc(
    Rect rect,
    double startAngle,
    double sweepAngle,
    bool useCenter,
    Paint paint,
  ) {
    if (_drawsOutlines) return;
    _shape(
      rect,
      paint,
      (paint) => target.drawArc(rect, startAngle, sweepAngle, useCenter, paint),
    );
  }

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) {
    if (_drawsOutlines) return;
    _shape(
      Rect.fromPoints(p1, p2).inflate(paint.strokeWidth / 2 + .1),
      paint,
      (paint) => target.drawLine(p1, p2, paint),
    );
  }

  @override
  void drawPaint(Paint paint) {
    final bounds = target.getLocalClipBounds();
    _shape(bounds, paint, (paint) => target.drawRect(bounds, paint));
  }

  @override
  void drawColor(Color color, BlendMode blendMode) {
    if (_drawsExactly) {
      target.drawColor(color, blendMode);
      return;
    }
    final bounds = target.getLocalClipBounds();
    _shape(
      bounds,
      Paint()..color = color,
      (paint) => target.drawRect(bounds, paint),
    );
  }

  @override
  void drawShadow(
    Path path,
    Color color,
    double elevation,
    bool transparentOccluder,
  ) {
    if (_drawsExactly) {
      target.drawShadow(path, color, elevation, transparentOccluder);
    }
  }

  @override
  void save() => target.save();

  @override
  void saveLayer(Rect? bounds, Paint paint) {
    flushPending();
    target.saveLayer(bounds, _revealsContent ? paint : _withoutImage(paint));
  }

  @override
  void restore() {
    flushPending();
    target.restore();
  }

  @override
  void restoreToCount(int count) {
    flushPending();
    target.restoreToCount(count);
  }

  @override
  int getSaveCount() => target.getSaveCount();

  @override
  void translate(double dx, double dy) => target.translate(dx, dy);

  @override
  void scale(double sx, [double? sy]) => target.scale(sx, sy);

  @override
  void rotate(double radians) => target.rotate(radians);

  @override
  void skew(double sx, double sy) => target.skew(sx, sy);

  @override
  void transform(Float64List matrix4) => target.transform(matrix4);

  @override
  Float64List getTransform() => target.getTransform();

  @override
  void clipRect(
    Rect rect, {
    ui.ClipOp clipOp = ui.ClipOp.intersect,
    bool doAntiAlias = true,
  }) => _clip(
    () => target.clipRect(rect, clipOp: clipOp, doAntiAlias: doAntiAlias),
    isDifference: clipOp == ui.ClipOp.difference,
  );

  @override
  void clipRRect(RRect rrect, {bool doAntiAlias = true}) =>
      _clip(() => target.clipRRect(rrect, doAntiAlias: doAntiAlias));

  @override
  void clipRSuperellipse(
    ui.RSuperellipse rsuperellipse, {
    bool doAntiAlias = true,
  }) => _clip(
    () => target.clipRSuperellipse(rsuperellipse, doAntiAlias: doAntiAlias),
  );

  @override
  void clipPath(Path path, {bool doAntiAlias = true}) => _clip(
    () => _drawsExactly
        ? target.clipPath(path, doAntiAlias: doAntiAlias)
        : target.clipRect(path.getBounds(), doAntiAlias: doAntiAlias),
  );

  @override
  Rect getLocalClipBounds() => target.getLocalClipBounds();

  @override
  Rect getDestinationClipBounds() => target.getDestinationClipBounds();
}
