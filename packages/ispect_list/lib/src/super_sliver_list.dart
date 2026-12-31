import "dart:async";
import "dart:math" as math;
import "package:flutter/foundation.dart";
import "package:flutter/rendering.dart";
import "package:flutter/widgets.dart";
import "package:logging/logging.dart";
import "animate_to_item.dart";
import "element.dart";
import "estimate_refresh_stats.dart";
import "extent_manager.dart";
import "header_anchor.dart";
import "item_position.dart";
import "layout_budget.dart";
import "render_object.dart";
import "stick_target.dart";
import "target_rect.dart";

export "target_rect.dart";

final _log = Logger("SuperSliverList");

/// Handle for a running animation started by [ListController.animateToItem]
/// or [ListController.scrollToIndex].
///
/// The handle is a [Future] that completes when the animation finished or was
/// canceled. Use [cancel] to stop the animation; resources are disposed
/// either way.
class AnimationHandle implements Future<void> {
  AnimationHandle._(this._animations)
    : _future = Future.wait(_animations.map((a) => a.done));

  final List<PositioningOperation> _animations;
  final Future<void> _future;

  /// Cancels the animation and disposes resources.
  ///
  /// Safe to call multiple times or after the animation has already completed.
  void cancel() {
    for (final animation in _animations) {
      animation.cancel();
    }
  }

  /// Whether any of the animations are still running.
  bool get isAnimating => _animations.any((a) => a.isAnimating);

  @override
  Stream<void> asStream() => _future.asStream();

  @override
  Future<void> catchError(Function onError, {bool Function(Object)? test}) =>
      _future.catchError(onError, test: test);

  @override
  Future<R> then<R>(
    FutureOr<R> Function(void value) onValue, {
    Function? onError,
  }) => _future.then(onValue, onError: onError);

  @override
  Future<void> timeout(
    Duration timeLimit, {
    FutureOr<void> Function()? onTimeout,
  }) => _future.timeout(timeLimit, onTimeout: onTimeout);

  @override
  Future<void> whenComplete(FutureOr<void> Function() action) =>
      _future.whenComplete(action);
}

class _ItemPositionsNotifier extends ChangeNotifier
    implements ValueListenable<List<ItemPosition>>, ItemPositionsSink {
  _ItemPositionsNotifier(this._onFirstListener);

  final VoidCallback _onFirstListener;
  List<ItemPosition> _value = const [];

  @override
  List<ItemPosition> get value => _value;

  @override
  bool get wantsItemPositions => hasListeners;

  @override
  void addListener(VoidCallback listener) {
    final first = !hasListeners;
    super.addListener(listener);
    if (first) {
      _onFirstListener();
    }
  }

  @override
  void updateItemPositions(List<ItemPosition> positions) {
    if (listEquals(positions, _value)) {
      return;
    }
    _value = List.unmodifiable(positions);
    notifyListeners();
  }
}

/// Scrolls to an item with leading edge alignment, then lands exactly.
class _ScrollToIndex implements PositioningOperation {
  _ScrollToIndex({
    required this.controller,
    required this.owner,
    required this.index,
    required this.alignment,
    required this.offset,
    this.targetRectResolver,
  });

  final ListController controller;
  final Object owner;
  final int index;
  final double alignment;
  final double offset;
  final TargetRectResolver? targetRectResolver;
  final _completer = Completer<void>();
  TargetScrollAnimation? _animation;
  Object? _finalCorrectionOwner;

  @override
  Future<void> get done => _completer.future;

  @override
  bool get isAnimating => !_completer.isCompleted;

  bool get _isCurrent => identical(controller._delegate?.revealOwner, owner);

  double? _target() {
    if (!_isCurrent) {
      return null;
    }
    return controller._delegate?.delegate.pixelsForIndex(
      index,
      alignment,
      offset,
      targetRectResolver: targetRectResolver,
    );
  }

  void start(ScrollPosition position, Duration duration, Curve curve) {
    final list = controller._delegate?.delegate;
    // Blank space the target needs must exist before the animation can reach
    // it, and must not shrink while the animation moves through content.
    list?.reserveOverscrollSpace(
      index,
      alignment,
      offset,
      targetRectResolver: targetRectResolver,
    );
    list?.holdOverscrollSpace = true;
    final animation = TargetScrollAnimation.start(
      position: position,
      target: _target,
      duration: duration,
      curve: curve,
    );
    _animation = animation;
    animation.done.then((_) {
      final delegate = controller._delegate;
      // An old animation's future may complete after its replacement has
      // already reserved blank space. It must not release the new owner's
      // hold or schedule an old target's final correction.
      final isCurrent = _isCurrent;
      if (isCurrent) {
        delegate?.delegate.holdOverscrollSpace = false;
      }
      if (animation.reachedTarget && isCurrent && delegate != null) {
        // jumpToIndex starts a *new* reveal. Keep its owner so the original
        // handle can cancel the exact layout correction before it lands.
        final correction = delegate.delegate.jumpToIndex(
          index,
          alignment,
          offset,
          targetRectResolver: targetRectResolver,
        );
        _finalCorrectionOwner = delegate.revealOwner;
        correction.whenComplete(_complete);
      } else {
        _complete();
      }
    });
  }

