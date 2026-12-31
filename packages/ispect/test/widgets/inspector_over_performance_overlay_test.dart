import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect_layout/ispect_layout.dart';
import 'package:material_ui/material_ui.dart';

const _targetKey = ValueKey('target');
const _appButtonKey = ValueKey('app-button');

void main() {
  group('Performance overlay under the inspector', () {
    late BuildContext appContext;
    late int taps;

    Widget app({bool enabled = true}) => MaterialApp(
      localizationsDelegates: ISpectLocalization.localizationDelegates,
      builder: (_, child) =>
          ISpectBuilder.wrap(isISpectEnabled: enabled, child: child!),
      home: Scaffold(
        body: Builder(
          builder: (context) {
            appContext = context;
            return Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 40,
                  child: TextButton(
                    key: _appButtonKey,
                    onPressed: () => taps++,
                    child: const Text('app'),
                  ),
                ),
                const Align(
                  alignment: Alignment.bottomCenter,
                  child: SizedBox(
                    key: _targetKey,
                    width: 200,
                    height: 120,
                    child: ColoredBox(color: Color(0xFF334455)),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );

    setUp(() => taps = 0);

    Future<void> showOverlay(WidgetTester tester) async {
      ISpect.read(appContext).togglePerformanceTracking();
      await tester.pump();
    }

    Future<void> inspectTarget(WidgetTester tester) async {
      tester
          .state<InspectorState>(find.byType(Inspector))
          .controller
          .setMode(InspectorMode.inspector);
      await tester.pump();
      await tester.tapAt(tester.getCenter(find.byKey(_targetKey)));
      await tester.pump(const Duration(milliseconds: 500));
    }

    Future<void> tearDownApp(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 5));
    }

    List<RenderObject> paintOrder(WidgetTester tester) {
      final order = <RenderObject>[];
      void visit(RenderObject object) {
        order.add(object);
        object.visitChildren(visit);
      }

      visit(tester.binding.renderViews.first);
      return order;
    }

    testWidgets('keeps the details panel header above the overlay', (
      tester,
    ) async {
      if (!kISpectEnabled) return;

      await tester.pumpWidget(app());
      await showOverlay(tester);
      await inspectTarget(tester);

      final copy = find.bySemanticsIdentifier(
        'ispect-inspector-copy-render-tree',
      );
      final chart = find
          .descendant(
            of: find.bySemanticsLabel('Performance overlay'),
            matching: find.byType(CustomPaint),
          )
          .first;
      expect(
        tester.getRect(chart).overlaps(tester.getRect(copy)),
        isTrue,
        reason: 'the panel header and the overlay must share screen space',
      );
      expect(
        find
            .descendant(of: copy, matching: find.byType(IconButton))
            .hitTestable(),
        findsOneWidget,
      );
      final order = paintOrder(tester);
      expect(
        order.indexOf(tester.renderObject(chart)),
        lessThan(order.indexOf(tester.renderObject(copy))),
      );
      await tearDownApp(tester);
    });

    testWidgets('leaves the overlay out of the colour picker capture', (
      tester,
    ) async {
      if (!kISpectEnabled) return;

      await tester.pumpWidget(app());
      await showOverlay(tester);

      final boundary = tester
          .state<InspectorState>(find.byType(Inspector))
          .controller
          .repaintBoundaryKey;
      expect(
        find.descendant(
          of: find.byKey(boundary),
          matching: find.byIcon(Icons.pause_rounded),
        ),
        findsNothing,
      );
      await tearDownApp(tester);
    });

    testWidgets('pauses when uncovered and lets other taps through', (
      tester,
    ) async {
      if (!kISpectEnabled) return;

      await tester.pumpWidget(app());
      await showOverlay(tester);

      await tester.tapAt(tester.getCenter(find.byKey(_appButtonKey)));
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pump();

      expect(taps, 1);
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      await tearDownApp(tester);
    });

    testWidgets('survives hiding ISpect with its state', (tester) async {
      if (!kISpectEnabled) return;

      await tester.pumpWidget(app());
      final appElement = tester.element(find.byKey(_targetKey));
      await showOverlay(tester);
      await tester.tap(find.byIcon(Icons.pause_rounded));
      await tester.pump();

      await tester.pumpWidget(app(enabled: false));
      await tester.pump();
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);

      await tester.pumpWidget(app());
      await tester.pump();
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      expect(tester.element(find.byKey(_targetKey)), same(appElement));
      await tearDownApp(tester);
    });
  });
}
