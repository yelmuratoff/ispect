import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_ispect.dart';

void main() {
  group('ISpectLogsScreen', () {
    late ISpectLogger logger;

    setUp(() {
      logger = ISpectLogger(
        options: ISpectLoggerOptions(useConsoleLogs: false),
      );
      ISpect.initialize(logger);
    });
    tearDown(ISpect.dispose);

    testWidgets('shows entries added to the logger after it opens', (
      tester,
    ) async {
      if (!kISpectEnabled) return;
      await tester.pumpWidget(appShell(const ISpectLogsScreen(title: 'App')));
      await tester.pumpAndSettle();
      expect(find.textContaining('order sync failed'), findsNothing);

      logger.logData(
        ISpectLogData('order sync failed', logLevel: LogLevel.error),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('order sync failed'), findsWidgets);
      expect(find.text('App'), findsOneWidget);
    });

    testWidgets('tapping the header error count lists only errors until it '
        'is tapped again', (tester) async {
      if (!kISpectEnabled) return;
      logger
        ..logData(ISpectLogData('cache warmed', logLevel: LogLevel.info))
        ..logData(ISpectLogData('slow frame', logLevel: LogLevel.warning))
        ..logData(ISpectLogData('order sync failed', logLevel: LogLevel.error));
      await tester.pumpWidget(appShell(const ISpectLogsScreen(title: 'App')));
      await tester.pumpAndSettle();
      Finder errorCount() =>
          find.bySemanticsIdentifier('ispect-logs-error-filter');

      await tester.tap(errorCount());
      await tester.pumpAndSettle();

      expect(find.textContaining('order sync failed'), findsWidgets);
      expect(find.textContaining('cache warmed'), findsNothing);
      expect(find.textContaining('slow frame'), findsNothing);
      expect(
        tester.getSemantics(errorCount()),
        isSemantics(label: '1 error', isToggled: true),
      );

      await tester.tap(errorCount());
      await tester.pumpAndSettle();

      expect(find.textContaining('cache warmed'), findsWidgets);
      expect(find.textContaining('slow frame'), findsWidgets);
      expect(
        tester.getSemantics(errorCount()),
        isSemantics(label: '1 error', isToggled: false),
      );
    });

    testWidgets('offers no back button when there is nothing to go back to', (
      tester,
    ) async {
      if (!kISpectEnabled) return;
      await tester.pumpWidget(appShell(const ISpectLogsScreen()));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Back'), findsNothing);
    });

    testWidgets('offers a back button when opened over another screen', (
      tester,
    ) async {
      if (!kISpectEnabled) return;
      await tester.pumpWidget(appShell(const SizedBox()));
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(builder: (_) => const ISpectLogsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('Back'), findsOneWidget);
    });
  });
}