  @override
  void cancel() {
    if (_completer.isCompleted) return;
    final delegate = controller._delegate;
    final activeOwner = delegate?.revealOwner;
    if (delegate != null &&
        (identical(activeOwner, owner) ||
            (_finalCorrectionOwner != null &&
                identical(activeOwner, _finalCorrectionOwner)))) {
      // Once the ticker finishes, jumpToIndex has a different reveal owner.
      // Cancel whichever stage this handle still owns, but not a replacement.
      delegate.cancelReveal(activeOwner);
      delegate.delegate.holdOverscrollSpace = false;
    }
    final animation = _animation;
    if (animation != null && animation.isAnimating) {
      animation.cancel();
    } else {
      _complete();
    }
  }

  void _complete() {
    if (!_completer.isCompleted) {
      _completer.complete();
    }
    controller._animations.remove(this);
  }
}

/// A non-animated jump returned from scrollToIndex (e.g. zero duration).
/// Cancelling its handle must still revoke a pending reveal and settle done.
class _JumpToIndexOperation implements PositioningOperation {
  _JumpToIndexOperation({
    required Future<void> future,
    required this.delegate,
    required this.owner,
  }) {
    future.then(
      (_) => _complete(),
      onError: (Object error, StackTrace stack) {
        if (!_completer.isCompleted) {
          _completer.completeError(error, stack);
        }
      },
    );
  }

  final ExtentManager? delegate;
  final Object? owner;
  final _completer = Completer<void>();

  @override
  Future<void> get done => _completer.future;

  @override
  bool get isAnimating => false;

  @override
  void cancel() {
    if (_completer.isCompleted) return;
    if (owner != null && identical(delegate?.revealOwner, owner)) {
      delegate!.cancelReveal(owner);
    }
    _complete();
  }

  void _complete() {
    if (!_completer.isCompleted) _completer.complete();
  }
}

/// Whether a jump to an index may leave blank space where the content does
/// not reach, so that the target lands exactly at its alignment.
enum OverscrollToTarget {
  /// Positions are clamped to the content: the last item cannot be moved to
  /// the top of the viewport.
  none,

  /// As `scrollable_positioned_list`: positions are clamped to the content,
  /// except that when all content is shorter than the viewport it may be
  /// pushed down, at most until its end reaches the viewport's trailing edge.
  matchScrollablePositionedList,

  /// Blank space is added before the first or after the last item as needed,
  /// so the target always lands exactly; it shrinks as the user scrolls back
  /// towards the content.
  always,
}

/// Controls where the viewport should be positioned during the first layout
/// of a list.
enum InitialScrollPosition {
  /// Position the viewport at the beginning of the list.
  start,

  /// Position the viewport at the end of the list so the newest content is
  /// visible without an explicit scroll.
  end,
}

@Deprecated("Use ListController instead.")
typedef ExtentController = ListController;

/// Interface to the sliver list.
///
/// List controller can be used to
/// - jump or animate to a specific item in the list
/// - query the extent of an item
/// - query total number of item as well as number of items with estimated extents
/// - invalidate extent of an item to force recalculation
///
/// List controller can only be attached to a single [SuperSliverList] at a time.
/// All methods except [isAttached] will throw if the controller is not attached.
///
/// List controller is also a [ChangeNotifier] and will notify its listeners
/// if the underlying list or item extents change.
///
/// Example usage:
/// ```dart
///class _MyState extends State<MyWidget> {
///  final _listController = ListController();
///  final _scrollController = ScrollController();
///
///  @override
///  Widget build(BuildContext context) {
///    return SuperListView.builder(
///      listController: _listController,
///      controller: _scrollController,
///      itemCount: 1000,
///      itemBuilder: (context, index) {
///        return ListTile(title: Text('Item $index'));
///      },
///    );
///  }
///
///  void jumpToItem(int index) {
///    _listController.jumpToItem(
///      index: index,
///      scrollController: _scrollController,
///      alignment: 0.5,
///    );
///  }
///}
///```
class _ProxyNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}

class ListController extends ChangeNotifier {
  ListController({this.onAttached, this.onDetached});

  final _extentsChangedNotifier = _ProxyNotifier();

  /// Notifies only when item extents or the item count change.
  ///
  /// Unlike listening to the [ListController] itself - which also fires on
  /// pure visible-range changes, i.e. on every scroll frame - this channel
  /// stays quiet while the user merely scrolls through already-measured
  /// content. Prefer it for listeners that only care about content geometry.
  Listenable get extentsChangedListenable => _extentsChangedNotifier;

  void _notifyExtentsChanged() => _extentsChangedNotifier.notify();

  StickTarget? _stickTarget;
  HeaderAnchorHandle? _headerAnchor;
  final Set<PositioningOperation> _animations = {};

  late final _itemPositions = _ItemPositionsNotifier(() {
    _delegate?.delegate.requestItemPositions();
  });

  /// Positions of the items that are at least partially visible, in index
  /// order, published after every frame in which they changed.
  ///
  /// Edges are fractions of the viewport extent measured from its leading
  /// edge, as in `scrollable_positioned_list`. Positions are only computed
  /// while this has listeners.
  ValueListenable<List<ItemPosition>> get itemPositions => _itemPositions;

  /// Positions of the visible items as currently laid out, without waiting
  /// for [itemPositions]. Null when no list is attached, when the viewport
  /// scrolled after the last layout or while a jump is pending; the next
  /// layout then publishes them.
  List<ItemPosition>? computeItemPositions() =>
      _delegate?.delegate.computeItemPositions();

  /// Maps viewport scroll pixels to an item; null outside this list's content.
  int? indexForScrollOffset(double pixels) =>
      _delegate?.delegate.indexForScrollOffset(pixels);

