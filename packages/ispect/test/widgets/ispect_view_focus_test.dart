import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const firstKey = Key('first');
  const secondKey = Key('second');

  Widget app(Widget home) => MaterialApp(
    localizationsDelegates: ISpectLocalizations.delegate(),
    builder: (_, child) => ISpectBuilder.wrap(child: child!),
    home: Scaffold(body: home),
  );

  FocusNode focusOf(WidgetTester tester, Key key) =>
      Focus.of(tester.element(find.byKey(key)));

  Future<void> focusView(
    WidgetTester tester, {
    ViewFocusState state = ViewFocusState.focused,
    ViewFocusDirection direction = ViewFocusDirection.forward,
  }) async {
    tester.binding.handleViewFocusChanged(
      ViewFocusEvent(
        viewId: tester.view.viewId,
        state: state,
        direction: direction,
      ),
    );
    await tester.pump();
  }

  group('ISpectBuilder focus', () {
    for (final direction in [
      ViewFocusDirection.forward,
      ViewFocusDirection.backward,
    ]) {
      testWidgets(
        'stays on the host when ${direction.name} view focus comes before '
        'the first layout',
        (tester) async {
          await tester.pumpWidget(
            app(const Text('home', key: firstKey)),
            phase: EnginePhase.build,
          );

          await focusView(tester, direction: direction);

          expect(tester.takeException(), isNull);
          final hostScope = FocusScope.of(tester.element(find.byKey(firstKey)));
          expect(hostScope.hasFocus, isTrue);
        },
      );
    }

    testWidgets('returns to the host field when the view regains focus', (
      tester,
    ) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(app(TextField(focusNode: node, autofocus: true)));
      await tester.pump();
      expect(node.hasPrimaryFocus, isTrue);

      await focusView(
        tester,
        state: ViewFocusState.unfocused,
        direction: ViewFocusDirection.undefined,
      );
      expect(node.hasPrimaryFocus, isFalse);

      await focusView(tester);
      expect(node.hasPrimaryFocus, isTrue);
    });

    testWidgets('moves through the host in reading order', (tester) async {
      await tester.pumpWidget(
        app(
          Row(
            textDirection: TextDirection.rtl,
            children: [
              TextButton(
                onPressed: () {},
                child: const Text('second', key: secondKey),
              ),
              TextButton(
                onPressed: () {},
                child: const Text('first', key: firstKey),
              ),
            ],
          ),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focusOf(tester, firstKey).hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focusOf(tester, secondKey).hasPrimaryFocus, isTrue);
    });
  });
}
