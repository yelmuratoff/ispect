import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/widgets/ispect_reveal.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_ispect.dart';

void main() {
  Future<void> pumpReveal(WidgetTester tester, {required bool isExpanded}) =>
      tester.pumpWidget(
        appShell(
          Align(
            alignment: Alignment.topCenter,
            child: ISpectReveal(
              isExpanded: isExpanded,
              builder: (_) => const SizedBox(height: 100, child: Text('body')),
            ),
          ),
        ),
      );

  double height(WidgetTester tester) =>
      tester.getSize(find.byType(ISpectReveal)).height;

  testWidgets('content slides open and leaves the tree once it is folded', (
    tester,
  ) async {
    await pumpReveal(tester, isExpanded: false);
    expect(find.text('body'), findsNothing);
    expect(height(tester), 0);

    await pumpReveal(tester, isExpanded: true);
    await tester.pump(ISpectMotion.short ~/ 2);
    expect(height(tester), inExclusiveRange(0, 100));
    await tester.pumpAndSettle();
    expect(height(tester), 100);

    await pumpReveal(tester, isExpanded: false);
    await tester.pump(ISpectMotion.short ~/ 2);
    expect(find.text('body'), findsOneWidget);
    expect(height(tester), inExclusiveRange(0, 100));
    await tester.pumpAndSettle();
    expect(find.text('body'), findsNothing);
    expect(height(tester), 0);
  });

  testWidgets('content that starts open shows without movement', (
    tester,
  ) async {
    await pumpReveal(tester, isExpanded: true);

    expect(height(tester), 100);
    expect(tester.hasRunningAnimations, isFalse);
  });

  for (final (name, features) in const [
    ('Remove animations', FakeAccessibilityFeatures(disableAnimations: true)),
    ('iOS Reduce Motion', FakeAccessibilityFeatures(reduceMotion: true)),
  ]) {
    testWidgets('with $name content opens and folds at once', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = features;
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );

      await pumpReveal(tester, isExpanded: false);
      await pumpReveal(tester, isExpanded: true);
      expect(height(tester), 100);

      await pumpReveal(tester, isExpanded: false);
      await tester.pump();
      expect(find.text('body'), findsNothing);
      expect(height(tester), 0);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }
}
