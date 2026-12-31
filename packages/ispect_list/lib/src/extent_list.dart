import "dart:math" as math;

import "package:collection/collection.dart";
import "package:flutter/foundation.dart";

import "estimate_refresh_stats.dart";
import "fenwick_tree.dart";
import "perf_flags.dart";

class ResizableFloat64List {
  static const _minCapacity = 16;

  @pragma("vm:prefer-inline")
  double operator [](int index) {
    assert(index >= 0 && index < _length);
    return _list[index];
  }

  @pragma("vm:prefer-inline")
  void operator []=(int index, double value) {
    assert(index >= 0 && index < _length);
    _list[index] = value;
  }

  void resize(int newSize, double Function(int index) defaultElement) {
    assert(newSize >= 0);
    if (newSize == _length) {
      return;
    }
    _ensureCapacity(newSize);
    for (var i = _length; i < newSize; ++i) {
      _list[i] = defaultElement(i);
    }
    _length = newSize;
    _maybeTrim();
  }

  void resizeWithDefault(int newSize, double defaultValue) {
    assert(newSize >= 0);
    if (newSize == _length) {
      return;
    }
    _ensureCapacity(newSize);
    final list = _list;
    for (var i = _length; i < newSize; ++i) {
      list[i] = defaultValue;
    }
    _length = newSize;
    _maybeTrim();
  }

  void insert(int index, double element) {
    _ensureCapacity(_length + 1);
    if (index < _length) {
      _list.setRange(index + 1, _length + 1, _list, index);
    }
    _list[index] = element;
    ++_length;
  }

  void removeAt(int index) {
    assert(index >= 0 && index < _length);
    _list.setRange(index, _length - 1, _list, index + 1);
    --_length;
    _maybeTrim();
  }

  void _maybeTrim() {
    // With hysteresis, only trim when the list is at most quarter-full; the
    // loop still halves, so the trimmed capacity keeps ~2x headroom. Without
    // it, a remove+insert cycle at a power-of-two boundary causes two full
    // O(n) copies (trim to exactly `length`, then double again).
    final divisor = SuperSliverListPerfFlags.trimHysteresis ? 4 : 2;
    var newCapacity = _capacity;
    while (newCapacity > _minCapacity && newCapacity ~/ divisor >= _length) {
      newCapacity = math.max(newCapacity ~/ 2, _minCapacity);
    }
    _reallocate(newCapacity);
  }

  void _ensureCapacity(int newCapacity) {
    var capacity = _capacity;
    final isLargeGrowth = newCapacity > capacity * 2;
    while (capacity < newCapacity) {
      capacity *= 2;
    }
    if (SuperSliverListPerfFlags.nearExactLargeGrowth && isLargeGrowth) {
      capacity = math.min(capacity, newCapacity + (newCapacity >> 4));
    }
    _reallocate(capacity);
  }

  void _reallocate(int newCapacity) {
    assert(_length <= newCapacity);
    if (_capacity == newCapacity) {
      return;
    }

    final previous = _list;
    _list = Float64List(newCapacity);
    _list.setRange(0, _length, previous);
  }

  bool get isEmpty => _length == 0;

  int get length => _length;

  @visibleForTesting
  int get debugCapacity => _capacity;

  int get _capacity => _list.length;
  int _length = 0;

  var _list = Float64List(_minCapacity);
}

/// Maintains a list of extents for multi-box adapter widget.
class ExtentList {
  final _extents = ResizableFloat64List();
  final _dirty = BoolList.empty(growable: true);
  int _dirtyCount = 0;

  double get _totalExtent => __totalExtent;
  set _totalExtent(double value) {
    __totalExtent = value;
    // Floating point is not associative, we need to make sure that we don't
    // end up with a negative total extent.
    if (__totalExtent.abs() < precisionErrorTolerance) {
      __totalExtent = 0.0;
    }
  }

  double __totalExtent = 0.0;

  int? _cleanRangeStart;
  int? _cleanRangeEnd;

  // Cached FenwickTree for fast offsetForIndex and indexForOffset. This is
  // created on demand and invalidated when the extent list length changes. The
  // assumption is that modifications to individual extents (which can be
  // reflected in the FenwickTree) are more frequent than changes to the length
  // of the list (which require rebuilding the FenwickTree next time
  // offsetForIndex or indexForOffset is called).
  FenwickTree? _fenwickTree;

  // A discarded tree whose backing store the next rebuild can refill.
  FenwickTree? _spareFenwickTree;

