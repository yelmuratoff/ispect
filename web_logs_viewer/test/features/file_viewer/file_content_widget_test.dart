import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web_logs_viewer/src/core/models/models.dart';
import 'package:web_logs_viewer/src/core/utils/file_type_detector.dart';
import 'package:web_logs_viewer/src/features/file_viewer/presentation/widgets/file_content_widget.dart';

void main() {
  group('FileContentWidget', () {
    testWidgets('shows the size of the loaded content', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FileContentWidget(
              content: 'héllo',
              file: const MockFile(content: 'héllo', fileName: 'notes.txt'),
              inspection: const FileInspection(
                type: (displayName: 'Text', mimeType: 'text/plain'),
              ),
            ),
          ),
        ),
      );

      expect(find.text('File Size: 6 B'), findsOneWidget);
    });

    const report =
        '{"logs":[],"report":{"version":1,'
        '"createdAt":"2026-01-01T00:00:00.000","from":null,'
        '"whatHappened":"<script>x</script> [a](https://example.com)",'
        '"expected":"","steps":[]}}';
    const session = '{"logs":[],"metadata":{"platform":"ispect"}}';
    const sessionWithLogs =
        '{"logs":[{"message":"kept entry","time":"2026-01-01T00:00:00.000"}],'
        '"metadata":{"platform":"ispect"}}';
    const replayReport =
        '{"logs":[],"report":{"version":1,'
        '"createdAt":"2026-01-01T00:00:00.000","from":null,'
        '"whatHappened":"Broken","expected":"","steps":[],'
        '"frames":[{"time":"2026-01-01T00:00:00.000","png":'
        '"iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwAD'
        'hgGAWjR9awAAAABJRU5ErkJggg=="}]}}';

    Future<void> pumpContent(
      WidgetTester tester,
      String content,
      Size size,
    ) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ISpectScopeController(
          model: ISpectScopeModel(isISpectEnabled: true),
          child: MaterialApp(
            localizationsDelegates: ISpectLocalization.localizationDelegates,
            supportedLocales: ISpectLocalization.supportedLocales,
            home: Scaffold(
              body: FileContentWidget(
                content: content,
                file: MockFile(content: content, fileName: 'file.json'),
                inspection: inspectFileContent(content, 'file.json'),
              ),
            ),
          ),
        ),
      );
    }

    for (final size in const [Size(360, 800), Size(1200, 900)]) {
      group('at ${size.width.toInt()} px', () {
        testWidgets('opens a report as plain text', (tester) async {
          await pumpContent(tester, report, size);

          expect(
            find.widgetWithText(OutlinedButton, 'View in JSON Viewer'),
            findsOneWidget,
          );
          await tester.tap(find.widgetWithText(FilledButton, 'Open report'));
          await tester.pumpAndSettle();

          expect(find.byType(ISpectSessionScreen), findsOneWidget);
          expect(
            find.text('<script>x</script> [a](https://example.com)'),
            findsOneWidget,
          );
        });

        testWidgets('opens a report with frames on the player', (tester) async {
          await pumpContent(tester, replayReport, size);

          await tester.tap(find.widgetWithText(FilledButton, 'Open report'));
          await tester.pumpAndSettle();

          expect(find.byType(ISpectSessionScreen), findsOneWidget);
          expect(find.byTooltip('Play'), findsOneWidget);
          expect(find.byType(Slider), findsOneWidget);
          expect(tester.takeException(), isNull);
        });

        testWidgets('offers to open a session without a report', (
          tester,
        ) async {
          await pumpContent(tester, session, size);

          expect(
            find.widgetWithText(FilledButton, 'Open session'),
            findsOneWidget,
          );
        });

        testWidgets('opens the log screen of a session', (tester) async {
          await pumpContent(tester, sessionWithLogs, size);

          await tester.tap(find.widgetWithText(FilledButton, 'Open session'));
          await tester.pumpAndSettle();

          expect(
            find.descendant(
              of: find.byType(ISpectSessionScreen),
              matching: find.textContaining('kept entry', findRichText: true),
            ),
            findsWidgets,
          );
          expect(tester.takeException(), isNull);
        });

        testWidgets('keeps other JSON as it was', (tester) async {
          await pumpContent(tester, '{"a":1}', size);

          expect(
            find.widgetWithText(FilledButton, 'View in JSON Viewer'),
            findsOneWidget,
          );
          expect(find.textContaining('Open '), findsNothing);
        });
      });
    }
  });
}
