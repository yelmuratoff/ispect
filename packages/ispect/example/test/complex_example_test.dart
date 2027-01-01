import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect_example/complex_example.dart';
import 'package:ispect_example/src/demo/demo_app_tools.dart';
import 'package:ispect_native/ispect_native.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the way to the bug is recorded for the report', (tester) async {
    ISpect.initialize(
      ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false)),
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MyApp(native: ISpectNative(), preferences: DemoPreferences()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('home-open-checkout')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('checkout-pay')));
    await tester.pumpAndSettle();

    final messages = ISpect.logger.history.map((log) => log.message ?? '');
    expect(messages, contains(contains('home-open-checkout')));
    expect(messages, contains(contains('checkout-pay')));
    expect(find.textContaining('did not go through'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('checkout-report-bug')));
    await tester.pumpAndSettle();

    expect(find.text('What went wrong?'), findsOneWidget);
    expect(
      find.bySemanticsIdentifier('ispect-bug-report-about'),
      findsOneWidget,
    );
  });
}