  void _invalidateFenwickTree() {
    if (SuperSliverListPerfFlags.reuseFenwickBuffer) {
      _spareFenwickTree = _fenwickTree ?? _spareFenwickTree;
      // A discarded tree can remain alive across many frames while its list
      // is empty or shrunk. Trim it now instead of retaining the old book's
      // large offset index until the next offset query rebuilds the tree.
      final spare = _spareFenwickTree;
      if (spare != null && spare.size > _extents.length) {
        spare.truncate(_extents.length);
      }
    } else {
      // Turning off reuse must also release any previously parked buffer.
      _spareFenwickTree = null;
    }
    _fenwickTree = null;
  }

  @visibleForTesting
  FenwickTree? get debugFenwickTree => _fenwickTree;

  @visibleForTesting
  int? get debugSpareFenwickCapacity => _spareFenwickTree?.capacity;

  @visibleForTesting
  int get debugCapacity => _extents.debugCapacity;

  final counters = EstimateRefreshCounters();

  void setExtent(int index, double extent, {bool isEstimation = false}) {
    assert(_extents.length == _dirty.length);
    assert(index >= 0 && index < _extents.length && index < _dirty.length);

    if (!isEstimation) {
      if (_dirty[index]) {
        --_dirtyCount;
      }
      _dirty[index] = false;

      if (SuperSliverListPerfFlags.incrementalCleanRange &&
          _cleanRangeStart != null) {
        // Extend the tracked clean range instead of resetting it to a single
        // index (which would force the lazy getters to re-walk the whole
        // clean span). All items within [_cleanRangeStart, _cleanRangeEnd]
        // are clean, so extension keeps the invariant. When the index is
        // disjoint from the tracked range the getters produce the same
        // maximal clean interval either way, so re-anchoring is safe.
        final start = _cleanRangeStart!;
        final end = _cleanRangeEnd!;
        if (index >= start && index <= end) {
          // Already inside the tracked clean range.
        } else if (index == start - 1) {
          _cleanRangeStart = index;
        } else if (index == end + 1) {
          _cleanRangeEnd = index;
        } else {
          _cleanRangeStart = index;
          _cleanRangeEnd = index;
        }
      } else {
        _cleanRangeStart = index;
        _cleanRangeEnd = index;
      }
    }

    final delta = extent - _extents[index];
    if (delta != 0.0) {
      _extents[index] = extent;
      _totalExtent += delta;
      _fenwickTree?.update(index, delta);
    }
  }

  /// Returns index of first item in range of items with valid extents.
  int? get cleanRangeStart {
    while (_cleanRangeStart != null &&
        _cleanRangeStart! > 0 &&
        !_dirty[_cleanRangeStart! - 1]) {
      _cleanRangeStart = _cleanRangeStart! - 1;
    }
    assert(_cleanRangeStart == null || _dirty[_cleanRangeStart!] == false);
    return _cleanRangeStart;
  }

  /// Returns index of last item in range of items with valid extents.
  int? get cleanRangeEnd {
    while (_cleanRangeEnd != null &&
        _cleanRangeEnd! < _dirty.length - 1 &&
        !_dirty[_cleanRangeEnd! + 1]) {
      _cleanRangeEnd = _cleanRangeEnd! + 1;
    }
    assert(_cleanRangeEnd == null || _dirty[_cleanRangeEnd!] == false);
    return _cleanRangeEnd;
  }

  int get length => _extents.length;

  @pragma("vm:prefer-inline")
  double operator [](int index) {
    assert(_extents.length == _dirty.length);
    assert(index >= 0 && index < _extents.length);
    return _extents[index];
  }

  @pragma("vm:prefer-inline")
  bool isDirty(int index) {
    assert(_extents.length == _dirty.length);
    assert(index >= 0 && index < _extents.length);
    return _dirty[index];
  }

  double get totalExtent => _totalExtent;

  bool get hasDirtyItems => _dirtyCount > 0;

  void markAllDirty() {
    assert(_extents.length == _dirty.length);
    if (_extents.isEmpty) {
      return;
    }
    _dirty.fillRange(0, _dirty.length, true);
    _dirtyCount = _dirty.length;
    _cleanRangeStart = null;
    _cleanRangeEnd = null;
  }

  void refreshEstimates(double Function(int? index) estimate) {
    final start = EstimateRefreshCounters.nowMicros;
    final uniform = estimate(null);
    if (!kReleaseMode) {
      FlutterTimeline.startSync(
        "ISpectList.refreshEstimates",
        arguments: {
          "items": length,
          "estimated": length,
          "uniform": uniform > 0,
        },
      );
    }
    try {
      if (uniform > 0 && SuperSliverListPerfFlags.bulkUniformExtentFill) {
        // A uniform estimate needs neither per-item callbacks nor a Dart
        // accumulation loop. Keep the existing backing buffer in place.
        _extents._list.fillRange(0, length, uniform);
        _totalExtent = uniform * length;
      } else {
        var total = 0.0;
        for (var index = 0; index < length; index++) {
          final extent = uniform > 0 ? uniform : estimate(index);
          _extents[index] = extent;
          total += extent;
        }
        _totalExtent = total;
      }
      _invalidateFenwickTree();
      markAllDirty();
    } finally {
      if (!kReleaseMode) FlutterTimeline.finishSync();
    }
    counters.recordRefresh(length, start);
  }

