import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/error_summary_screen.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/logs_screen.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_detail_view.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/http_logs.dart';

void main() {
  final l10n = ISpectGeneratedLocalizationEn();
  final start = DateTime(2026, 1, 1, 12);
  late ISpectLogger logger;

  setUp(() {
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    ISpect.initialize(logger);
    addTearDown(ISpect.dispose);
    logger.clearHistory();
  });

  ISpectLogData error(String text, int seconds, {String? id}) => ISpectLogData(
    text,
    id: id,
    time: start.add(Duration(seconds: seconds)),
    key: ISpectLogType.error.key,
    logLevel: LogLevel.error,
  );

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    Size size = const Size(390, 844),
    double textScale = 1,
    Locale? locale,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ISpectScopeController(
        model: ISpectScopeModel(isISpectEnabled: true),
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: ISpectLocalization.localizationDelegates,
          supportedLocales: ISpectLocalization.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder row(int index) => find.byWidgetPredicate(
    (widget) =>
        widget is Semantics &&
        widget.properties.identifier == 'ispect-error-group-$index',
  );

  String openedLog(WidgetTester tester) =>
      tester.widget<LogDetailView>(find.byType(LogDetailView)).activeData.id;

  testWidgets('the log viewer menu opens the errors of the session it shows', (
    tester,
  ) async {
    logger.logData(error('live failure', 1));
    await pump(
      tester,
      LogsScreen(
        options: const ISpectOptions(),
        logs: [error('saved failure', 1), error('saved failure', 2)],
      ),
    );

    await tester.tap(find.byIcon(Icons.more_horiz_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.errorSummary));
    await tester.pumpAndSettle();

    final summary = find.byType(ErrorSummaryScreen);
    Finder shown(String text) =>
        find.descendant(of: summary, matching: find.text(text));
    expect(shown('saved failure'), findsOneWidget);
    expect(shown('×2'), findsOneWidget);
    expect(shown('live failure'), findsNothing);
  });

  testWidgets('a repeated error shows when it first and last happened', (
    tester,
  ) async {
    await pump(
      tester,
      ErrorSummaryScreen(logs: [error('failed', 1), error('failed', 65)]),
    );

    expect(find.text(l10n.errorFirstSeen('12:00:01')), findsOneWidget);
    expect(find.text(l10n.errorLastSeen('12:01:05')), findsOneWidget);
  });

  testWidgets('times carry the date when an error spans several days', (
    tester,
  ) async {
    await pump(
      tester,
      ErrorSummaryScreen(logs: [error('failed', 0), error('failed', 86400)]),
    );

    expect(
      find.text(l10n.errorFirstSeen('01.01.2026 12:00:00')),
      findsOneWidget,
    );
    expect(
      find.text(l10n.errorLastSeen('02.01.2026 12:00:00')),
      findsOneWidget,
    );
  });

  testWidgets('an error that happened once opens its log', (tester) async {
    await pump(
      tester,
      ErrorSummaryScreen(logs: [error('failed', 1, id: 'ONLY')]),
    );

    await tester.tap(row(0));
    await tester.pumpAndSettle();

    expect(openedLog(tester), 'ONLY');
  });

  testWidgets('an error that happened once shows its time without a label', (
    tester,
  ) async {
    await pump(tester, ErrorSummaryScreen(logs: [error('failed', 1)]));

    expect(find.text('12:00:01'), findsOneWidget);
    expect(find.text(l10n.errorLastSeen('12:00:01')), findsNothing);
  });

  testWidgets('a picked occurrence opens even if the errors were reordered', (
    tester,
  ) async {
    logger
      ..logData(error('alpha failed', 1, id: 'ALPHA-1'))
      ..logData(error('alpha failed', 2, id: 'ALPHA-2'))
      ..logData(error('beta failed', 3, id: 'BETA-1'))
      ..logData(error('beta failed', 4, id: 'BETA-2'));
    await pump(tester, const ErrorSummaryScreen());
    await tester.tap(row(0));
    await tester.pumpAndSettle();

    logger.logData(error('alpha failed', 5, id: 'ALPHA-3'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('#1'));
    await tester.pumpAndSettle();

    expect(openedLog(tester), 'BETA-1');
  });

  testWidgets('a failed request opens with the request it answers', (
    tester,
  ) async {
    await pump(
      tester,
      ErrorSummaryScreen(logs: httpLogs('1', statusCode: 503)),
    );

    await tester.tap(row(0));
    await tester.pumpAndSettle();

    expect(openedLog(tester), 'RESPONSE-1');
    final detail = tester.widget<LogDetailView>(find.byType(LogDetailView));
    expect(detail.correlatedLog?.id, 'REQUEST-1');
  });

  testWidgets('a repeated error lets you pick which occurrence to open', (
    tester,
  ) async {
    await pump(
      tester,
      ErrorSummaryScreen(
        logs: [
          error('failed', 1, id: 'FIRST'),
          error('failed', 2, id: 'SECOND'),
        ],
      ),
    );

    await tester.tap(row(0));
    await tester.pumpAndSettle();
    expect(find.text(l10n.errorCount(2)), findsOneWidget);

    await tester.tap(find.text('#1'));
    await tester.pumpAndSettle();

    expect(openedLog(tester), 'FIRST');
  });

  testWidgets('new errors join the summary while it is open', (tester) async {
    logger.logData(error('failed', 1));
    await pump(tester, const ErrorSummaryScreen());
    expect(find.text('×2'), findsNothing);

    logger.logData(error('failed', 2));
    await tester.pumpAndSettle();

    expect(find.text('×2'), findsOneWidget);
  });

  testWidgets('a cause keeps its place while the summary is open', (
    tester,
  ) async {
    logger
      ..logData(error('first', 1))
      ..logData(error('first', 2))
      ..logData(error('second', 3));
    await pump(tester, const ErrorSummaryScreen());

    for (var i = 4; i < 7; i++) {
      logger.logData(error('second', i));
    }
    await tester.pumpAndSettle();

    expect(find.text('×4'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('first')).dy,
      lessThan(tester.getTopLeft(find.text('second')).dy),
    );
  });

  testWidgets('a session without errors says so', (tester) async {
    await pump(tester, ErrorSummaryScreen(logs: httpLogs('1')));

    expect(find.text(l10n.noErrors), findsOneWidget);
  });

  testWidgets('a row reads its error, count and times to a screen reader', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      ErrorSummaryScreen(logs: [error('failed', 1), error('failed', 2)]),
    );

    expect(
      find.bySemanticsLabel(
        'failed, 2 errors, First: 12:00:01, Last: 12:00:02',
      ),
      findsOneWidget,
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('fits a 320 px phone at 200% text in every language', (
    tester,
  ) async {
    final logs = [
      for (var i = 0; i < 1200; i++)
        error(
          'DioException [connection timeout]: The request connection took '
          'longer than 0:00:30.000000 and it was aborted.',
          i * 100,
        ),
      ...httpLogs(
        '1',
        method: 'DELETE',
        url: 'https://gateway.staging.example.com/v1/customers/4821/addresses',
        statusCode: 503,
      ),
    ];
    for (final locale in ISpectLocalization.supportedLocales.where(
      GlobalMaterialLocalizations.delegate.isSupported,
    )) {
      for (final home in [
        ErrorSummaryScreen(key: ValueKey(locale), logs: logs),
        ErrorSummaryScreen(key: ValueKey('empty $locale'), logs: const []),
      ]) {
        await pump(
          tester,
          home,
          size: const Size(320, 568),
          textScale: 2,
          locale: locale,
        );
        expect(tester.takeException(), isNull, reason: '$locale');
      }
    }
  });
}
