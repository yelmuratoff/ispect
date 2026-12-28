import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:ispect/src/features/screen_capture/ispect_mask.dart';
import 'package:ispect/src/features/screen_capture/masking/masking_canvas.dart';

/// Records [root] with its content masked, without touching the live layers.
///
/// Throws when the tree cannot be painted; there is no partial picture then.
/// The caller disposes the returned picture.
ui.Picture recordMasked(RenderBox root, {required double pixelRatio}) {
  final recorder = ui.PictureRecorder();
  final target = ui.Canvas(recorder)..scale(pixelRatio);
  try {
    MaskingPaintingContext(MaskingCanvas(target), root).paintRoot();
  } catch (_) {
    recorder.endRecording().dispose();
    rethrow;
  }
  return recorder.endRecording();
}

bool _isHidden(RenderObject node) => switch (node) {
  RenderISpectMask(:final masked) => masked,
  RenderEditable() ||
  PlatformViewRenderBox() ||
  TextureBox() ||
  RenderUiKitView() ||
  RenderAppKitView() => true,
  _ => false,
};

final class MaskingPaintingContext extends PaintingContext {
  MaskingPaintingContext(this._canvas, this._root)
    : _base = _canvas.getTransform(),
      super(OffsetLayer(), Offset.zero & _root.size);

  final MaskingCanvas _canvas;
  final RenderBox _root;
  final Float64List _base;

  void paintRoot() => _paintNode(_root, Offset.zero);

  @override
  Canvas get canvas => _canvas;

  void _paintNode(RenderObject node, Offset offset) {
    if (_isHidden(node)) {
      _canvas.blockRect(nodeBounds(node, offset));
      return;
    }
    _canvas.paintNode(
      node,
      offset,
      () => node.paint(this, offset),
      reveals: node is RenderISpectMask && !node.masked,
    );
  }

  @override
  void paintChild(RenderObject child, Offset offset) {
    if (_isHidden(child) || !child.isRepaintBoundary) {
      _paintNode(child, offset);
      return;
    }
    _canvas.flush();
    // ignore: invalid_use_of_protected_member
    final layer = child.updateCompositedLayer(oldLayer: null);
    _scoped((target) {
      target.translate(offset.dx, offset.dy);
      if (layer is OpacityLayer) {
        target.saveLayer(
          null,
          Paint()..color = Color.fromARGB(layer.alpha ?? 255, 0, 0, 0),
        );
      } else if (layer is ImageFilterLayer) {
        target.saveLayer(null, Paint()..imageFilter = layer.imageFilter);
      } else if (layer is TransformLayer) {
        if (layer.transform case final transform?) {
          target.transform(transform.storage);
        }
      }
    }, () => _paintNode(child, Offset.zero));
  }

  void _scoped(void Function(Canvas target) open, VoidCallback paint) {
    _canvas.flushPending();
    final target = _canvas.target;
    final saveCount = target.getSaveCount();
    open(target..save());
    paint();
    _canvas.flushPending();
    target.restoreToCount(saveCount);
  }

  void _clipped(
    Clip behavior,
    void Function(Canvas target) clip,
    VoidCallback paint,
  ) {
    if (behavior == Clip.none) {
      paint();
      return;
    }
    _canvas.countClip();
    _scoped(clip, paint);
  }

  @override
  void stopRecordingIfNeeded() => super.stopRecordingIfNeeded();

  @override
  void setIsComplexHint() {}

  @override
  void setWillChangeHint() {}

  @override
  VoidCallback addCompositionCallback(CompositionCallback callback) => () {};

  @override
  void addLayer(Layer layer) => _canvas.blockNode();