  /// Applies estimates atomically, preserves the visible anchor, then completes.
  /// Throws [StateError] during layout; listeners are notified once per batch.
  Future<void> updateEstimatedExtents(Map<int, double> extents) {
    assert(_delegate != null, "ListController is not attached.");
    return _delegate?.updateEstimatedExtents(extents) ?? Future<void>.value();
  }

  /// The first visible item and how far the viewport's leading edge is inside
  /// it. Pass `-anchor.offsetInItem` as the offset of [jumpToIndex] to restore
  /// it.
  ListAnchor? get anchor => _delegate?.delegate.currentAnchor;

  /// Blank space currently added before the first and after the last item by
  /// a jump with [SuperSliverList.overscrollToTarget].
  ({double leading, double trailing}) get overscrollSpace =>
      _delegate?.delegate.overscrollSpace ?? (leading: 0.0, trailing: 0.0);

  /// The scroll position of the viewport containing the attached list.
  ScrollPosition? get scrollPosition => _delegate?.delegate.scrollPosition;

  /// How often the attached list refreshed all estimates and rebuilt its
  /// offset index, and how long the last of each took. Null when detached.
  EstimateRefreshStats? get estimateRefreshStats =>
      _delegate?.estimateRefreshStats;

  /// Places the leading edge of the item at [index] at [alignment] of the
  /// viewport (0 is the leading edge, 1 the trailing edge, negative values are
  /// allowed) plus [offset] pixels.
  ///
  /// The position is resolved during the next layout, before anything is
  /// painted, and is exact even when the extents of the items in between have
  /// only been estimated. Only the items around the target are built. The
  /// position is clamped to the scroll range.
  /// [targetRectResolver] can select an area inside the laid-out target item;
  /// its leading edge uses the same viewport alignment as a whole item.
  ///
  /// The returned future completes after that layout, or when the jump is
  /// replaced or canceled.
  Future<void> jumpToIndex(
    int index, {
    double alignment = 0.0,
    double offset = 0.0,
    TargetRectResolver? targetRectResolver,
  }) {
    assert(_delegate != null, "ListController is not attached.");
    if (_delegate == null) {
      return Future<void>.value();
    }
    _headerAnchor?.cancel();
    cancelPositioning();
    // Stops a fling or animation in progress without sending scroll
    // notifications when nothing scrolls.
    final position = scrollPosition;
    if (position != null && position.isScrollingNotifier.value) {
      final delegate = position;
      if (delegate is ScrollActivityDelegate) {
        (delegate as ScrollActivityDelegate).goIdle();
      }
    }
    return _delegate!.delegate.jumpToIndex(
      index,
      alignment,
      offset,
      targetRectResolver: targetRectResolver,
    );
  }

  /// Animates until the leading edge of the item at [index] is at [alignment]
  /// of the viewport plus [offset] pixels; see [jumpToIndex].
  ///
  /// A distant item is first jumped to about one viewport away, then the
  /// remaining distance is animated as a scroll activity that user input
  /// cancels. The target is re-evaluated on every frame, and the list lands
  /// exactly once the item has been measured.
  ///
  /// The returned handle completes when the animation finished or was
  /// canceled.
  AnimationHandle scrollToIndex(
    int index, {
    double alignment = 0.0,
    double offset = 0.0,
    TargetRectResolver? targetRectResolver,
    required Duration duration,
    Curve curve = Curves.linear,
  }) {
    assert(_delegate != null, "ListController is not attached.");
    final position = scrollPosition;
    // Before the first layout there is nothing to animate from.
    if (_delegate == null ||
        position == null ||
        !position.hasPixels ||
        !position.hasContentDimensions ||
        duration <= Duration.zero) {
      final jump = jumpToIndex(
        index,
        alignment: alignment,
        offset: offset,
        targetRectResolver: targetRectResolver,
      );
      return AnimationHandle._([
        _JumpToIndexOperation(
          future: jump,
          delegate: _delegate,
          owner: _delegate?.revealOwner,
        ),
      ]);
    }
    _headerAnchor?.cancel();
    cancelPositioning();
    final operation = _ScrollToIndex(
      controller: this,
      owner: _delegate!.beginReveal(),
      index: index,
      alignment: alignment,
      offset: offset,
      targetRectResolver: targetRectResolver,
    );
    _animations.add(operation);
    operation.start(position, duration, curve);
    return AnimationHandle._([operation]);
  }

  bool get hasActiveHeaderAnchor => _headerAnchor?.isActive ?? false;

  @internal
  bool get isAnimatingToItem => _animations.isNotEmpty;

  /// Cancels pending reveal work and package-driven animations, including work
  /// that has reached its target but has not yet corrected estimated extents.
  void cancelPositioning() {
    _delegate?.cancelReveal();
    // Release an existing hold immediately; any replacement animation below
    // acquires its own hold. Stale completion callbacks cannot release it.
    _delegate?.delegate.holdOverscrollSpace = false;
    for (final animation in _animations.toList()) {
      animation.cancel();
    }
    _animations.clear();
  }

  /// Preserves a mounted descendant header's viewport Y during size changes.
  ///
  /// Supports a forward, vertical, single-list viewport, including shrink wrap
  /// and sliver padding. Returns null for an unsupported or detached header.
  /// Stop scroll activity and cancel the handle on new user scroll input.
  /// No off-screen items are materialized to locate the header.
  HeaderAnchorHandle? preserveHeader(RenderBox header) {
    cancelPositioning();
    _headerAnchor?.cancel();
    return _headerAnchor = _delegate?.delegate.preserveHeader(header);
  }

