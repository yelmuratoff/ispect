import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/day_launches_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/pump_ispect.dart';

const _launchA = '01JAAAAAAAAAAAAAAAAAAAAAAA';
const _launchB = '01JBBBBBBBBBBBBBBBBBBBBBBB';

ISpectLogData _log(String launchId, int hour) => ISpectLogData(
  'entry',
  time: DateTime(2024, 3, 2, hour),
  additionalData: {TraceKeys.sessionId: launchId},
);

void main() {
  final logs = [_log(_launchA, 9), _log(_launchB, 14)];

  Widget screen(Map<String, LaunchEnd> ends) => DayLaunchesScreen(
    date: DateTime(2024, 3, 2),
    dayLogs: logs,
    launches: LaunchLogs.groupByLaunch(logs),
    ends: ends,
  );

  Map<String, LaunchEnd> endOfB(LaunchEndKind kind) => {
    _launchB: LaunchEnd(
      kind: kind,
      endedAt: DateTime(2024, 3, 2, 14),
      launchId: _launchB,
    ),
  };

  group('DayLaunchesScreen ends', () {
    const labels = {
      LaunchEndKind.notResponding: 'Stopped responding (ANR)',
      LaunchEndKind.watchdog: 'Stopped by the system watchdog',
      LaunchEndKind.crash: 'Crashed',
      LaunchEndKind.nativeCrash: 'Crashed in native code',
      LaunchEndKind.lowMemory: 'Killed: low memory',
      LaunchEndKind.killed: 'Killed by the system',
    };

    for (final MapEntry(key: kind, value: label) in labels.entries) {
      testWidgets('names ${kind.id} only on its launch', (tester) async {
        await tester.pumpWidget(appShell(screen(endOfB(kind))));
        await tester.pumpAndSettle();

        expect(find.text(label), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('ispect-launch-$_launchB')),
            matching: find.text(label),
          ),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
      });
    }

    for (final width in [360.0, 1200.0]) {
      for (final mode in [ISpectThemeMode.light, ISpectThemeMode.dark]) {
        testWidgets('fits $width px at 200% text in ${mode.name}', (
          tester,
        ) async {
          tester.view
            ..devicePixelRatio = 1
            ..physicalSize = Size(width, 800);
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

          await tester.pumpWidget(
            appShell(
              screen(endOfB(LaunchEndKind.watchdog)),
              theme: ISpectTheme(themeMode: mode),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text('Stopped by the system watchdog'), findsOneWidget);
        });
      }
    }
  });
}