  @override
  void pushLayer(
    ContainerLayer childLayer,
    PaintingContextCallback painter,
    Offset offset, {
    Rect? childPaintBounds,
  }) {
    void paint() => painter(this, offset);
    switch (childLayer) {
      case FollowerLayer():
        if (childLayer.link.leader == null &&
            !(childLayer.showWhenUnlinked ?? true)) {
          return;
        }
        _scoped((target) {
          final inverse = Matrix4.fromFloat64List(target.getTransform())
            ..invert();
          final live = Matrix4.fromFloat64List(Float64List.fromList(_base))
            ..multiply(_canvas.node.getTransformTo(_root))
            ..multiply(childLayer.getLastTransform() ?? Matrix4.identity());
          target.transform((inverse..multiply(live)).storage);
        }, paint);
      case LeaderLayer():
        _scoped(
          (target) =>
              target.translate(childLayer.offset.dx, childLayer.offset.dy),
          paint,
        );
      case OpacityLayer():
        _scoped(
          (target) => target
            ..translate(childLayer.offset.dx, childLayer.offset.dy)
            ..saveLayer(
              null,
              Paint()..color = Color.fromARGB(childLayer.alpha ?? 255, 0, 0, 0),
            ),
          paint,
        );
      case TransformLayer():
        _scoped((target) {
          target.translate(childLayer.offset.dx, childLayer.offset.dy);
          if (childLayer.transform case final transform?) {
            target.transform(transform.storage);
          }
        }, paint);
      case ClipRectLayer():
        _clipped(
          Clip.hardEdge,
          (target) => target.clipRect(childLayer.clipRect!),
          paint,
        );
      case OffsetLayer():
        _scoped(
          (target) =>
              target.translate(childLayer.offset.dx, childLayer.offset.dy),
          paint,
        );
      default:
        paint();
    }
  }

  @override
  ClipRectLayer? pushClipRect(
    bool needsCompositing,
    Offset offset,
    Rect clipRect,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.hardEdge,
    ClipRectLayer? oldLayer,
  }) {
    _clipped(
      clipBehavior,
      (target) => target.clipRect(clipRect.shift(offset)),
      () => painter(this, offset),
    );
    return oldLayer;
  }

  @override
  ClipRRectLayer? pushClipRRect(
    bool needsCompositing,
    Offset offset,
    Rect bounds,
    RRect clipRRect,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.antiAlias,
    ClipRRectLayer? oldLayer,
  }) {
    _clipped(
      clipBehavior,
      (target) => target.clipRRect(clipRRect.shift(offset)),
      () => painter(this, offset),
    );
    return oldLayer;
  }

  @override
  ClipRSuperellipseLayer? pushClipRSuperellipse(
    bool needsCompositing,
    Offset offset,
    Rect bounds,
    RSuperellipse clipRSuperellipse,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.antiAlias,
    ClipRSuperellipseLayer? oldLayer,
  }) {
    _clipped(
      clipBehavior,
      (target) => target.clipRSuperellipse(clipRSuperellipse.shift(offset)),
      () => painter(this, offset),
    );
    return oldLayer;
  }

  @override
  ClipPathLayer? pushClipPath(
    bool needsCompositing,
    Offset offset,
    Rect bounds,
    Path clipPath,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.antiAlias,
    ClipPathLayer? oldLayer,
  }) {
    final node = _canvas.node;
    final isExact =
        _canvas.revealsContent ||
        (node is RenderClipPath &&
            node.runtimeType == RenderClipPath &&
            isTrustedClipper(node.clipper));
    final path = clipPath.shift(offset);
    _clipped(clipBehavior, (target) {
      if (isExact) {
        target.clipPath(path);
      } else {
        target.clipRect(path.getBounds());
      }
    }, () => painter(this, offset));
    return oldLayer;
  }

  @override
  ColorFilterLayer pushColorFilter(
    Offset offset,
    ColorFilter colorFilter,
    PaintingContextCallback painter, {
    ColorFilterLayer? oldLayer,
  }) {
    _scoped(
      (target) => target.saveLayer(null, Paint()..colorFilter = colorFilter),
      () => painter(this, offset),
    );
    return oldLayer ?? ColorFilterLayer();
  }

  @override
  TransformLayer? pushTransform(
    bool needsCompositing,
    Offset offset,
    Matrix4 transform,
    PaintingContextCallback painter, {
    TransformLayer? oldLayer,
  }) {
    final effective = Matrix4.translationValues(offset.dx, offset.dy, 0)
      ..multiply(transform)
      ..translateByDouble(-offset.dx, -offset.dy, 0, 1);
    _scoped(
      (target) => target.transform(effective.storage),
      () => painter(this, offset),
    );
    return oldLayer;
  }

  @override
  OpacityLayer pushOpacity(
    Offset offset,
    int alpha,
    PaintingContextCallback painter, {
    OpacityLayer? oldLayer,
  }) {
    _scoped(
      (target) => target
        ..translate(offset.dx, offset.dy)
        ..saveLayer(null, Paint()..color = Color.fromARGB(alpha, 0, 0, 0)),
      () => painter(this, Offset.zero),
    );
    return oldLayer ?? OpacityLayer();
  }
}