  /// Side-effect-free counterpart to [getOffsetToReveal]. Does not schedule a
  /// layout correction, even when an item's extent is still an estimate.
  double estimateOffsetToReveal(int index, double alignment, {Rect? rect}) {
    assert(_delegate != null, "ListController is not attached.");
    return _delegate!.getOffsetToReveal(
      index,
      alignment,
      rect: rect,
      estimationOnly: true,
    );
  }

  /// The current stick target.
  ///
  /// Managed by [StickToTarget]. When set to [StickTarget.bottom], the
  /// render object applies zero-lag scroll corrections during layout.
  /// When set to an item-based target, the [StickToTarget] widget handles
  /// positioning via post-frame callbacks.
  StickTarget? get stickTarget => _stickTarget;
  set stickTarget(StickTarget? value) {
    if (_stickTarget == value) return;
    _stickTarget = value;
    _delegate?.stickTarget = value;
  }

  /// Overrides the target used for corrections during layout without changing
  /// the public [stickTarget] state.
  ///
  /// Used by [StickToTarget] for configurations where correction is handled by
  /// its direction-aware post-frame fallback instead of the render object.
  @internal
  set renderStickTarget(StickTarget? value) {
    _delegate?.stickTarget = value;
  }

  /// Callback invoked when the controller is attached to a [SuperSliverList].
  final VoidCallback? onAttached;

  /// Callback invoked when the controller is detached from a [SuperSliverList].
  final VoidCallback? onDetached;

  /// Returns `true` if the controller is attached to a [SuperSliverList].
  bool get isAttached => _delegate != null;

  /// Immediately positions the scroll view such that the item at [index] is
  /// revealed in the viewport.
  ///
  /// The optional [rect] parameter describes which area of that target item
  /// should be revealed in the viewport. If omitted, the entire item
  /// will be revealed (subject to the constraints of the viewport).
  ///
  /// The [alignment] parameter controls where the item is positioned in the
  /// viewport. If the value is 0.0, the item will be positioned at the leading
  /// edge of the viewport. If the value is 0.5, the item will be positioned in
  /// the middle of the viewport. If the value is 1.0, the item will be
  /// positioned at the trailing edge of the viewport.
  void jumpToItem({
    required int index,
    required ScrollController scrollController,
    required double alignment,
    Rect? rect,
  }) {
    assert(_delegate != null, "ListController is not attached.");
    _headerAnchor?.cancel();
    cancelPositioning();
    final offset = getOffsetToReveal(index, alignment, rect: rect);
    if (offset.isFinite) {
      final minExtent = scrollController.position.minScrollExtent;
      final maxExtent = scrollController.position.maxScrollExtent;
      final pixels = scrollController.position.pixels;
      // If the scroll view is already at the edge don't do anything.
      // Otherwise this may result in scrollbar handle artifacts.
      if ((offset <= minExtent && pixels == minExtent) ||
          (offset >= maxExtent && pixels == maxExtent)) {
        return;
      }
      scrollController.jumpTo(offset);
    } else {
      _log.warning("getOffsetToReveal returned non-finite value.");
    }
  }

  /// Animates the position of the scroll view such that the item at [index] is
  /// revealed in the viewport.
  ///
  /// The index getter will be called repeatedly on every animation tick, which
  /// allows for accommodating index changes when items are inserted or removed
  /// during the animation. Returning `null` from the index getter will stop
  /// the animation.
  ///
  /// The optional [rect] parameter describes which area of that target item
  /// should be revealed in the viewport. If omitted, the entire item
  /// will be revealed (subject to the constraints of the viewport).
  ///
  /// The [alignment] parameter controls where the item is positioned in the
  /// viewport. If the value is 0.0, the item will be positioned at the leading
  /// edge of the viewport. If the value is 0.5, the item will be positioned in
  /// the middle of the viewport. If the value is 1.0, the item will be
  /// positioned at the trailing edge of the viewport.
  ///
  /// Returns an [AnimationHandle] that can be used to [AnimationHandle.cancel]
  /// the animation. If the animation is not cancelled, it will complete
  /// normally and dispose its resources.
  AnimationHandle animateToItem({
    required ValueGetter<int?> index,
    required ScrollController scrollController,
    required double alignment,
    required Duration Function(double estimatedDistance) duration,
    required Curve Function(double estimatedDistance) curve,
    Rect? rect,
  }) {
    assert(_delegate != null, "ListController is not attached.");
    _headerAnchor?.cancel();
    cancelPositioning();
    final items = <PositioningOperation>[];
    final revealOwner = _delegate!.beginReveal();
    for (final position in scrollController.positions) {
      final item = AnimateToItem(
        extentManager: _delegate!,
        revealOwner: revealOwner,
        index: index,
        alignment: alignment,
        rect: rect,
        position: position,
        curve: curve,
        duration: duration,
      );
      _animations.add(item);
      item.onDisposed = () => _animations.remove(item);
      item.animate();
      items.add(item);
    }
    return AnimationHandle._(items);
  }

  /// Returns the range of items indices currently visible in the viewport.
  ItemRange? get visibleRange {
    assert(_delegate != null, "ListController is not attached.");
    return _delegate!.visibleRange;
  }

  /// Returns range of items indices currently visible in the viewport
  /// unobstructed by sticky headers or other obstructions.
  ItemRange? get unobstructedVisibleRange {
    assert(_delegate != null, "ListController is not attached.");
    return _delegate!.unobstructedVisibleRange;
  }

  /// Returns the total number of items in the list.
  int get numberOfItems {
    assert(_delegate != null, "ListController is not attached.");
    return _delegate!.numberOfItems;
  }

