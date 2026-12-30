import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/logs_screen.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_detail_view.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/timeline/network_timeline_view.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/timeline/repeated_requests_section.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/timeline/timeline_painters.dart';
import 'package:material_ui/material_ui.dart';

const _phone = Size(360, 800);
const _desktop = Size(1200, 900);

void main() {
  final l10n = ISpectGeneratedLocalizationEn();
  final t0 = DateTime(2026, 1, 1, 12);
  late ISpectLogger logger;
  late ISpectViewController controller;

  setUp(() {
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    ISpect.initialize(logger);
    addTearDown(ISpect.dispose);
    logger.clearHistory();
    controller = ISpectViewController();
    addTearDown(controller.dispose);
  });

  void logCall(
    String id, {
    required int startMs,
    int status = 200,
    String? path,
  }) {
    final isError = status >= 400;
    logger
      ..logData(
        ISpectLogData(
          'request $id',
          time: t0.add(Duration(milliseconds: startMs)),
          key: ISpectLogType.httpRequest.key,
          additionalData: <String, dynamic>{
            TraceKeys.category: TraceCategoryIds.network,
            TraceKeys.operation: 'GET',
            TraceKeys.target: 'https://api.example.com/${path ?? id}',
            TraceKeys.meta: <String, dynamic>{'requestId': id},
          },
        ),
      )
      ..logData(
        ISpectLogData(
          'response $id',
          time: t0.add(Duration(milliseconds: startMs + 100)),
          key: isError
              ? ISpectLogType.httpError.key
              : ISpectLogType.httpResponse.key,
          additionalData: <String, dynamic>{
            TraceKeys.category: TraceCategoryIds.network,
            TraceKeys.durationMs: 100,
            TraceKeys.meta: <String, dynamic>{
              'requestId': id,
              NetworkJsonKeys.statusCode: status,
            },
          },
        ),
      );
  }

  void logEvent(String key, String category, {int ms = 0}) => logger.logData(
    ISpectLogData(
      key,
      time: t0.add(Duration(milliseconds: ms)),
      key: key,
      additionalData: {TraceKeys.category: category},
    ),
  );

  void logFrame({int ms = 0}) =>
      logEvent('ws-received', TraceCategoryIds.ws, ms: ms);

  void logQuery({int ms = 0}) =>
      logEvent('db-query', TraceCategoryIds.db, ms: ms);

  Future<void> pumpScreen(
    WidgetTester tester, {
    Size size = _phone,
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const options = ISpectOptions();
    await tester.pumpWidget(
      ISpectScopeController(
        model: ISpectScopeModel(isISpectEnabled: true, options: options),
        child: MaterialApp(
          localizationsDelegates: ISpectLocalization.localizationDelegates,
          supportedLocales: ISpectLocalization.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: LogsScreen(options: options, controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> switchView(
    WidgetTester tester, {
    required String from,
    required String to,
  }) async {
    await tester.tap(find.byTooltip(l10n.logsViewCurrent(from)));
    await tester.pumpAndSettle();
    await tester.tap(find.text(to));
    await tester.pumpAndSettle();
  }

  Future<void> showTimeline(WidgetTester tester) =>
      switchView(tester, from: l10n.logsViewList, to: l10n.logsViewTimeline);

  Future<void> showList(WidgetTester tester) =>
      switchView(tester, from: l10n.logsViewTimeline, to: l10n.logsViewList);

  testWidgets('the filter and the open entry survive the switch', (
    tester,
  ) async {
    logCall('users', startMs: 0);
    logCall('orders', startMs: 200, status: 500);
    await pumpScreen(tester, size: _desktop);
    controller.addLogTypeKeyFilter(ISpectLogType.httpError.key);
    final open = logger.history.last;
    controller.openLogDetail(open);
    await tester.pumpAndSettle();

    await showTimeline(tester);

    expect(find.byType(NetworkTimelineRow), findsOneWidget);
    expect(controller.detailData, same(open));
    expect(find.byType(LogDetailView), findsOneWidget);

    await showList(tester);

    expect(find.byType(NetworkTimelineRow), findsNothing);
    expect(controller.filter.logTypeKeys, [ISpectLogType.httpError.key]);
    expect(controller.detailData, same(open));
  });

  testWidgets('search reaches every request that the list folds', (
    tester,
  ) async {
    logCall('orders', startMs: 0);
    logCall('first', startMs: 200, path: 'users');
    logCall('second', startMs: 400, path: 'users');
    await pumpScreen(tester, size: _desktop);
    await tester.enterText(find.byType(SearchBar), 'users');
    await tester.pump(const Duration(milliseconds: 301));
    await tester.pump(const Duration(milliseconds: 301));
    await tester.pumpAndSettle();
    expect(controller.searchMatchCount, 1);

    await showTimeline(tester);

    final finder = find.byType(NetworkTimelineRow);
    List<(String, bool, bool)> rows() => [
      for (final row in tester.widgetList<NetworkTimelineRow>(finder))
        (row.request.path, row.isMatch, row.isFocusedMatch),
    ];
    expect(controller.searchMatchCount, 2);
    expect(rows(), [
      ('/orders', false, false),
      ('/users', false, true),
      ('/users', true, false),
    ]);

    await tester.tap(find.byTooltip(l10n.nextMatch));
    await tester.pumpAndSettle();

    expect(controller.focusedMatchPosition, 2);
    expect(rows(), [
      ('/orders', false, false),
      ('/users', true, false),
      ('/users', false, true),
    ]);

    await showList(tester);

    expect(controller.searchController.text, 'users');
    expect(controller.filter.searchQuery, 'users');
    expect(controller.searchMatchCount, 1);
  });

  test('the axis repaints only when a gap label changes', () {
    TimelineAxisPainter painter(String gapLabel) => TimelineAxisPainter(
      gaps: const [],
      gapLabels: [gapLabel],
      endLabel: '1s',
      textStyle: const TextStyle(fontSize: 10),
      textScaler: TextScaler.noScaling,
      lineColor: Colors.black,
      gapColor: Colors.grey,
    );

    expect(painter('5 sec').shouldRepaint(painter('5 sec')), isFalse);
    expect(painter('5 сек').shouldRepaint(painter('5 sec')), isTrue);
  });

  testWidgets('each lane can be hidden and brought back', (tester) async {
    logCall('users', startMs: 0);
    logFrame();
    logQuery();
    await pumpScreen(tester);
    await showTimeline(tester);

    for (final lane in ['websocket', 'database']) {
      final finder = find.byKey(ValueKey('timeline-$lane-lane'));
      final toggle = find.byKey(ValueKey('timeline-$lane-toggle'));
      expect(finder, findsOneWidget);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(finder, findsNothing);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(finder, findsOneWidget);
    }
  });

  testWidgets('only lanes with events are offered, with their count', (
    tester,
  ) async {
    logCall('users', startMs: 0);
    logFrame(ms: 10);
    logFrame(ms: 20);
    await pumpScreen(tester);
    await showTimeline(tester);

    expect(
      find.descendant(
        of: find.byKey(const ValueKey('timeline-websocket-toggle')),
        matching: find.text('${l10n.timelineWebSocket} · 2'),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('timeline-database-toggle')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('timeline-database-lane')), findsNothing);
  });

  testWidgets('events without requests keep their lane', (tester) async {
    logFrame();
    await pumpScreen(tester);
    await showTimeline(tester);

    expect(
      find.byKey(const ValueKey('timeline-websocket-lane')),
      findsOneWidget,
    );
    expect(find.text(l10n.timelineEmpty), findsOneWidget);
  });

  testWidgets('a row reads its request and opens its details', (tester) async {
    logCall('users', startMs: 0);
    final semantics = tester.ensureSemantics();
    await pumpScreen(tester);
    await showTimeline(tester);

    expect(
      find.bySemanticsLabel(
        l10n.timelineRowSemantics('GET', '/users', '200', '0ms', '100ms'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byType(NetworkTimelineRow));
    await tester.pumpAndSettle();

    expect(find.byType(LogDetailView), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a failed request has an icon next to its bar', (tester) async {
    logCall('orders', startMs: 0, status: 500);
    await pumpScreen(tester);
    await showTimeline(tester);

    expect(
      find.descendant(
        of: find.byType(NetworkTimelineRow),
        matching: find.byIcon(Icons.error_outline_rounded),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a frequent call narrows the timeline until going back', (
    tester,
  ) async {
    for (var i = 0; i < 5; i++) {
      logCall('${i + 1}', startMs: i * 500, path: 'users/${i + 1}');
    }
    logCall('orders', startMs: 2500);
    await pumpScreen(tester, size: _desktop);
    await showTimeline(tester);
    final rows = find.byType(NetworkTimelineRow);
    final details = find.textContaining(l10n.frequentCallsCount(5, '2.0s'));
    expect(rows, findsNWidgets(6));

    await tester.tap(find.textContaining('GET /users/{id}'));
    await tester.pumpAndSettle();

    expect(rows, findsNWidgets(5));
    expect(details, findsOneWidget);

    await tester.tap(find.text(l10n.frequentCallsShowAll));
    await tester.pumpAndSettle();

    expect(rows, findsNWidgets(6));
    expect(find.text(l10n.frequentCallsShowAll), findsNothing);
  });

  testWidgets('more than three frequent calls start collapsed', (tester) async {
    for (final (group, path) in ['a', 'b', 'c', 'd'].indexed) {
      for (var i = 0; i < 5; i++) {
        logCall('$path$i', startMs: group * 100 + i * 100, path: path);
      }
    }
    await pumpScreen(tester, size: _desktop);
    await showTimeline(tester);
    final title = find.text('${l10n.frequentCalls} · 4');
    expect(find.textContaining('GET /a'), findsNothing);

    await tester.tap(title);
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(RepeatedRequestsSection),
        matching: find.byIcon(Icons.repeat_rounded),
      ),
      findsNWidgets(4),
    );
  });

  testWidgets('without requests the view says what would appear', (
    tester,
  ) async {
    logger.info('started');
    await pumpScreen(tester);
    await showTimeline(tester);

    expect(find.text(l10n.timelineEmpty), findsOneWidget);
    expect(find.text(l10n.timelineEmptyHint), findsOneWidget);
    expect(find.byType(NetworkTimelineHeader), findsNothing);
  });

  for (final (name, size, scale) in [
    ('360 px', _phone, 1.0),
    ('1200 px', _desktop, 1.0),
    ('360 px with 200% text', _phone, 2.0),
    ('1200 px with 200% text', _desktop, 2.0),
  ]) {
    testWidgets('the timeline fits $name', (tester) async {
      logCall('a/very/long/path/that/does/not/fit/on/one/line', startMs: 0);
      logCall('orders', startMs: 30000, status: 500);
      await pumpScreen(tester, size: size, textScale: scale);
      await showTimeline(tester);

      expect(find.byType(NetworkTimelineRow), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }
}
