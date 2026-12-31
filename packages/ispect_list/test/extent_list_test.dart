import "package:ispect_list/src/extent_list.dart";
import "package:ispect_list/src/perf_flags.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  group("ResizableFloat64List", () {
    test("operations", () {
      final test = ResizableFloat64List();
      expect(test.length, equals(0));

      test.resize(4, (i) => i * 10.0);
      expect(test.length, equals(4));
      expect(test[0], equals(0.0));
      expect(test[1], equals(10.0));
      expect(test[2], equals(20.0));
      expect(test[3], equals(30.0));

      test.insert(2, 100);
      expect(test.length, equals(5));
      expect(test[0], equals(0.0));
      expect(test[1], equals(10.0));
      expect(test[2], equals(100.0));
      expect(test[3], equals(20.0));
      expect(test[4], equals(30.0));

      test.removeAt(2);
      expect(test.length, equals(4));
      expect(test[0], equals(0.0));
      expect(test[1], equals(10.0));
      expect(test[2], equals(20.0));
      expect(test[3], equals(30.0));

      // Inserting at the end
      test.insert(4, 100);
      expect(test.length, equals(5));
      expect(test[3], equals(30.0));
      expect(test[4], equals(100.0));

      // Removing at the end
      test.removeAt(4);
      expect(test.length, equals(4));
      expect(test[3], equals(30.0));
    });
    test("resize", () {
      final list = ResizableFloat64List();
      list.resize(300, (index) => 10);
      expect(list.length, equals(300));
      expect(list[0], equals(10));
      expect(list[299], equals(10));
    });
    test("resizeWithDefault", () {
      final list = ResizableFloat64List();
      list.resizeWithDefault(300, 10);
      expect(list.length, equals(300));
      expect(list[0], equals(10));
      expect(list[299], equals(10));
    });
  });
  group("ExtentList", () {
    test("bulk uniform estimate refresh preserves offsets and dirty state", () {
      for (final optimized in [false, true]) {
        final previous = SuperSliverListPerfFlags.bulkUniformExtentFill;
        SuperSliverListPerfFlags.bulkUniformExtentFill = optimized;
        try {
          final list = ExtentList();
          list.resize(20000, (index) => index == null ? 0 : 20.0);
          list.setExtent(17, 35);
          expect(list.hasDirtyItems, isTrue);
          // A full refresh must discard measured sizes, but reuse the
          // existing Fenwick backing storage on the next offset lookup.
          final oldTree = list.offsetForIndex(19999);
          expect(oldTree, greaterThan(0));
          final buffer = list.debugFenwickTree!.debugBuffer;
          var perItemCalls = 0;
          list.refreshEstimates((index) {
            if (index == null) return 35;
            perItemCalls++;
            return 1;
          });
          expect(perItemCalls, 0);
          expect(list.totalExtent, 700000);
          expect(list.dirtyItemCount, 20000);
          expect(list.offsetForIndex(19999), 699965);
          expect(list.debugFenwickTree!.debugBuffer, same(buffer));
          list.setExtent(17, 25);
          expect(list.totalExtent, 699990);
          expect(list.offsetForIndex(18), 620);
        } finally {
          SuperSliverListPerfFlags.bulkUniformExtentFill = previous;
        }
      }
    });

    test("empty", () {
      final extentList = ExtentList();
      expect(extentList.totalExtent, equals(0.0));
      expect(extentList.cleanRangeStart, isNull);
      expect(extentList.cleanRangeEnd, isNull);
      expect(extentList.hasDirtyItems, isFalse);
      expect(extentList.dirtyItemCount, 0.0);
    });
    test("resize", () {
      final extentList = ExtentList();

      extentList.resize(3, (_) => 100.0);
      expect(extentList.totalExtent, equals(300));
      expect(extentList.hasDirtyItems, isTrue);

      extentList.setExtent(0, 50);
      expect(extentList.totalExtent, equals(250));

      extentList.setExtent(1, 50);
      extentList.setExtent(2, 50);
      expect(extentList.hasDirtyItems, isFalse);

      extentList.resize(2, (_) => 100.0);
      expect(extentList.hasDirtyItems, isFalse);
      expect(extentList.totalExtent, equals(100));

      extentList.resize(4, (i) => i == null ? 0 : 150.0);
      expect(extentList.hasDirtyItems, isTrue);
      expect(extentList.totalExtent, equals(400));

      extentList.setExtent(2, 70);
      extentList.setExtent(3, 80);
      expect(extentList.hasDirtyItems, isFalse);
      expect(extentList.totalExtent, equals(100 + 70 + 80));

      extentList.resize(100, (index) => 50);
      expect(extentList.totalExtent, equals(5050));
      expect(extentList.dirtyItemCount, 96);

      extentList.resize(10, (index) => 50);
      expect(extentList.totalExtent, equals(550));
      expect(extentList.dirtyItemCount, 6);
    });
    test("cleanRange", () {
      final extentList = ExtentList();

      extentList.resize(10, (_) => 100.0);
      expect(extentList.cleanRangeStart, isNull);
      expect(extentList.cleanRangeEnd, isNull);

      extentList.setExtent(5, 50);
      expect(extentList.cleanRangeStart, equals(5));
      expect(extentList.cleanRangeEnd, equals(5));

      // non continuous
      extentList.setExtent(3, 50);
      expect(extentList.cleanRangeStart, equals(3));
      expect(extentList.cleanRangeEnd, equals(3));

      // non continuous
      extentList.setExtent(7, 50);
      expect(extentList.cleanRangeStart, equals(7));
      expect(extentList.cleanRangeEnd, equals(7));

      // fill in the gap - should extend the range
      extentList.setExtent(4, 50);
      expect(extentList.cleanRangeStart, equals(3));
      expect(extentList.cleanRangeEnd, equals(5));

      extentList.setExtent(6, 50);
      expect(extentList.cleanRangeStart, equals(3));
      expect(extentList.cleanRangeEnd, equals(7));

      extentList.resize(5, (_) => 100.0);
      expect(extentList.cleanRangeStart, equals(3));
      expect(extentList.cleanRangeEnd, equals(4));

      extentList.resize(3, (_) => 100.0);
      expect(extentList.cleanRangeStart, isNull);
      expect(extentList.cleanRangeEnd, isNull);
    });
    test("cleanRange reset", () {
      final extentList = ExtentList();

      extentList.resize(4, (_) => 100.0);
      for (int i = 0; i < 4; ++i) {
        extentList.setExtent(i, 50);
      }
      expect(extentList.cleanRangeStart, equals(0));
      expect(extentList.cleanRangeEnd, equals(3));
      expect(extentList.hasDirtyItems, isFalse);

      extentList.markAllDirty();

      expect(extentList.cleanRangeStart, isNull);
      expect(extentList.cleanRangeEnd, isNull);
      expect(extentList.hasDirtyItems, isTrue);
    });
    test("cleanRange after markDirty", () {
      final extentList = ExtentList();

      extentList.resize(4, (_) => 100.0);
      for (int i = 0; i < 4; ++i) {
        extentList.setExtent(i, 50);
      }
      expect(extentList.cleanRangeStart, equals(0));
      expect(extentList.cleanRangeEnd, equals(3));
      expect(extentList.hasDirtyItems, isFalse);

      extentList.markDirty(2);
      // The larger (leading) side of the clean range is kept.
      expect(extentList.cleanRangeStart, equals(0));
      expect(extentList.cleanRangeEnd, equals(1));
      expect(extentList.hasDirtyItems, isTrue);
    });
    test("cleanRange after markDirty (legacy reset behavior)", () {
      final saved = SuperSliverListPerfFlags.preserveCleanRangeOnMarkDirty;
      SuperSliverListPerfFlags.preserveCleanRangeOnMarkDirty = false;
      try {
        final extentList = ExtentList();

        extentList.resize(4, (_) => 100.0);
        for (int i = 0; i < 4; ++i) {
          extentList.setExtent(i, 50);
        }
        expect(extentList.cleanRangeStart, equals(0));
        expect(extentList.cleanRangeEnd, equals(3));
        expect(extentList.hasDirtyItems, isFalse);

        extentList.markDirty(2);
        // whole clean range was reset.
        expect(extentList.cleanRangeStart, isNull);
        expect(extentList.cleanRangeEnd, isNull);
        expect(extentList.hasDirtyItems, isTrue);
      } finally {
        SuperSliverListPerfFlags.preserveCleanRangeOnMarkDirty = saved;
      }
    });
    test("cleanRange preserved across structural changes", () {
      final extentList = ExtentList();
      extentList.resize(10, (_) => 100.0);
      for (int i = 0; i < 10; ++i) {
        extentList.setExtent(i, 50);
      }
      expect(extentList.cleanRangeStart, equals(0));
      expect(extentList.cleanRangeEnd, equals(9));

      // Pure append: range untouched (new item is dirty, beyond the range).
      extentList.insertAt(10, (_) => 100.0);
      expect(extentList.cleanRangeStart, equals(0));
      expect(extentList.cleanRangeEnd, equals(9));

      // Tail removal of the dirty item: range untouched.
      extentList.removeAt(10);
      expect(extentList.cleanRangeStart, equals(0));
      expect(extentList.cleanRangeEnd, equals(9));

      // Removal of the clean tail item: range shrinks by one.
      extentList.removeAt(9);
      expect(extentList.cleanRangeStart, equals(0));
      expect(extentList.cleanRangeEnd, equals(8));

      // Insert before the range start shifts it up...
      extentList.insertAt(0, (_) => 100.0);
      expect(extentList.cleanRangeStart, equals(1));
      expect(extentList.cleanRangeEnd, equals(9));

      // ...and removing it shifts back down.
      extentList.removeAt(0);
      expect(extentList.cleanRangeStart, equals(0));
      expect(extentList.cleanRangeEnd, equals(8));

      // Dirty insert inside the range keeps the larger side (leading here).
      extentList.insertAt(6, (_) => 100.0);
      expect(extentList.cleanRangeStart, equals(0));
      expect(extentList.cleanRangeEnd, equals(5));

      // Removal inside the range keeps it contiguous.
      extentList.removeAt(2);
      expect(extentList.cleanRangeStart, equals(0));
      expect(extentList.cleanRangeEnd, equals(4));

      // Invariant: everything within the reported range is clean.
      for (
        var i = extentList.cleanRangeStart!;
        i <= extentList.cleanRangeEnd!;
        i++
      ) {
        expect(extentList.isDirty(i), isFalse);
      }
    });
    test("cleanRange after markDirty in the middle keeps larger side", () {
      final extentList = ExtentList();

      extentList.resize(10, (_) => 100.0);
      for (int i = 0; i < 10; ++i) {
        extentList.setExtent(i, 50);
      }
      expect(extentList.cleanRangeStart, equals(0));
      expect(extentList.cleanRangeEnd, equals(9));

      // Dirty near the start: trailing side is kept.
      extentList.markDirty(2);
      expect(extentList.cleanRangeStart, equals(3));
      expect(extentList.cleanRangeEnd, equals(9));

      // Dirty at range boundary.
      extentList.markDirty(9);
      expect(extentList.cleanRangeStart, equals(3));
      expect(extentList.cleanRangeEnd, equals(8));

      // Single-item range collapses to null.
      final single = ExtentList();
      single.resize(1, (_) => 100.0);
      single.setExtent(0, 50);
      expect(single.cleanRangeStart, equals(0));
      single.markDirty(0);
      expect(single.cleanRangeStart, isNull);
      expect(single.cleanRangeEnd, isNull);
    });
    test("cleanRange after markDirty is preserved", () {
      final extentList = ExtentList();

      extentList.resize(4, (_) => 100.0);
      for (int i = 0; i < 3; ++i) {
        extentList.setExtent(i, 50);
      }
      expect(extentList.cleanRangeStart, equals(0));
      expect(extentList.cleanRangeEnd, equals(2));
      expect(extentList.hasDirtyItems, isTrue);

      extentList.markDirty(3);
      // Item was already dirty, so clean range is preserved.
      expect(extentList.cleanRangeStart, equals(0));
      expect(extentList.cleanRangeEnd, equals(2));
      expect(extentList.hasDirtyItems, isTrue);
    });
  });
  test("addItem", () {
    final extentList = ExtentList();
    extentList.resize(4, (_) => 100.0);
    for (int i = 0; i < 4; ++i) {
      extentList.setExtent(i, 50);
    }
    expect(extentList.totalExtent, 200);
    extentList.insertAt(2, (index) => 100);

    expect(extentList.totalExtent, 300);
    expect(extentList[2], 100);
    expect(extentList.isDirty(2), isTrue);
    // The dirty insert splits the clean range [0, 3]; the leading side is
    // kept (ties prefer leading).
    expect(extentList.cleanRangeStart, equals(0));
    expect(extentList.cleanRangeEnd, equals(1));

    extentList.insertAt(0, (index) => 100);
    expect(extentList.totalExtent, 400);
    expect(extentList[0], 100);
    expect(extentList.isDirty(0), isTrue);

    extentList.insertAt(6, (index) => 150);
    expect(extentList.totalExtent, 550);
    expect(extentList[6], 150);
    expect(extentList.isDirty(6), isTrue);

    expect(extentList.length, equals(7));
  });
  test("removeItem", () {
    final extentList = ExtentList();
    extentList.resize(4, (_) => 100.0);
    for (int i = 0; i < 3; ++i) {
      extentList.setExtent(i, 50);
    }
    expect(extentList.totalExtent, 250);
    extentList.removeAt(2);
    expect(extentList.totalExtent, 200);

    expect(extentList.isDirty(1), isFalse);
    expect(extentList.isDirty(2), isTrue);

    // Removing the clean tail item of the range [0, 2] shrinks it.
    expect(extentList.cleanRangeStart, equals(0));
    expect(extentList.cleanRangeEnd, equals(1));

    extentList.removeAt(2);
    expect(extentList.totalExtent, 100);

    extentList.removeAt(0);
    expect(extentList.totalExtent, 50);

    expect(extentList.length, equals(1));
  });
  test("markAllDirty empty", () {
    final list = ExtentList();
    list.markAllDirty();
  });
  test("offsetForIndex", () {
    final extentList = ExtentList();

    extentList.resize(3, (_) => 100.0);
    extentList.setExtent(0, 50);
    extentList.setExtent(1, 70);
    extentList.setExtent(2, 80);

    expect(extentList.offsetForIndex(0), equals(0));
    expect(extentList.offsetForIndex(1), equals(50));
    expect(extentList.offsetForIndex(2), equals(120));
  });
  test("indexForOffset", () {
    final extentList = ExtentList();
    expect(extentList.indexForOffset(0), equals(null));
    expect(extentList.indexForOffset(100), equals(null));

    extentList.resize(3, (_) => 100.0);
    extentList.setExtent(0, 50);
    extentList.setExtent(1, 70);
    extentList.setExtent(2, 80);

    expect(extentList.indexForOffset(0), equals(0));
    expect(extentList.indexForOffset(49), equals(0));
    expect(extentList.indexForOffset(50), equals(1));
    expect(extentList.indexForOffset(119), equals(1));
    expect(extentList.indexForOffset(120), equals(2));
    expect(extentList.indexForOffset(200), equals(null));
    expect(extentList.indexForOffset(500), equals(null));
  });
  test("indexForOffset stays in range when the total drifts from the tree", () {
    final list = ExtentList();
    // The total adds 10 * 0.3 in one step; the tree sums ten 0.3 values.
    list.resize(10, (index) => 0.3);
    expect(list.totalExtent, 3.0);
    expect(list.indexForOffset(2.9999999999999996), 9);
  });
  test("floating point rounding", () {
    final el = ExtentList();
    el.resize(2, (index) => 10.0);
    el.setExtent(0, 0.1);
    el.setExtent(1, 0.1);
    el.setExtent(0, 0.0);
    el.setExtent(1, 0.0);
    expect(el.totalExtent, 0.0);
  });

  group("allocations", () {
    test("a discarded large tree is trimmed when a list becomes empty", () {
      final list = ExtentList();
      list.resize(190760, (_) => 50);
      expect(list.offsetForIndex(190759), 9537950);
      final original = list.debugFenwickTree!.debugBuffer;
      expect(original.length, greaterThan(190760));

      // A full refresh discards the tree for later reuse. A book can then
      // become empty without any new offset query ever rebuilding that tree.
      list.refreshEstimates((index) => index == null ? 80 : 1);
      expect(list.debugFenwickTree, isNull);
      expect(list.debugSpareFenwickCapacity, greaterThanOrEqualTo(190760));

      list.resize(0, (_) => 10);
      expect(list.debugFenwickTree, isNull);
      expect(list.debugSpareFenwickCapacity, lessThanOrEqualTo(15));

      list.resize(4, (_) => 30);
      expect(list.offsetForIndex(4), 120);
      expect(list.indexForOffset(119), 3);
    });

    test("tail removals also release a discarded oversized tree", () {
      final list = ExtentList();
      list.resize(4096, (_) => 20);
      list.offsetForIndex(4096);
      list.refreshEstimates((index) => index == null ? 20 : 0);
      expect(list.debugSpareFenwickCapacity, greaterThanOrEqualTo(4096));

      for (var i = 0; i < 4096; i++) {
        list.removeAt(list.length - 1);
      }
      expect(list.debugSpareFenwickCapacity, lessThanOrEqualTo(15));
      expect(list.totalExtent, 0);
      expect(list.indexForOffset(0), isNull);
    });

    test("disabling reuse discards an already parked spare", () {
      final previous = SuperSliverListPerfFlags.reuseFenwickBuffer;
      addTearDown(() => SuperSliverListPerfFlags.reuseFenwickBuffer = previous);
      final list = ExtentList();
      list.resize(4096, (_) => 10);
      expect(list.offsetForIndex(4096), 40960);
      list.refreshEstimates((_) => 20);
      expect(list.debugSpareFenwickCapacity, greaterThanOrEqualTo(4096));

      SuperSliverListPerfFlags.reuseFenwickBuffer = false;
      list.resize(0, (_) => 10);
      expect(list.debugSpareFenwickCapacity, isNull);
      list.resize(4, (_) => 2);
      expect(list.offsetForIndex(4), 8);
    });

    test("disabling reuse also releases a spare on the next offset query", () {
      final previous = SuperSliverListPerfFlags.reuseFenwickBuffer;
      addTearDown(() => SuperSliverListPerfFlags.reuseFenwickBuffer = previous);
      final list = ExtentList();
      list.resize(32768, (_) => 3);
      expect(list.offsetForIndex(32768), 98304);
      list.refreshEstimates((_) => 5);
      expect(list.debugFenwickTree, isNull);
      expect(list.debugSpareFenwickCapacity, greaterThanOrEqualTo(32768));

      // No resize or mutation: the lookup must not strand the parked buffer.
      SuperSliverListPerfFlags.reuseFenwickBuffer = false;
      expect(list.offsetForIndex(32768), 163840);
      expect(list.debugSpareFenwickCapacity, isNull);
      expect(list.indexForOffset(163839), 32767);
    });

    test("large nonuniform prefix sums survive shrink and reused rebuilds", () {
      final list = ExtentList();
      const largeLength = 190760;

      void verifyPrefixes(Iterable<int> indices) {
        for (final index in indices) {
          var expected = 0.0;
          for (var i = 0; i < index; i++) {
            expected += list[i];
          }
          expect(list.offsetForIndex(index), expected, reason: "index $index");
        }
      }

      list.resize(
        largeLength,
        (index) => index == null ? 0 : (index % 13 + 1).toDouble(),
      );
      verifyPrefixes([0, 1, 1024, 65536, 190759, largeLength]);
      final largeBuffer = list.debugFenwickTree!.debugBuffer;

      list.refreshEstimates(
        (index) => index == null ? 0 : (index % 7 + 3).toDouble(),
      );
      expect(list.debugFenwickTree, isNull);
      list.resize(8192, (_) => 10);
      expect(list.debugSpareFenwickCapacity, lessThan(largeLength ~/ 2));
      verifyPrefixes([0, 1, 1024, 4096, 8191, 8192]);
      expect(list.debugFenwickTree!.debugBuffer, isNot(same(largeBuffer)));

      list.setExtent(4096, 24);
      verifyPrefixes([4096, 4097, 8192]);
      final trimmedBuffer = list.debugFenwickTree!.debugBuffer;
      list.insertAt(200, (_) => 11);
      verifyPrefixes([200, 201, 4097, 8193]);
      expect(list.debugFenwickTree!.debugBuffer, same(trimmedBuffer));

      list.resize(
        16000,
        (index) => index == null ? 0 : (index % 11 + 1).toDouble(),
      );
      verifyPrefixes([0, 201, 8193, 12000, 16000]);
    });

    test("refresh rebuilds tree in place", () {
      final list = ExtentList();
      list.resize(10000, (_) => 10.0);
      expect(list.offsetForIndex(9999), 99990);
      final buffer = list.debugFenwickTree!.debugBuffer;
      list.refreshEstimates((index) => index == null ? 0 : 20);
      expect(list.debugFenwickTree, isNull);
      expect(list.offsetForIndex(9999), 199980);
      expect(list.debugFenwickTree!.debugBuffer, same(buffer));
      list.insertAt(10, (_) => 5);
      expect(list.offsetForIndex(10000), 199985);
      final grown = list.debugFenwickTree!.debugBuffer;
      expect(grown.length, greaterThan(buffer.length + 1));
      list.insertAt(10, (_) => 5);
      expect(list.offsetForIndex(10001), 199990);
      expect(list.debugFenwickTree!.debugBuffer, same(grown));
    });

    test("refresh allocates a new tree with reuse disabled", () {
      final saved = SuperSliverListPerfFlags.reuseFenwickBuffer;
      SuperSliverListPerfFlags.reuseFenwickBuffer = false;
      addTearDown(() => SuperSliverListPerfFlags.reuseFenwickBuffer = saved);
      final list = ExtentList();
      list.resize(10000, (_) => 10.0);
      list.offsetForIndex(0);
      final buffer = list.debugFenwickTree!.debugBuffer;
      list.refreshEstimates((index) => index == null ? 0 : 20);
      expect(list.offsetForIndex(9999), 199980);
      expect(list.debugFenwickTree!.debugBuffer, isNot(same(buffer)));
    });

    test("large first resize near-exact capacity", () {
      final list = ExtentList();
      list.resize(190760, (_) => 10.0);
      expect(list.debugCapacity, 190760 + (190760 >> 4));
      list.resize(190761, (_) => 10.0);
      expect(list.debugCapacity, 190760 + (190760 >> 4));
    });

    test("large growth never exceeds doubling", () {
      final list = ExtentList();
      list.resize(1000001, (_) => 10.0);
      expect(list.debugCapacity, 1048576);
    });

    test("power-of-two growth with flag off", () {
      final saved = SuperSliverListPerfFlags.nearExactLargeGrowth;
      SuperSliverListPerfFlags.nearExactLargeGrowth = false;
      addTearDown(() => SuperSliverListPerfFlags.nearExactLargeGrowth = saved);
      final list = ExtentList();
      list.resize(190760, (_) => 10.0);
      expect(list.debugCapacity, 262144);
    });

    test("small growth still doubles", () {
      final list = ExtentList();
      list.resize(20, (_) => 10.0);
      expect(list.debugCapacity, 32);
      list.resize(1000, (_) => 10.0);
      expect(list.debugCapacity, 1024);
      list.resize(1100, (_) => 10.0);
      expect(list.debugCapacity, 2048);
    });

    test("trim never below min", () {
      final list = ExtentList();
      // A capacity that is not a power of two halves through 24 to below 16.
      list.resize(190760, (_) => 10.0);
      expect(list.debugCapacity, 202682);
      for (final size in [500, 200, 50, 3, 1, 0]) {
        list.resize(size, (_) => 10.0);
        expect(list.debugCapacity, greaterThanOrEqualTo(16));
      }
      expect(list.debugCapacity, 16);
      list.resize(5, (_) => 10.0);
      expect(list.totalExtent, 50);
    });
  });
}
