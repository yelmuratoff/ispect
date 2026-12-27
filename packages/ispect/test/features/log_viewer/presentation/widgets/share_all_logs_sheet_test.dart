import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/models/export_format.dart';
import 'package:ispect/src/common/observers/transition.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/navigation_flow/actions_sheet.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/share_all_logs_sheet.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/share_log_bottom_sheet.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/pump_ispect.dart';

void main() {
  final en = ISpectGeneratedLocalizationEn();
  late ISpectLogger logger;

  setUp(() {
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    ISpect.initialize(logger, force: true);
  });

  tearDown(ISpect.dispose);

  void logRequest() {
    logger
      ..httpRequest(
        source: 'test',
        operation: 'GET',
        target: 'https://api.example.com/users',
        correlationId: 'req-1',
        meta: {
          NetworkJsonKeys.requestData: {
            NetworkJsonKeys.headers: {'authorization': 'Bearer raw-secret'},
          },
        },
      )
      ..httpResponse(
        source: 'test',
        operation: 'GET',
        target: 'https://api.example.com/users',
        correlationId: 'req-1',
        duration: const Duration(milliseconds: 80),
        meta: {NetworkJsonKeys.statusCode: 200},
      );
  }

  Future<void> open(
    WidgetTester tester,
    Future<void> Function(BuildContext context) show,
  ) async {
    await tester.pumpWidget(
      appShell(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => show(context),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('offers HAR when the logs contain an HTTP request', (
    tester,
  ) async {
    logRequest();
    await open(tester, const ISpectShareAllLogsBottomSheet().show);

    await tester.tap(find.text('HAR'));
    await tester.pumpAndSettle();

    expect(find.text(en.exportFormatHarHint), findsOneWidget);
  });

  testWidgets('does not offer HAR for logs without HTTP requests', (
    tester,
  ) async {
    logger.info('no network');
    await open(tester, const ISpectShareAllLogsBottomSheet().show);

    expect(find.text('CSV'), findsOneWidget);
    expect(find.text('HAR'), findsNothing);
  });

  testWidgets('does not offer HAR for a single log', (tester) async {
    logRequest();
    final data = logger.history.first.toExportJson(redactionActive: true);
    await open(
      tester,
      ISpectShareLogBottomSheet(data: data, truncatedData: data).show,
    );

    expect(find.text('CSV'), findsOneWidget);
    expect(find.text('HAR'), findsNothing);
  });

  testWidgets('does not offer HAR for a navigation flow', (tester) async {
    await open(
      tester,
      const ISpectNavigationFlowActionsSheet(
        log: null,
        transition: null,
        items: <RouteTransition>[],
      ).show,
    );

    expect(find.text('CSV'), findsOneWidget);
    expect(find.text('HAR'), findsNothing);
  });

  test('joins a request with its response in one masked HAR entry', () async {
    logRequest();
    logger.info('not a request');

    final content = await buildLogsExportContent(
      ExportFormat.har,
      logs: logger.history,
    );

    expect(content, isNot(contains('raw-secret')));
    final document = jsonDecode(content) as Map<String, dynamic>;
    final log = document['log'] as Map<String, dynamic>;
    final entry =
        (log['entries'] as List<dynamic>).single as Map<String, dynamic>;
    expect(entry['time'], 80);
    expect((entry['response'] as Map<String, dynamic>)['status'], 200);
  });
}
