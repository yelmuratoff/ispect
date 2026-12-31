import "package:flutter/rendering.dart";
import "package:flutter/widgets.dart";

import "extent_manager.dart";
import "header_anchor.dart";
import "item_position.dart";
import "layout_pass.dart";
import "render_object.dart";
import "super_sliver_list.dart";

abstract class MeasuringRenderSliverBoxChildManager
    extends RenderSliverBoxChildManager {
  double measureExtentForItem(int index, SliverConstraints constraints);

  /// Measures multiple items within a single build scope.
  ///
  /// [callback] receives a `measure` function that can be invoked repeatedly
  /// to measure the extent of individual items. This amortizes the cost of
  /// entering [BuildOwner.buildScope] across all measured items instead of
  /// paying it once per item.
  void measureExtentsBatch(
    SliverConstraints constraints,
    void Function(double Function(int index) measure) callback,
  );

  ExtentManager get extentManager;
}

class SuperSliverMultiBoxAdaptorElement extends SliverMultiBoxAdaptorElement
    implements MeasuringRenderSliverBoxChildManager, ExtentManagerDelegate {
  SuperSliverMultiBoxAdaptorElement(
    SuperSliverList widget, {
    required super.replaceMovedChildren,
  }) : super(widget) {
    _extentManager = ExtentManager(delegate: this);
    _currentController = widget.listController;
    _currentController?.setDelegate(_extentManager);
  }

  @override
  RenderSuperSliverList get renderObject =>
      super.renderObject as RenderSuperSliverList;

  @override
  void onMarkNeedsLayout() {
    renderObject.markNeedsLayout();
  }

  @override
  HeaderAnchorHandle? preserveHeader(RenderBox header) =>
      renderObject.preserveHeader(header);

  // The list controller is attached before the render object exists.
  bool _hasRenderObject = false;

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    _hasRenderObject = true;
  }

  @override
  Future<void> jumpToIndex(
    int index,
    double alignment,
    double offset, {
    TargetRectResolver? targetRectResolver,
  }) {
    if (!_hasRenderObject) {
      return Future<void>.value();
    }
    return renderObject.jumpToIndex(
      index,
      alignment,
      offset,
      targetRectResolver: targetRectResolver,
    );
  }

  @override
  double? pixelsForIndex(
    int index,
    double alignment,
    double offset, {
    TargetRectResolver? targetRectResolver,
  }) => _hasRenderObject
      ? renderObject.pixelsForIndex(
          index,
          alignment,
          offset,
          targetRectResolver: targetRectResolver,
        )
      : null;

  @override
  int? indexForScrollOffset(double pixels) =>
      _hasRenderObject ? renderObject.indexForScrollOffset(pixels) : null;

  @override
  ListAnchor? get currentAnchor =>
      _hasRenderObject ? renderObject.currentAnchor : null;

  @override
  List<ItemPosition>? computeItemPositions() =>
      _hasRenderObject ? renderObject.computeItemPositions() : null;

  @override
  void requestItemPositions() {
    if (_hasRenderObject) {
      renderObject.requestItemPositions();
    }
  }

  @override
  void reserveOverscrollSpace(
    int index,
    double alignment,
    double offset, {
    TargetRectResolver? targetRectResolver,
  }) {
    if (_hasRenderObject) {
      renderObject.reserveOverscrollSpace(
        index,
        alignment,
        offset,
        targetRectResolver: targetRectResolver,
      );
    }
  }

  @override
  set holdOverscrollSpace(bool value) {
    if (_hasRenderObject) {
      renderObject.holdOverscrollSpace = value;
    }
  }

  @override
  ({double leading, double trailing}) get overscrollSpace => _hasRenderObject
      ? renderObject.overscrollSpace
      : (leading: 0.0, trailing: 0.0);

  @override
  bool get hasPendingTarget =>
      _hasRenderObject && renderObject.hasPendingTarget;

  @override
  ScrollPosition? get scrollPosition {
    if (!_hasRenderObject) {
      return null;
    }
    final offset = renderObject.getViewport()?.offset;
    return offset is ScrollPosition ? offset : null;
  }

  @override
  double estimateExtentForItem(int? index) {
    return renderObject.estimateExtentForItem(index);
  }

  @override
  double getOffsetToReveal(
    int index,
    double alignment, {
    required bool estimationOnly,
    Rect? rect,
  }) {
    return renderObject.getOffsetToReveal(
      index,
      alignment,
      estimationOnly: estimationOnly,
      rect: rect,
    );
  }

  ListController? _currentController;

  @override
  void update(covariant SuperSliverList newWidget) {
    final childCountBefore = childCount;
    final visibleItems = newWidget.keepVisibleItem
        ? _visibleItems()
        : const <({Key key, int index, double offset})>[];
    super.update(newWidget);
    _keepInPlace(visibleItems, newWidget.delegate);
    if (childCountBefore != childCount) {
      renderObject.markNeedsLayout();
    }
    if (_currentController != newWidget.listController) {
      _currentController?.unsetDelegate(_extentManager);
      _currentController = newWidget.listController;
      _currentController?.setDelegate(_extentManager);
    }
  }

  /// Keyed items on screen with their offset in the viewport, the preferred
  /// one to keep first. Empty when nothing should be kept in place.
  List<({Key key, int index, double offset})> _visibleItems() {
    final controller = _currentController;
    if (_extentManager.stickTarget != null ||
        (controller != null &&
            (controller.isAnimatingToItem ||
                controller.hasActiveHeaderAnchor))) {
      return const [];
    }
    final offsets = renderObject.visibleItemOffsets();
    if (offsets.isEmpty) return const [];
    final keys = <int, Key?>{};
    visitChildren((child) => keys[child.slot! as int] = child.widget.key);
    return [
      for (final MapEntry(key: index, value: offset) in offsets.entries)
        if (keys[index] case final key?)
          (key: key, index: index, offset: offset),
    ];
  }

  void _keepInPlace(
    List<({Key key, int index, double offset})> visibleItems,
    SliverChildDelegate delegate,
  ) {
    for (final item in visibleItems) {
      final index = delegate.findIndexByKey(item.key);
      if (index == null) continue;
      if (index != item.index) renderObject.keepItemAt(index, item.offset);
      return;
    }
  }

  @override
  void activate() {
    super.activate();
    final currentWidget = widget as SuperSliverList;
    _currentController = currentWidget.listController;
    _currentController?.setDelegate(_extentManager);
  }

  @override
  void deactivate() {
    super.deactivate();
    _currentController?.unsetDelegate(_extentManager);
    _currentController = null;
  }

  @override
  void unmount() {
    _hasRenderObject = false;
    _currentController?.unsetDelegate(_extentManager);
    _currentController = null;
    _extentManager.dispose();
    super.unmount();
  }

  @override
  double measureExtentForItem(int index, SliverConstraints constraints) {
    final liveChild = _liveChildAt(index);
    if (liveChild != null) {
      return _layoutAndMeasure(liveChild, constraints);
    }
    _createTemporaryChild(index);
    return _measureAndRemoveTemporaryChild(constraints);
  }

  @override
  void measureExtentsBatch(
    SliverConstraints constraints,
    void Function(double Function(int index) measure) callback,
  ) {
    // Single build scope for the entire batch; entering the build scope once
    // per measured item is a significant part of the per-item cost.
    owner!.buildScope(this, () {
      callback((index) {
        final liveChild = _liveChildAt(index);
        if (liveChild != null) {
          return _layoutAndMeasure(liveChild, constraints);
        }
        _createTemporaryChildInScope(index);
        return _measureAndRemoveTemporaryChild(constraints);
      });
    });
  }

  double _measureAndRemoveTemporaryChild(SliverConstraints constraints) {
    final extent = _layoutAndMeasure(
      _tempRenderObject! as RenderBox,
      constraints,
    );
    removeTempElement();
    return extent;
  }

  double _layoutAndMeasure(RenderBox child, SliverConstraints constraints) {
    child.layout(constraints.asBoxConstraints(), parentUsesSize: true);
    return constraints.axis == Axis.vertical
        ? child.size.height
        : child.size.width;
  }

  /// Measuring a second copy of a live child would take its [GlobalKey]s.
  RenderBox? _liveChildAt(int index) {
    RenderBox? result;
    renderObject.visitChildren((child) {
      if (result == null && renderObject.indexOf(child as RenderBox) == index) {
        result = child;
      }
    });
    return result;
  }

  late final ExtentManager _extentManager;

  @override
  ExtentManager get extentManager => _extentManager;

  int? _tempSlot;
  Element? _tempElement;
  RenderObject? _tempRenderObject;

  void _createTemporaryChild(int index) {
    owner!.buildScope(this, () {
      _createTemporaryChildInScope(index);
    });
  }

  void _createTemporaryChildInScope(int index) {
    assert(_tempElement == null);
    assert(_tempRenderObject == null);
    assert(_tempSlot == null);
    final SliverMultiBoxAdaptorWidget adaptorWidget =
        widget as SliverMultiBoxAdaptorWidget;
    _tempSlot = index;
    _tempElement = updateChild(
      null,
      adaptorWidget.delegate.build(this, index),
      index,
    );
    assert(_tempRenderObject != null);
    _tempSlot = null;
  }

  @override
  void insertRenderObjectChild(covariant RenderObject child, int slot) {
    if (_tempSlot == slot) {
      _tempRenderObject = child;
      renderObject.adoptChild(child);
    } else {
      super.insertRenderObjectChild(child, slot);
    }
  }

  @override
  void removeRenderObjectChild(
    covariant RenderObject child,
    covariant int slot,
  ) {
    if (_tempRenderObject == child) {
      // Nothing to do here - most importantly don't call super as it doesn't
      // know about the render object and would throw an assertion.
    } else {
      super.removeRenderObjectChild(child, slot);
    }
  }

  void removeTempElement() {
    assert(_tempElement != null);
    assert(_tempRenderObject != null);

    // ignore: invalid_use_of_protected_member
    renderObject.dropChild(_tempRenderObject!);

    deactivateChild(_tempElement!);
    _tempRenderObject = null;
    _tempElement = null;
  }

  @override
  void didAdoptChild(RenderBox child) {
    if (_tempRenderObject != child) {
      super.didAdoptChild(child);
    }
  }
}
