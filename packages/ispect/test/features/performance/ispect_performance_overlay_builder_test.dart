import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/performance/src/builder.dart';
import 'package:ispect/src/features/performance/src/overlay.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_ispect.dart';

void main() {
  group('ISpectPerformanceOverlayBuilder', () {
    for (final enabled in [false, true]) {
      testWidgets(
        'keeps the host text direction when tracking enabled is $enabled',
        (tester) async {
          TextDirection? hostDirection;
          await tester.pumpWidget(
            appShell(
              Directionality(
                textDirection: TextDirection.rtl,
                child: ISpectPerformanceOverlayBuilder(
                  isPerformanceTrackingEnabled: enabled,
                  child: Builder(
                    builder: (context) {
                      hostDirection = Directionality.of(context);
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ),
            ),
          );

          expect(hostDirection, TextDirection.rtl);
        },
      );
    }

    testWidgets('takes the ISpectTheme colors', (tester) async {
      const card = Color(0xFF203040);
      const foreground = Color(0xFFFFEEDD);
      await tester.pumpWidget(
        ISpectScopeController(
          model: ISpectScopeModel(
            isISpectEnabled: true,
            theme: const ISpectTheme(
              card: ISpectDynamicColor(dark: card, light: card),
              foreground: ISpectDynamicColor(
                dark: foreground,
                light: foreground,
              ),
            ),
          ),
          child: MaterialApp(
            builder: (_, child) => ISpectPerformanceOverlayBuilder(
              isPerformanceTrackingEnabled: true,
              child: child!,
            ),
            home: const Scaffold(),
          ),
        ),
      );

      final overlay = tester.widget<ISpectPerformanceOverlay>(
        find.byType(ISpectPerformanceOverlay),
      );
      expect(overlay.backgroundColor.withValues(alpha: 1), card);
      expect(overlay.textColor, foreground);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('lets taps through to the app below', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        ISpectScopeController(
          model: ISpectScopeModel(isISpectEnabled: true),
          child: MaterialApp(
            builder: (_, child) => ISpectPerformanceOverlayBuilder(
              isPerformanceTrackingEnabled: true,
              child: child!,
            ),
            home: Scaffold(
              appBar: AppBar(
                leading: IconButton(
                  onPressed: () => taps++,
                  icon: const Icon(Icons.arrow_back),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));

      await tester.tapAt(tester.getCenter(find.byIcon(Icons.arrow_back)));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 5));

      expect(taps, 1);
    });

    testWidgets('provides left-to-right when no direction is inherited', (
      tester,
    ) async {
      TextDirection? hostDirection;
      await tester.pumpWidget(
        ISpectScopeController(
          model: ISpectScopeModel(isISpectEnabled: true),
          child: MediaQuery(
            data: const MediaQueryData(size: Size(800, 600)),
            child: ISpectPerformanceOverlayBuilder(
              isPerformanceTrackingEnabled: true,
              child: Builder(
                builder: (context) {
                  hostDirection = Directionality.maybeOf(context);
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(hostDirection, TextDirection.ltr);
    });
  });
}