  /// Returns the number of items in the list with estimated extent.
  int get numberOfItemsWithEstimatedExtent {
    assert(_delegate != null, "ListController is not attached.");
    return _delegate!.numberOfItemsWithEstimatedExtent;
  }

  /// Returns the extent of the item at [index].
  ///
  /// If `isEstimated` is `true`, the returned extent is an estimate and may not
  /// have been obtained by laying out the item and measuring the item.
  ///
  /// If `isEstimated` is `false`, the returned extent is the actual extent of
  /// the item. However if the item is not currently in the cache area the
  /// returned extent may be outdated and will be updated when the item is
  /// scrolled into view, laid out and measured.
  (double, bool isEstimated) extentForIndex(int index) {
    assert(_delegate != null, "ListController is not attached.");
    return _delegate!.extentForIndex(index);
  }

  /// Returns the sum of all the extents of the items in the list.
  double get totalExtent {
    assert(_delegate != null, "ListController is not attached.");
    return _delegate!.totalExtent;
  }

  /// Returns whether the underlying list is currently locked.
  ///
  /// Methods that modify the underlying extent list, such as [invalidateExtent],
  /// [invalidateAllExtents], [addItem], and [removeItem], will throw if called
  /// when list is locked.
  ///
  /// The list is locked during layout and unlock after the layout is complete.
  bool get isLocked {
    assert(_delegate != null, "ListController is not attached.");
    return _delegate!.isLocked;
  }

  /// Invalidates the extent of the item at [index]. Invalidating extent will
  /// treat the extent as an estimation and will recalculate the extent if the
  /// [ExtentPrecalculationPolicy] allows for eagerly precalculating extents.
  void invalidateExtent(int index) {
    assert(_delegate != null, "ListController is not attached.");
    _delegate!.invalidateExtent(index);
  }

  /// Invalidates the extent of all items in the list.
  /// All extents will be treated as estimations and will be recalculated if the
  /// [ExtentPrecalculationPolicy] allows for eagerly precalculating extents.
  void invalidateAllExtents() {
    assert(_delegate != null, "ListController is not attached.");
    _delegate!.invalidateAllExtents();
  }

  /// Signals that a new item has been added to the list at [index].
  /// This shift all extents after the [index] by one and will create new
  /// estimated extent for the new item.
  ///
  /// Being able to notify the list of an item being added is useful when
  /// eagerly precalculating extents.
  void addItem(int index) {
    assert(_delegate != null, "ListController is not attached.");
    _delegate!.addItem(index);
  }

  /// Signals that an item has been removed from the list at [index].
  /// This shift all extents after the [index] by one and will remove the
  /// extent of the removed item.
  ///
  /// Being able to notify the list of an item being removed is useful when
  /// eagerly precalculating extents.
  void removeItem(int index) {
    assert(_delegate != null, "ListController is not attached.");
    _delegate!.removeItem(index);
  }

  @override
  void dispose() {
    cancelPositioning();
    _headerAnchor?.cancel();
    if (_delegate != null) {
      unsetDelegate(_delegate!);
    }
    _extentsChangedNotifier.dispose();
    _itemPositions.dispose();
    super.dispose();
  }

  ExtentManager? _delegate;

  // Lists this controller is attached to, newest last. A controller can be
  // attached to two lists for a moment (a key change or route transition);
  // the newest wins and detaching the older one keeps it.
  final _attachedDelegates = <ExtentManager>[];

  void setDelegate(ExtentManager delegate) {
    _attachedDelegates
      ..remove(delegate)
      ..add(delegate);
    _activate(delegate);
  }

  void _activate(ExtentManager delegate) {
    if (_delegate == delegate) {
      return;
    }
    if (_delegate != null) {
      onDetached?.call();
    }
    _detachCurrent();
    _delegate = delegate;
    _delegate?.stickTarget = _stickTarget;
    _delegate?.addListener(notifyListeners);
    _delegate?.extentsChangedListenable.addListener(_notifyExtentsChanged);
    delegate.itemPositionsSink = _itemPositions;
    if (_itemPositions.wantsItemPositions) {
      delegate.delegate.requestItemPositions();
    }
    onAttached?.call();
  }

  void _detachCurrent() {
    final current = _delegate;
    if (current == null) {
      return;
    }
    current.removeListener(notifyListeners);
    current.extentsChangedListenable.removeListener(_notifyExtentsChanged);
    if (identical(current.itemPositionsSink, _itemPositions)) {
      current.itemPositionsSink = null;
    }
  }

  void unsetDelegate(ExtentManager delegate) {
    _attachedDelegates.remove(delegate);
    if (_delegate == delegate) {
      cancelPositioning();
      _headerAnchor?.cancel();
      _detachCurrent();
      _delegate = null;
      onDetached?.call();
      if (_attachedDelegates.isNotEmpty) {
        _activate(_attachedDelegates.last);
      }
    }
  }

  /// Returns the scroll offset needed to reveal the item at [index] with
  /// the given [alignment] in the viewport.
  ///
  /// The [alignment] works the same as in [jumpToItem] and [animateToItem].
  /// The optional [rect] parameter describes which area of the target item
  /// should be revealed.
  ///
  /// This legacy API starts a reveal operation, including a later correction
  /// for estimated extents. It replaces header anchoring and older reveal work.
  /// Use [estimateOffsetToReveal] for a side-effect-free query, and
  /// [cancelPositioning] if the reveal is abandoned before layout.
  double getOffsetToReveal(int index, double alignment, {Rect? rect}) {
    _headerAnchor?.cancel();
    cancelPositioning();
    assert(_delegate != null, "ListController is not attached.");
    return _delegate!.getOffsetToReveal(
      index,
      alignment,
      rect: rect,
      estimationOnly: false,
    );
  }
}

