import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/src/features/performance/src/overlay.dart';
import 'package:material_ui/material_ui.dart';

class _BackplateRecorder implements Canvas {
  final List<Rect> backplates = [];

  @override
  void drawRRect(RRect rrect, Paint paint) =>
      backplates.add(rrect.outerRect.deflate(1));

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  const overlayLabel = 'Performance overlay';

  Widget app({
    required double scale,
    double width = 320,
    bool compact = false,
  }) => Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: MediaQueryData(
        size: Size(width, 568),
        textScaler: TextScaler.linear(scale),
      ),
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          height: 568,
          child: ISpectPerformanceOverlay(
            compact: compact,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    ),
  );

  Finder chart() => find
      .descendant(
        of: find.bySemanticsLabel(overlayLabel),
        matching: find.byType(CustomPaint),
      )
      .first;

  List<Rect> backplates(WidgetTester tester) {
    final paint = tester.widget<CustomPaint>(chart());
    final recorder = _BackplateRecorder();
    paint.painter!.paint(recorder, tester.getSize(chart()));
    return recorder.backplates;
  }

  group('ISpectPerformanceOverlay with system text scale', () {
    late SemanticsHandle semantics;

    setUp(() {
      semantics = TestWidgetsFlutterBinding.ensureInitialized()
          .ensureSemantics();
    });

    tearDown(() => semantics.dispose());

    for (final compact in [false, true]) {
      testWidgets(
        'grows with the text and keeps it apart when compact is $compact',
        (tester) async {
          await tester.pumpWidget(app(scale: 1, compact: compact));
          final normal = tester.getSize(chart());
          final normalText = backplates(tester).first.height;

          await tester.pumpWidget(app(scale: 2, compact: compact));
          final large = tester.getSize(chart());
          final plates = backplates(tester);

          expect(large.height, greaterThan(normal.height * 1.5));
          expect(plates.first.height, greaterThanOrEqualTo(normalText * 1.9));
          for (var i = 0; i < plates.length; i++) {
            expect(plates[i].left, greaterThanOrEqualTo(0));
            expect(plates[i].right, lessThanOrEqualTo(large.width));
            expect(plates[i].top, greaterThanOrEqualTo(0));
            expect(plates[i].bottom, lessThanOrEqualTo(large.height));
            for (var j = i + 1; j < plates.length; j++) {
              expect(plates[i].overlaps(plates[j]), isFalse);
            }
          }

          await tester.tap(find.byIcon(Icons.pause_rounded));
          await tester.pump();
          final paused = backplates(tester);
          final pausedHeight = tester.getSize(chart()).height;
          expect(
            paused.map((plate) => plate.bottom),
            everyElement(lessThanOrEqualTo(pausedHeight)),
          );
          for (var i = 0; i < paused.length; i++) {
            for (var j = i + 1; j < paused.length; j++) {
              expect(paused[i].overlaps(paused[j]), isFalse);
            }
          }
        },
      );
    }

    testWidgets('keeps the current size at the default scale', (tester) async {
      await tester.pumpWidget(app(scale: 1));

      expect(
        tester.getSize(chart()).height,
        closeTo(20 + 11 * 1.15 * 3 + 18, .01),
      );
      expect(
        tester.getSize(find.byIcon(Icons.pause_rounded)),
        const Size(24, 20),
      );
    });

    testWidgets('grows the space reserved for the pause button', (
      tester,
    ) async {
      await tester.pumpWidget(app(scale: 2));

      final icon = tester.widget<Icon>(find.byIcon(Icons.pause_rounded));
      expect(icon.size, 32);
      final plate = backplates(tester).first;
      expect(plate.right, lessThanOrEqualTo(320 - 48));
    });

    testWidgets('holds text scales above 200% at 200%', (tester) async {
      await tester.pumpWidget(app(scale: 2));
      final twice = tester.getSize(chart());

      await tester.pumpWidget(app(scale: 3));

      expect(tester.getSize(chart()), twice);
    });
  });
}
