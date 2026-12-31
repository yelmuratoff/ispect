import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:ispect_list/ispect_list.dart";

void main() {
  // `viewport - (viewport - padding)` can be less than `padding` by a rounding
  // error. The list must not read that as "the viewport is scrolled": it then
  // anchors at its end, and opens at the bottom when an item is much longer
  // than its estimate.
  testWidgets("a new list opens at the top with fractional leading padding", (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var roundedDown = 0;
    for (final padding in [33.3, 81.3, 89.3, 76.47058823529412]) {
      for (var height = 600.0; height < 620; height++) {
        if (height - (height - padding) < padding) roundedDown++;
        await tester.binding.setSurfaceSize(Size(400, height));
        final scroll = ScrollController();
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: SuperListView(
              key: UniqueKey(),
              controller: scroll,
              padding: EdgeInsets.only(top: padding),
              children: const [SizedBox(height: 20), SizedBox(height: 50000)],
            ),
          ),
        );
        await tester.pump();
        expect(scroll.offset, 0, reason: "padding $padding, height $height");
        expect(scroll.position.maxScrollExtent, greaterThan(40000));
        await tester.pumpWidget(const SizedBox());
        scroll.dispose();
      }
    }
    // Otherwise the sizes above do not test the rounding.
    expect(roundedDown, greaterThan(0));
  });
}
