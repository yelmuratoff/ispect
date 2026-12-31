import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/services/error_summary_service.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/repeated_logs_sheet.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/pump_ispect.dart';

void main() {
  testWidgets('jumping to the oldest of many errors builds only the rows near '
      'it', (tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final group = ErrorSummaryService().summarize([
      for (var index = 0; index < 2000; index++)
        ISpectLogData(
          'failed',
          time: DateTime(2026).add(Duration(seconds: index)),
          key: ISpectLogType.error.key,
          logLevel: LogLevel.error,
        ),
    ]).single;
    final builtTimes = <DateTime>{};
    late BuildContext context;
    await tester.pumpWidget(
      appShell(
        Builder(
          builder: (builderContext) {
            context = builderContext;
            return const SizedBox();
          },
        ),
      ),
    );
    showErrorOccurrencesSheet(
      context,
      group: group,
      timeOf: (occurrence) {
        builtTimes.add(occurrence.time);
        return '${occurrence.time}';
      },
    ).ignore();
    await tester.pumpAndSettle();
    expect(find.text('#2000'), findsOneWidget);

    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).last)
        .position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();

    expect(find.text('#1'), findsOneWidget);
    expect(builtTimes.length, lessThan(200));
  });
}