typedef ExtentEstimationProvider =
    double Function(int? index, double crossAxisExtent);

/// Maps the cross axis extent available to the items to a value that changes
/// whenever their main axis extents may change, for example
/// `(width) => math.min(width, maxColumnWidth)`.
///
/// Called during layout, so it must be cheap and free of side effects. Return a
/// value with value equality, such as a number or a record: a new list or
/// object for the same extent refreshes all estimates on every rebuild.
typedef CrossAxisLayoutKey = Object? Function(double crossAxisExtent);

abstract class ExtentPrecalculationPolicyDelegate {
  void valueDidChange();
}

class ExtentPrecalculationContext {
  ExtentPrecalculationContext({
    required this.viewportMainAxisExtent,
    required this.contentTotalExtent,
    required this.numberOfItems,
    required this.numberOfItemsWithEstimatedExtent,
  });

  /// The main axis extent of the viewport. May not be available initially.
  final double? viewportMainAxisExtent;

  /// The main axis extent of the content. May not be available initially.
  final double? contentTotalExtent;

  /// Number of items in the sliver.
  final int numberOfItems;

  /// Number of items in the sliver with estimated extent.
  final int numberOfItemsWithEstimatedExtent;
}

/// Subclass of [ExtentPrecalculationPolicy] can be used to control whether and
/// how many extents of the items in the list should be eagerly precalculated.
///
/// Extent precalculation may be helpful when precise scrollbar behavior is
/// desired. This is relevant for smaller lists, where the difference between
/// estimated and actual extents may affect the scrollbar position noticeably.
///
/// For larger lists, precalculating extents has diminishing benefits since the
/// difference between estimated and actual extent for each item has much
/// smaller impact on the scrollbar position.
///
/// There is no perfect answer for when or whether at all to precalculate
/// extents It depends on the specific application requirements.
abstract class ExtentPrecalculationPolicy {
  /// Called when the policy is attached to a [SuperSliverList]. Single policy may
  /// be attached to multiple [SuperSliverList]s.
  void onAttached() {}

  /// Called when the policy is detached from a [SuperSliverList].
  void onDetached() {}

  /// Called during layout to determine whether more extents should be precalculated.
  ///
  /// - If `true` is returned, the [SuperSliverList] will attempt to precalculate
  /// more extents for the list.
  /// - If `false is returned, the precalculation will stop.
  ///
  /// The [context] provides information about the current state of the list.
  ///
  /// If the conditions for precalculation change, the policy should call
  /// [valueDidChange] to notify the [SuperSliverList] that the policy has changed.
  bool shouldPrecalculateExtents(ExtentPrecalculationContext context);

  /// Notifies the [SuperSliverList] that the policy has changed. If the policy returned
  /// `false` from [shouldPrecalculateExtents] and then the condition changed and
  /// more extents should be precalculated, the policy calls [valueDidChange] to
  /// let the SliverList know that the policy has changed and the precalculation
  /// should be attempted again.
  void valueDidChange() {
    for (final delegate in _delegates) {
      delegate.valueDidChange();
    }
  }

  void addDelegate(ExtentPrecalculationPolicyDelegate? value) {
    _delegates.add(value!);
    if (_delegates.length == 1) {
      onAttached();
    }
  }

  void removeDelegate(ExtentPrecalculationPolicyDelegate? value) {
    _delegates.remove(value);
    if (_delegates.isEmpty) {
      onDetached();
    }
  }

  final _delegates = <ExtentPrecalculationPolicyDelegate>{};
}

/// Drop-in replacement for [SliverList] that can handle arbitrary large amount
/// of items with variable extent.
///
/// Through [listController] it [SuperSliverList] also provides a way to
/// jump to any item in the list, even if the item is not currently visible
/// or has not been laid out.
class SuperSliverList extends SliverMultiBoxAdaptorWidget {
  const SuperSliverList({
    super.key,
    required super.delegate,
    this.extentPrecalculationPolicy,
    this.listController,
    this.extentEstimation,
    this.estimationKey,
    this.crossAxisLayoutKey,
    this.delayPopulatingCacheArea = true,
    this.layoutKeptAliveChildren = false,
    this.initialScrollPosition = InitialScrollPosition.start,
    this.initialIndex,
    this.initialAlignment = 0.0,
    this.initialOffset = 0.0,
    this.initialTargetRectResolver,
    this.overscrollToTarget = OverscrollToTarget.none,
    this.keepVisibleItem = false,
  });

  /// Creates a SuperSliverList from widget builder.
  ///
  /// See [SliverList.builder] for details.
  SuperSliverList.builder({
    super.key,
    required NullableIndexedWidgetBuilder itemBuilder,
    ChildIndexGetter? findChildIndexCallback,
    int? itemCount,
    this.extentPrecalculationPolicy,
    this.listController,
    this.extentEstimation,
    this.estimationKey,
    this.crossAxisLayoutKey,
    this.delayPopulatingCacheArea = true,
    this.layoutKeptAliveChildren = false,
    this.initialScrollPosition = InitialScrollPosition.start,
    this.initialIndex,
    this.initialAlignment = 0.0,
    this.initialOffset = 0.0,
    this.initialTargetRectResolver,
    this.overscrollToTarget = OverscrollToTarget.none,
    this.keepVisibleItem = false,
    bool addAutomaticKeepAlives = true,
    bool addRepaintBoundaries = true,
    bool addSemanticIndexes = true,
  }) : super(
         delegate: SliverChildBuilderDelegate(
           itemBuilder,
           findChildIndexCallback: findChildIndexCallback,
           childCount: itemCount,
           addAutomaticKeepAlives: addAutomaticKeepAlives,
           addRepaintBoundaries: addRepaintBoundaries,
           addSemanticIndexes: addSemanticIndexes,
         ),
       );

