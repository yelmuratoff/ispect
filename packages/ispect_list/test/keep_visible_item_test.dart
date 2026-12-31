import "package:flutter_test/flutter_test.dart";
import "package:ispect_list/ispect_list.dart";
import "package:material_ui/material_ui.dart";

const _headerExtent = 50.0;

double _heightOf(int id) => 40.0 + (id * 7 % 5) * 12;

class _Harness {
  final scroll = ScrollController();
  final list = ListController();
  List<int> ids = [];

  Future<void> show(
    WidgetTester tester,
    List<int> ids, {
    bool keepVisibleItem = true,
    ScrollPhysics? physics,
  }) async {
    this.ids = ids;
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 400,
            height: 600,
            child: CustomScrollView(
              controller: scroll,
              physics: physics,
              slivers: [
                const PinnedHeaderSliver(
                  child: SizedBox(height: _headerExtent),
                ),
                SuperSliverList.builder(
                  listController: list,
                  keepVisibleItem: keepVisibleItem,
                  itemCount: ids.length,
                  findChildIndexCallback: (key) {
                    final index = ids.indexOf((key as ValueKey<int>).value);
                    return index < 0 ? null : index;
                  },
                  itemBuilder: (context, index) => SizedBox(
                    key: ValueKey(ids[index]),
                    height: _heightOf(ids[index]),
                    child: Text("Item ${ids[index]}"),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void dispose() {
    scroll.dispose();
    list.dispose();
  }
}

double _top(WidgetTester tester, int id) =>
    tester.getTopLeft(find.byKey(ValueKey(id))).dy;

/// The first item that starts below the pinned header.
int _firstVisible(WidgetTester tester, _Harness harness) =>
    harness.ids.firstWhere((id) {
      final item = find.byKey(ValueKey(id));
      return item.evaluate().isNotEmpty &&
          tester.getTopLeft(item).dy >= _headerExtent;
    });

void main() {
  late _Harness harness;
  setUp(() => harness = _Harness());
  tearDown(() => harness.dispose());

  final base = [for (var i = 0; i < 300; i++) i];

  Future<int> scrolled(WidgetTester tester, {bool keep = true}) async {
    await harness.show(tester, base, keepVisibleItem: keep);
    harness.scroll.jumpTo(4000);
    await tester.pump();
    return _firstVisible(tester, harness);
  }

  for (final count in [1, 3, 200]) {
    testWidgets("$count items inserted above leave the visible item in place", (
      tester,
    ) async {
      final id = await scrolled(tester);
      final top = _top(tester, id);

      await harness.show(tester, [
        for (var i = 0; i < count; i++) 1000 + i,
        ...base,
      ]);

      expect(_top(tester, id), moreOrLessEquals(top, epsilon: 0.01));
      await tester.pumpAndSettle();
      expect(_top(tester, id), moreOrLessEquals(top, epsilon: 0.01));
    });
  }

  testWidgets("without keepVisibleItem the visible item moves", (tester) async {
    final id = await scrolled(tester, keep: false);
    final top = _top(tester, id);

    await harness.show(tester, [1000, ...base], keepVisibleItem: false);

    expect(_top(tester, id), greaterThan(top + 1));
  });

  testWidgets("the item stays when the history drops its oldest entries", (
    tester,
  ) async {
    final id = await scrolled(tester);
    final top = _top(tester, id);

    await harness.show(tester, [...base.skip(20), 1000, 1001]);

    expect(_top(tester, id), moreOrLessEquals(top, epsilon: 0.01));
  });

  testWidgets("the item stays when a filter is removed", (tester) async {
    final filtered = [
      for (final id in base)
        if (id % 3 == 0) id,
    ];
    await harness.show(tester, filtered);
    harness.scroll.jumpTo(2000);
    await tester.pump();
    final id = _firstVisible(tester, harness);
    final top = _top(tester, id);

    await harness.show(tester, base);

    expect(_top(tester, id), moreOrLessEquals(top, epsilon: 0.01));
  });

  testWidgets("the next visible item stays when the first one is removed", (
    tester,
  ) async {
    final id = await scrolled(tester);
    final next = harness.ids[harness.ids.indexOf(id) + 1];
    final top = _top(tester, next);

    await harness.show(tester, [
      for (final other in base)
        if (other > 5 && other != id) other,
    ]);

    expect(_top(tester, next), moreOrLessEquals(top, epsilon: 0.01));
  });

  testWidgets("a list at its start shows the inserted item", (tester) async {
    await harness.show(tester, base);

    await harness.show(tester, [1000, ...base]);

    expect(harness.scroll.offset, 0);
    expect(_top(tester, 1000), _headerExtent);
  });

  testWidgets("an insertion does not interrupt a drag", (tester) async {
    final id = await scrolled(tester);
    final gesture = await tester.startGesture(const Offset(200, 400));
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump();
    final top = _top(tester, id);

    await gesture.moveBy(const Offset(0, 30));
    await harness.show(tester, [1000, ...base]);
    expect(_top(tester, id), moreOrLessEquals(top + 30, epsilon: 0.01));

    await gesture.moveBy(const Offset(0, 25));
    await tester.pump();
    expect(_top(tester, id), moreOrLessEquals(top + 55, epsilon: 0.01));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets("an insertion does not stop or reverse a fling", (tester) async {
    await scrolled(tester);
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, -200),
      2000,
    );
    await tester.pump(const Duration(milliseconds: 50));
    final id = _firstVisible(tester, harness) + 4;
    final top = _top(tester, id);

    await harness.show(tester, [1000, ...base]);
    expect(harness.scroll.position.isScrollingNotifier.value, isTrue);
    await tester.pump(const Duration(milliseconds: 16));

    expect(_top(tester, id), lessThan(top));
    expect(_top(tester, id), greaterThan(top - 120));
    await tester.pumpAndSettle();
  });

  testWidgets("animateToItem reaches an item that moves meanwhile", (
    tester,
  ) async {
    await scrolled(tester);
    harness.list.animateToItem(
      index: () => harness.ids.indexOf(200),
      scrollController: harness.scroll,
      alignment: 0.5,
      duration: (_) => const Duration(milliseconds: 300),
      curve: (_) => Curves.easeOut,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await harness.show(tester, [1000, 1001, ...base]);
    await tester.pumpAndSettle();

    final rect = tester.getRect(find.byKey(const ValueKey(200)));
    expect(rect.center.dy, inInclusiveRange(250, 380));
  });

  testWidgets("a pending jump wins over the visible item", (tester) async {
    await scrolled(tester);
    harness.list.jumpToIndex(150, offset: _headerExtent).ignore();

    await harness.show(tester, [1000, ...base]);

    expect(_top(tester, harness.ids[150]), _headerExtent);
  });
}
