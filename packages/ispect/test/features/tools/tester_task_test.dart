import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/controls/controls_screen.dart';
import 'package:ispect/src/features/display/display_overrides_screen.dart';
import 'package:ispect/src/features/tools/presentation/screens/tools_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = ISpectGeneratedLocalizationEn();

  setUp(() {
    ISpect.initialize(
      ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false)),
    );
  });
  tearDown(ISpect.dispose);

  Finder identified(String identifier) => find.byWidgetPredicate(
    (widget) =>
        widget is Semantics && widget.properties.identifier == identifier,
  );

  Offset stashedTab(WidgetTester tester, Size size) {
    final host = tester.renderObject(
      find.byWidgetPredicate((w) => w.runtimeType.toString() == 'PanelHost'),
    );
    bool isInPanel(Object target) {
      var node = target is RenderObject ? target : null;
      while (node != null) {
        if (identical(node, host)) return true;
        node = node.parent;
      }
      return false;
    }

    final x = size.width - 10;
    final rows = <double>[];
    for (var y = 0.0; y < size.height; y += 4) {
      final result = HitTestResult();
      WidgetsBinding.instance.hitTestInView(
        result,
        Offset(x, y),
        tester.view.viewId,
      );
      if (result.path.any((entry) => isInPanel(entry.target))) rows.add(y);
    }
    return Offset(x, (rows.first + rows.last) / 2);
  }

  Future<void> openEntry(WidgetTester tester, String identifier) async {
    await tester.scrollUntilVisible(
      identified(identifier),
      100,
      scrollable: find
          .descendant(
            of: find.byType(ToolsScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(identified(identifier));
    await tester.pumpAndSettle();
  }

  Future<void> goBack(WidgetTester tester, Type screen) async {
    Navigator.of(tester.element(find.byType(screen))).pop();
    await tester.pumpAndSettle();
  }

  for (final (size, textScale) in [
    (const Size(360, 780), 2.0),
    (const Size(1200, 800), 1.0),
  ]) {
    testWidgets('a tester switches a flag and the text size and resets both '
        'at ${size.width.toInt()} px', (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      var newCheckout = false;
      late TextScaler hostScaler;

      await tester.pumpWidget(
        ISpectScopeController(
          model: ISpectScopeModel(isISpectEnabled: true),
          child: MaterialApp(
            localizationsDelegates: ISpectLocalization.localizationDelegates,
            supportedLocales: ISpectLocalization.supportedLocales,
            builder: (_, child) => ISpectBuilder.wrap(
              options: ISpectOptions(
                displayOverrides: true,
                controls: [
                  ISpectToggleControl(
                    id: 'new_checkout',
                    label: 'New checkout',
                    read: () => newCheckout,
                    write: (value) => newCheckout = value,
                  ),
                ],
              ),
              child: child!,
            ),
            home: Builder(
              builder: (context) {
                hostScaler = MediaQuery.textScalerOf(context);
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tapAt(stashedTab(tester, size));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();

      await openEntry(tester, 'ispect-tools-controls');
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      await goBack(tester, ControlsScreen);

      await openEntry(tester, 'ispect-tools-display');
      final chip = identified('ispect-tools-display-text-size-130');
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
      await goBack(tester, DisplayOverridesScreen);

      expect(newCheckout, isTrue);
      expect(hostScaler.scale(10), 13);

      await tester.tap(find.text(l10n.resetAll));
      await tester.pumpAndSettle();

      expect(newCheckout, isFalse);
      expect(hostScaler.scale(10), 10 * textScale);
      expect(
        SessionSteps.of(
          ISpect.logger.history,
        ).where((step) => step.kind == SessionStepKind.change),
        hasLength(4),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