  /// Creates a SuperSliverList from widget builder separated by separator
  /// widgets.
  ///
  /// See [SliverList.separated] for details.
  ///
  /// [findItemIndexCallback] uses logical item indices; the older
  /// [findChildIndexCallback] uses interleaved item-and-separator indices.
  SuperSliverList.separated({
    super.key,
    required NullableIndexedWidgetBuilder itemBuilder,
    ChildIndexGetter? findChildIndexCallback,
    ChildIndexGetter? findItemIndexCallback,
    required NullableIndexedWidgetBuilder separatorBuilder,
    this.extentPrecalculationPolicy,
    this.listController,
    this.extentEstimation,
    this.estimationKey,
    this.crossAxisLayoutKey,
    this.delayPopulatingCacheArea = true,
    this.layoutKeptAliveChildren = false,
    this.initialScrollPosition = InitialScrollPosition.start,
    this.initialIndex,
    this.initialAlignment = 0.0,
    this.initialOffset = 0.0,
    this.initialTargetRectResolver,
    this.overscrollToTarget = OverscrollToTarget.none,
    this.keepVisibleItem = false,
    int? itemCount,
    bool addAutomaticKeepAlives = true,
    bool addRepaintBoundaries = true,
    bool addSemanticIndexes = true,
  }) : assert(
         findItemIndexCallback == null || findChildIndexCallback == null,
         "Provide either findItemIndexCallback or findChildIndexCallback.",
       ),
       super(
         delegate: SliverChildBuilderDelegate(
           (BuildContext context, int index) {
             final int itemIndex = index ~/ 2;
             final Widget? widget;
             if (index.isEven) {
               widget = itemBuilder(context, itemIndex);
             } else {
               widget = separatorBuilder(context, itemIndex);
               assert(() {
                 if (widget == null) {
                   throw FlutterError("separatorBuilder cannot return null.");
                 }
                 return true;
               }());
             }
             return widget;
           },
           findChildIndexCallback: findItemIndexCallback == null
               ? findChildIndexCallback
               : (key) {
                   final itemIndex = findItemIndexCallback(key);
                   return itemIndex == null ? null : itemIndex * 2;
                 },
           childCount: itemCount == null
               ? null
               : math.max(0, itemCount * 2 - 1),
           addAutomaticKeepAlives: addAutomaticKeepAlives,
           addRepaintBoundaries: addRepaintBoundaries,
           addSemanticIndexes: addSemanticIndexes,
           semanticIndexCallback: (Widget _, int index) {
             return index.isEven ? index ~/ 2 : null;
           },
         ),
       );

  /// Creates a SuperSliverList from list of child widgets.
  ///
  /// See [SliverList.list] for details.
  SuperSliverList.list({
    super.key,
    required List<Widget> children,
    this.extentPrecalculationPolicy,
    this.listController,
    this.extentEstimation,
    this.estimationKey,
    this.crossAxisLayoutKey,
    this.delayPopulatingCacheArea = true,
    this.layoutKeptAliveChildren = false,
    this.initialScrollPosition = InitialScrollPosition.start,
    this.initialIndex,
    this.initialAlignment = 0.0,
    this.initialOffset = 0.0,
    this.initialTargetRectResolver,
    this.overscrollToTarget = OverscrollToTarget.none,
    this.keepVisibleItem = false,
    bool addAutomaticKeepAlives = true,
    bool addRepaintBoundaries = true,
    bool addSemanticIndexes = true,
  }) : super(
         delegate: SliverChildListDelegate(
           children,
           addAutomaticKeepAlives: addAutomaticKeepAlives,
           addRepaintBoundaries: addRepaintBoundaries,
           addSemanticIndexes: addSemanticIndexes,
         ),
       );

  /// When set provides access to extents of individual children.
  /// [ListController] can also be used to jump to a specific item in the list.
  final ListController? listController;

  /// Optional method that can be used to override default estimated extent for
  /// each item. Initially all extents are estimated and then as the items are laid
  /// out, either through scrolling or [extentPrecalculationPolicy], the actual
  /// extents are calculated and the scroll offset is adjusted to account for
  /// the difference between estimated and actual extents.
  ///
  /// The item index argument is nullable. If all estimated items have same extent,
  /// the implementation should return non-zero extent for the `null` index. This saves
  /// calls to extent estimation provider for large lists.
  /// If each item has different extent, return zero for the `null` index.
  final ExtentEstimationProvider? extentEstimation;

  /// Changes when the meaning of [extentEstimation] changes.
  /// Callback identity alone never invalidates cached estimates.
  final Object? estimationKey;

  /// Tells which cross axis extent changes can change item extents.
  ///
  /// When the cross axis extent changes and this returns a value equal (`==`)
  /// to the one for the previous extent, measured extents and estimates are
  /// kept; laid out items are still laid out at the new extent. When null,
  /// every change refreshes all estimates. [extentEstimation] should depend on
  /// the cross axis extent only through this value. A new function that
  /// returns a different value for the current extent refreshes estimates,
  /// like a cross axis extent change, so a large list may defer the refresh.
  final CrossAxisLayoutKey? crossAxisLayoutKey;