  /// Re-estimates only the items marked dirty; measured extents are kept.
  void refreshDirtyEstimates(double Function(int? index) estimate) {
    final start = EstimateRefreshCounters.nowMicros;
    final uniform = estimate(null);
    final count = _dirtyCount;
    if (!kReleaseMode) {
      FlutterTimeline.startSync(
        "ISpectList.refreshEstimates",
        arguments: {
          "items": length,
          "estimated": count,
          "uniform": uniform > 0,
        },
      );
    }
    try {
      var total = 0.0;
      for (var index = 0; index < length; index++) {
        if (_dirty[index]) {
          _extents[index] = uniform > 0 ? uniform : estimate(index);
        }
        total += _extents[index];
      }
      _totalExtent = total;
      _invalidateFenwickTree();
    } finally {
      if (!kReleaseMode) FlutterTimeline.finishSync();
    }
    counters.recordRefresh(count, start);
  }

  void markDirty(int index) {
    assert(_extents.length == _dirty.length);
    assert(index >= 0 && index < _extents.length);
    if (!_dirty[index]) {
      _dirty[index] = true;
      ++_dirtyCount;
      if (SuperSliverListPerfFlags.preserveCleanRangeOnMarkDirty &&
          _cleanRangeStart != null) {
        final start = _cleanRangeStart!;
        final end = _cleanRangeEnd!;
        if (index < start || index > end) {
          // Outside the tracked range: lazy getter expansion stops at the
          // newly dirty item, so the range stays valid as-is.
        } else if (start == end) {
          _cleanRangeStart = null;
          _cleanRangeEnd = null;
        } else if (index - start >= end - index) {
          // Keep the larger (leading) side.
          _cleanRangeEnd = index - 1;
        } else {
          _cleanRangeStart = index + 1;
        }
      } else {
        _cleanRangeStart = null;
        _cleanRangeEnd = null;
      }
    }
  }

  void removeAt(int index) {
    assert(index >= 0 && index < _extents.length);
    final wasLast = index == _extents.length - 1;
    _totalExtent -= _extents[index];
    _extents.removeAt(index);
    if (_dirty[index]) {
      --_dirtyCount;
    }
    _dirty.removeAt(index);
    if (SuperSliverListPerfFlags.preserveCleanRangeOnStructuralChange &&
        _cleanRangeStart != null) {
      final start = _cleanRangeStart!;
      final end = _cleanRangeEnd!;
      if (index > end) {
        // Removed after the range: indices unaffected.
      } else if (index < start) {
        // Removed before the range: shift down.
        _cleanRangeStart = start - 1;
        _cleanRangeEnd = end - 1;
      } else if (start == end) {
        _cleanRangeStart = null;
        _cleanRangeEnd = null;
      } else {
        // Removed a clean item inside the range: remaining items are still
        // clean and contiguous after the shift.
        _cleanRangeEnd = end - 1;
      }
    } else {
      _cleanRangeStart = null;
      _cleanRangeEnd = null;
    }
    if (SuperSliverListPerfFlags.incrementalFenwick &&
        wasLast &&
        _fenwickTree != null) {
      // Large truncations also release excess backing capacity.
      _fenwickTree!.truncate(index);
    } else {
      _invalidateFenwickTree();
    }
  }

  void insertAt(int index, double Function(int index) defaultExtent) {
    assert(index >= 0 && index <= _extents.length);
    final isAppend = index == _extents.length;
    final extent = defaultExtent(index);
    _extents.insert(index, extent);
    _totalExtent += extent;
    _dirty.insert(index, true);
    ++_dirtyCount;
    if (SuperSliverListPerfFlags.preserveCleanRangeOnStructuralChange &&
        _cleanRangeStart != null) {
      final start = _cleanRangeStart!;
      final end = _cleanRangeEnd!;
      if (index > end) {
        // Inserted after the range (including pure append): the new item is
        // dirty and beyond the range, indices unaffected.
      } else if (index <= start) {
        // Inserted before the range: shift up.
        _cleanRangeStart = start + 1;
        _cleanRangeEnd = end + 1;
      } else {
        // Inserted (dirty) inside the range: keep the larger side.
        final leftSize = index - start; // clean items start .. index-1
        final rightSize = end - index + 1; // old index .. end, shifted +1
        if (leftSize >= rightSize) {
          _cleanRangeEnd = index - 1;
        } else {
          _cleanRangeStart = index + 1;
          _cleanRangeEnd = end + 1;
        }
      }
    } else {
      _cleanRangeStart = null;
      _cleanRangeEnd = null;
    }
    if (SuperSliverListPerfFlags.incrementalFenwick &&
        isAppend &&
        _fenwickTree != null) {
      // Appending at the end keeps the tree valid (O(log n)).
      _fenwickTree!.append(extent);
    } else {
      _invalidateFenwickTree();
    }
  }