  /// Optional policy that can be used to asynchronously precalculate the extents
  /// of the items in the list. This can be useful allow precise scrolling on small
  /// lists where the difference between estimated and actual extents may be noticeable
  /// when interacting with the scrollbar. For larger lists precalculating extent
  /// has diminishing benefits since the error for each item does not impact the
  /// overall scroll position as much.
  final ExtentPrecalculationPolicy? extentPrecalculationPolicy;

  /// Whether the items in cache area should be built delayed.
  /// This is an optimization that kicks in during fast scrolling, when
  /// all items are being replaced on every frame.
  /// With [delayPopulatingCacheArea] set to `true`, the items in cache area
  /// are only built after the scrolling slows down.
  final bool delayPopulatingCacheArea;

  /// Whether children with keepAlive should be laid out.
  /// Setting this to `true` ensures that layout for kept alive children is
  /// maintained and proper paint transform is applied.
  final bool layoutKeptAliveChildren;

  /// Where the list should begin when it is laid out for the first time.
  final InitialScrollPosition initialScrollPosition;

  /// Index of the item whose leading edge is placed at [initialAlignment] of
  /// the viewport plus [initialOffset] pixels when the list is laid out for
  /// the first time. Applied before the first paint; later changes are
  /// ignored. Takes precedence over [initialScrollPosition].
  final int? initialIndex;

  /// Fraction of the viewport where the leading edge of the item at
  /// [initialIndex] is placed. 0 is the leading edge, 1 the trailing edge.
  final double initialAlignment;

  /// Pixels added to [initialAlignment].
  final double initialOffset;

  /// Resolves the initial target inside the item before the first paint.
  final TargetRectResolver? initialTargetRectResolver;

  /// Whether a jump or animation to an index (and [initialIndex]) may leave
  /// blank space before the first or after the last item so that the target
  /// lands exactly where requested. See [OverscrollToTarget].
  ///
  /// With [OverscrollToTarget.always] the space only shrinks when the user
  /// scrolls back towards the content, and is gone once the viewport is back
  /// within the content. Content appended at the end uses it up. The next
  /// programmatic jump computes it again. Intended for a list that is the only
  /// sliver of its viewport.
  final OverscrollToTarget overscrollToTarget;

  /// Whether the first visible item stays where it is on screen when items are
  /// inserted, removed or reordered. An item that starts on screen is preferred
  /// to one that starts above it or under a pinned header.
  ///
  /// The item is recognised by its key, so every item needs a unique key and
  /// the delegate needs a `findChildIndexCallback`. When the item is removed,
  /// the next visible item that is still in the list stays instead. The
  /// position is corrected during layout and doesn't stop a drag or a fling.
  ///
  /// Has no effect while the list is at its start, sticks to a target or
  /// animates to an item, nor for a jump that is already pending.
  final bool keepVisibleItem;

  static SuperSliverListLayoutBudget layoutBudget =
      _TimeSuperSliverListLayoutBudget(budget: const Duration(milliseconds: 3));

  @override
  SliverMultiBoxAdaptorElement createElement() =>
      SuperSliverMultiBoxAdaptorElement(this, replaceMovedChildren: true);

  @override
  RenderSliverMultiBoxAdaptor createRenderObject(BuildContext context) {
    final element = context as SuperSliverMultiBoxAdaptorElement;
    return RenderSuperSliverList(
      childManager: element,
      extentPrecalculationPolicy: extentPrecalculationPolicy,
      estimateExtent: extentEstimation ?? _defaultEstimateExtent,
      estimationKey: estimationKey,
      crossAxisLayoutKey: crossAxisLayoutKey,
      delayPopulatingCacheArea: delayPopulatingCacheArea,
      layoutKeptAliveChildren: layoutKeptAliveChildren,
      initialScrollPosition: initialScrollPosition,
      initialIndex: initialIndex,
      initialAlignment: initialAlignment,
      initialOffset: initialOffset,
      initialTargetRectResolver: initialTargetRectResolver,
      overscrollToTarget: overscrollToTarget,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) {
    super.updateRenderObject(context, renderObject);
    final renderSliverList = renderObject as RenderSuperSliverList;
    renderSliverList.extentPrecalculationPolicy = extentPrecalculationPolicy;
    renderSliverList.estimateExtent =
        extentEstimation ?? _defaultEstimateExtent;
    renderSliverList.estimationKey = estimationKey;
    renderSliverList.crossAxisLayoutKey = crossAxisLayoutKey;
    renderSliverList.delayPopulatingCacheArea = delayPopulatingCacheArea;
    renderSliverList.layoutKeptAliveChildren = layoutKeptAliveChildren;
    renderSliverList.initialScrollPosition = initialScrollPosition;
    renderSliverList.overscrollToTarget = overscrollToTarget;
  }
}

class _TimeSuperSliverListLayoutBudget extends SuperSliverListLayoutBudget {
  _TimeSuperSliverListLayoutBudget({required this.budget});

  @override
  void reset() {
    _stopwatch.reset();
  }

  @override
  void beginLayout() {
    _stopwatch.start();
  }

  @override
  void endLayout() {
    _stopwatch.stop();
  }

  @override
  bool shouldLayoutNextItem() {
    return _stopwatch.elapsed < budget;
  }

  final _stopwatch = Stopwatch();

  final Duration budget;
}

double _defaultEstimateExtent(int? index, double crossAxisExtent) {
  return kDefaultEstimatedItemExtent;
}