  void resize(int newSize, double Function(int? index) defaultExtent) {
    assert(_extents.length == _dirty.length);
    final prevSize = _extents.length;
    final prevExtents = _extents;

    if (newSize < prevSize) {
      if (prevSize - newSize < newSize) {
        for (var i = newSize; i < prevSize; ++i) {
          _totalExtent -= prevExtents[i];
          _dirtyCount -= _dirty[i] ? 1 : 0;
        }
      } else {
        // In this case it's less work to count the extent and dirty items
        // from scratch.
        _totalExtent = 0;
        _dirtyCount = 0;
        for (var i = 0; i < newSize; ++i) {
          _totalExtent += _extents[i];
          _dirtyCount += _dirty[i] ? 1 : 0;
        }
      }
    }

    double addedDefaultExtent = 0.0;
    final sameExtent = defaultExtent(null);
    if (sameExtent > 0) {
      _extents.resizeWithDefault(newSize, sameExtent);
      if (newSize > prevSize) {
        addedDefaultExtent = (newSize - prevSize) * sameExtent;
      }
    } else {
      _extents.resize(newSize, (index) {
        final extent = defaultExtent(index);
        addedDefaultExtent += extent;
        return extent;
      });
    }

    _dirty.length = newSize;

    if (newSize > prevSize) {
      _dirty.fillRange(prevSize, newSize, true);
      _dirtyCount += newSize - prevSize;
      _totalExtent += addedDefaultExtent;
    }

    if (_cleanRangeStart != null && _cleanRangeStart! >= newSize) {
      _cleanRangeStart = null;
      _cleanRangeEnd = null;
    }
    if (_cleanRangeEnd != null && _cleanRangeEnd! >= newSize) {
      _cleanRangeEnd = newSize - 1;
    }
    if (SuperSliverListPerfFlags.incrementalFenwick && _fenwickTree != null) {
      final tree = _fenwickTree!;
      if (newSize < prevSize) {
        // Large truncations also release excess backing capacity.
        tree.truncate(newSize);
      } else if (newSize > prevSize) {
        final added = newSize - prevSize;
        // Appending k items costs O(k log n) while a full rebuild costs O(n).
        // Append incrementally when it is cheaper, otherwise defer to the
        // rebuild that happens on the next query.
        if (added * (newSize.bitLength + 1) < newSize) {
          for (var i = prevSize; i < newSize; ++i) {
            tree.append(_extents[i]);
          }
        } else {
          _invalidateFenwickTree();
        }
      }
    } else {
      _invalidateFenwickTree();
    }
  }

  FenwickTree _getOrBuildFenwickTree() {
    final length = _extents.length;
    final current = _fenwickTree;
    if (current == null || current.size != length) {
      final start = EstimateRefreshCounters.nowMicros;
      // Reuse can be disabled after a refresh has already parked a large
      // buffer. Clear it even when the next operation is a read-only query.
      if (!SuperSliverListPerfFlags.reuseFenwickBuffer) {
        _spareFenwickTree = null;
      }
      final spare = SuperSliverListPerfFlags.reuseFenwickBuffer
          ? current ?? _spareFenwickTree
          : null;
      if (!kReleaseMode) {
        FlutterTimeline.startSync(
          "ISpectList.rebuildOffsetIndex",
          arguments: {
            "items": length,
            "reused": spare?.keepsBufferFor(length) ?? false,
          },
        );
      }
      try {
        final backing = _extents._list;
        final view = Float64List.sublistView(backing, 0, length);
        if (spare != null) {
          _spareFenwickTree = null;
          spare.rebuildFrom(view);
          _fenwickTree = spare;
        } else {
          _fenwickTree = FenwickTree.fromList(list: view);
        }
      } finally {
        if (!kReleaseMode) FlutterTimeline.finishSync();
      }
      counters.recordIndexRebuild(start);
    }
    return _fenwickTree!;
  }

  double offsetForIndex(int index) {
    final tree = _getOrBuildFenwickTree();
    return tree.query(index);
  }

  int? indexForOffset(double offset) {
    if (offset >= _totalExtent) {
      return null;
    }
    final tree = _getOrBuildFenwickTree();
    // The running total and the tree sum in different orders, so an offset
    // below the total can still be past the tree's last item.
    return math.min(tree.inverseQuery(offset), length - 1);
  }

  /// Returns number of estimated extents.
  int get dirtyItemCount => _dirtyCount;
}
