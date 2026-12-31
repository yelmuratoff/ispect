import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/services/network_timeline_service.dart';
import 'package:ispect/src/common/widgets/ispect_badge.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/logs_screen.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_detail_view.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/time_gap_divider.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/timeline/repeated_requests_section.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/timeline/timeline_bar_painter.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/timeline/timeline_entry_row.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/timeline/timeline_group_header.dart';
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
    int durationMs = 100,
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
          time: t0.add(Duration(milliseconds: startMs + durationMs)),
          key: isError
              ? ISpectLogType.httpError.key
              : ISpectLogType.httpResponse.key,
          additionalData: <String, dynamic>{
            TraceKeys.category: TraceCategoryIds.network,
            TraceKeys.durationMs: durationMs,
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

  void logRoute(String name, {int ms = 0}) => logger.logData(
    ISpectLogData(
      'Push | / (Page) → $name (Page)',
      time: t0.add(Duration(milliseconds: ms)),
      key: ISpectLogType.route.key,
    ),
  );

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

    expect(find.byType(TimelineEntryRow), findsOneWidget);
    expect(controller.detailData, same(open));
    expect(find.byType(LogDetailView), findsOneWidget);

    await showList(tester);

    expect(find.byType(TimelineEntryRow), findsNothing);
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

    final finder = find.byType(TimelineEntryRow);
    List<(String, bool, bool)> rows() => [
      for (final row in tester.widgetList<TimelineEntryRow>(finder))
        ((row.entry as TimelineRequest).path, row.isMatch, row.isFocusedMatch),
    ];
    expect(controller.searchMatchCount, 2);
    expect(rows(), [
      ('/users', true, false),
      ('/users', false, true),
      ('/orders', false, false),
    ]);

    await tester.tap(find.byTooltip(l10n.nextMatch));
    await tester.pumpAndSettle();

    expect(controller.focusedMatchPosition, 1);
    expect(rows(), [
      ('/users', false, true),
      ('/users', true, false),
      ('/orders', false, false),
    ]);

    await showList(tester);

    expect(controller.searchController.text, 'users');
    expect(controller.filter.searchQuery, 'users');
    expect(controller.searchMatchCount, 1);
  });

  testWidgets('the timeline follows the log order', (tester) async {
    logCall('first', startMs: 0);
    logCall('second', startMs: 200);
    await pumpScreen(tester);
    await showTimeline(tester);
    double topOf(String path) => tester.getTopLeft(find.text(path)).dy;
    expect(topOf('/second'), lessThan(topOf('/first')));

    controller.toggleLogOrder();
    await tester.pumpAndSettle();

    expect(topOf('/first'), lessThan(topOf('/second')));
  });

  testWidgets('a group folds and unfolds on tap and says what it hides', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    logRoute('/home');
    logCall('users', startMs: 200);
    logCall('orders', startMs: 300, status: 500);
    await pumpScreen(tester);
    await showTimeline(tester);
    final rows = find.byType(TimelineEntryRow);
    final events = l10n.timelineEventCount(2);
    final errors = l10n.errorCount(1);
    expect(rows, findsNWidgets(2));

    await tester.tap(find.text('/home'));
    await tester.pumpAndSettle();

    expect(rows, findsNothing);
    expect(find.text('12:00:00 · $events · $errors'), findsOneWidget);
    expect(
      tester.getSemantics(
        find.bySemanticsLabel('/home, 12:00:00, $events, $errors'),
      ),
      isSemantics(
        isButton: true,
        isHeader: true,
        hasExpandedState: true,
        isExpanded: false,
        hasTapAction: true,
      ),
    );

    await tester.tap(find.text('/home'));
    await tester.pumpAndSettle();

    expect(rows, findsNWidgets(2));
    expect(find.text('12:00:00 · $events · $errors'), findsNothing);
    semantics.dispose();
  });

  testWidgets('a folded group shows that it holds a match', (tester) async {
    logRoute('/home');
    logCall('users', startMs: 200);
    await pumpScreen(tester, size: _desktop);
    await showTimeline(tester);
    await tester.tap(find.text('/home'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(SearchBar), 'users');
    await tester.pump(const Duration(milliseconds: 301));
    await tester.pump(const Duration(milliseconds: 301));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<TimelineGroupHeader>(find.byType(TimelineGroupHeader))
          .isFocusedMatch,
      isTrue,
    );
  });

  testWidgets('a screen heads its entries and opens its route log', (
    tester,
  ) async {
    logRoute('/home');
    logCall('users', startMs: 200);
    logRoute('/cart', ms: 3500);
    logFrame(ms: 3600);
    await pumpScreen(tester);
    await showTimeline(tester);

    expect(find.byType(TimelineGroupHeader), findsNWidgets(2));
    expect(
      find.text('12:00:00 · ${l10n.timelineDataAfter('300 ms')}'),
      findsOneWidget,
    );
    expect(find.text('12:00:03'), findsOneWidget);

    await tester.tap(find.byTooltip(l10n.inspectorDetails).first);
    await tester.pumpAndSettle();

    expect(
      tester.widget<LogDetailView>(find.byType(LogDetailView)).activeData.key,
      ISpectLogType.route.key,
    );
  });

  testWidgets('without screens a group says when it began and what it holds', (
    tester,
  ) async {
    logCall('users', startMs: 0);
    logQuery(ms: 300);
    await pumpScreen(tester);
    await showTimeline(tester);

    expect(find.byTooltip(l10n.inspectorDetails), findsNothing);
    expect(find.text('${l10n.timelineEventCount(2)} · 300 ms'), findsOneWidget);
  });

  testWidgets('messages open and close on tap', (tester) async {
    logFrame();
    logFrame(ms: 10);
    logFrame(ms: 20);
    await pumpScreen(tester);
    await showTimeline(tester);
    final rows = find.byType(TimelineEntryRow);
    final messages = find.text(l10n.timelineMessageCount(3));
    expect(rows, findsOneWidget);

    await tester.tap(messages);
    await tester.pumpAndSettle();
    expect(rows, findsNWidgets(4));

    await tester.tap(messages);
    await tester.pumpAndSettle();
    expect(rows, findsOneWidget);
  });

  testWidgets('a query and a single message open their log', (tester) async {
    logQuery();
    logFrame(ms: 10);
    await pumpScreen(tester, size: _desktop);
    await showTimeline(tester);

    for (final (type, key) in [('DB', 'db-query'), ('WS', 'ws-received')]) {
      await tester.tap(find.text(type));
      await tester.pumpAndSettle();
      expect(controller.detailData?.key, key);
    }
  });

  testWidgets('equal errors share a row that opens them', (tester) async {
    for (var ms = 0; ms < 30; ms += 10) {
      logger.logData(
        ISpectLogData(
          'Overflow',
          time: t0.add(Duration(milliseconds: ms)),
          key: ISpectLogType.error.key,
          logLevel: LogLevel.error,
        ),
      );
    }
    await pumpScreen(tester, size: _desktop);
    await showTimeline(tester);
    final rows = find.byType(TimelineEntryRow);
    expect(rows, findsOneWidget);
    expect(find.text('ERR'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('^${l10n.error}, Overflow, ×3, ')),
      findsOneWidget,
    );

    await tester.tap(find.text('×3'));
    await tester.pumpAndSettle();
    expect(rows, findsNWidgets(4));

    await tester.tap(rows.last);
    await tester.pumpAndSettle();
    expect(controller.detailData?.messageText, 'Overflow');
  });

  testWidgets('a GraphQL request shows the name of its operation', (
    tester,
  ) async {
    logger.logData(
      ISpectLogData(
        'request',
        time: t0,
        key: ISpectLogType.httpRequest.key,
        additionalData: const <String, dynamic>{
          TraceKeys.category: TraceCategoryIds.network,
          TraceKeys.operation: 'POST',
          TraceKeys.target: 'https://api.example.com/graphql',
          TraceKeys.meta: <String, dynamic>{
            'requestId': 'a',
            NetworkJsonKeys.requestData: {
              NetworkJsonKeys.data: {'operationName': 'GetUser'},
            },
          },
        },
      ),
    );
    await pumpScreen(tester);
    await showTimeline(tester);

    expect(find.text('/graphql · GetUser'), findsOneWidget);
  });

  testWidgets('the slowest request is told apart', (tester) async {
    final semantics = tester.ensureSemantics();
    logCall('users', startMs: 0);
    logCall('feed', startMs: 0, durationMs: 900);
    await pumpScreen(tester);
    await showTimeline(tester);

    FontWeight? weightOf(String text) =>
        tester.widget<Text>(find.text(text)).style?.fontWeight;
    expect(weightOf('900 ms'), FontWeight.w700);
    expect(weightOf('100 ms'), isNull);
    expect(
      find.bySemanticsLabel(RegExp('/feed.*${l10n.timelineSlowest}')),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('a row reads its request and opens its details', (tester) async {
    logCall('users', startMs: 0);
    final semantics = tester.ensureSemantics();
    await pumpScreen(tester);
    await showTimeline(tester);

    expect(
      find.bySemanticsLabel(
        l10n.timelineRowSemantics('GET', '/users', '200', '0 ms', '100 ms'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byType(TimelineEntryRow));
    await tester.pumpAndSettle();

    expect(find.byType(LogDetailView), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a failed request shows its status', (tester) async {
    logCall('users', startMs: 0);
    logCall('orders', startMs: 200, status: 500);
    await pumpScreen(tester);
    await showTimeline(tester);

    expect(
      find.descendant(
        of: find.byType(TimelineEntryRow).first,
        matching: find.text('500'),
      ),
      findsOneWidget,
    );
  });

  Finder barOf(Finder row) => find.descendant(
    of: row,
    matching: find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is TimelineBarPainter,
    ),
  );

  testWidgets('a wide window puts the bars in one column', (tester) async {
    logCall('users', startMs: 0);
    logCall('orders', startMs: 200);
    await pumpScreen(tester, size: _desktop);
    await showTimeline(tester);

    final rows = find.byType(TimelineEntryRow);
    final bar = tester.getRect(barOf(rows.first));
    expect(bar.left, greaterThan(tester.getRect(find.text('/users')).right));
    expect(bar.height, tester.getSize(rows.first).height);
    expect(tester.getRect(barOf(rows.last)).left, bar.left);
  });

  testWidgets('a narrow window puts each bar below its request', (
    tester,
  ) async {
    logCall('users', startMs: 0);
    await pumpScreen(tester);
    await showTimeline(tester);

    final bar = tester.getRect(barOf(find.byType(TimelineEntryRow)));

    expect(
      bar.top,
      greaterThanOrEqualTo(tester.getRect(find.text('/users')).bottom),
    );
    expect(bar.left, tester.getRect(find.text('/users')).left);
    expect(bar.right, _phone.width - timelineEndPadding);
  });

  testWidgets('a connection change is one low row with words and no bar', (
    tester,
  ) async {
    logger.logData(
      ISpectLogData(
        '→ state:connecting wss://a.io',
        time: t0,
        key: ISpectLogType.wsState.key,
        additionalData: const <String, dynamic>{
          TraceKeys.category: TraceCategoryIds.ws,
          TraceKeys.target: 'wss://a.io',
          TraceKeys.meta: <String, dynamic>{'state': 'connecting'},
        },
      ),
    );
    logCall('users', startMs: 10);
    await pumpScreen(tester);
    await showTimeline(tester);

    final row = find.byType(TimelineEntryRow).last;
    expect(find.text('Connecting · a.io'), findsOneWidget);
    expect(barOf(row), findsNothing);
    expect(tester.getSize(row).height, kMinInteractiveDimension);
  });

  testWidgets('the parked panel leaves the times in view', (tester) async {
    logRoute('/home');
    logCall('users', startMs: 10);
    tester.view
      ..physicalSize = _phone
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: ISpectLocalization.localizationDelegates,
        supportedLocales: ISpectLocalization.supportedLocales,
        builder: (context, child) => ISpectBuilder.wrap(child: child!),
        home: LogsScreen(
          options: const ISpectOptions(),
          controller: controller,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await showTimeline(tester);

    final handle = tester.getRect(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == 'PanelEdgeHandle',
      ),
    );
    final duration = find.descendant(
      of: find.byType(TimelineEntryRow),
      matching: find.text('100 ms'),
    );
    expect(handle.width, greaterThan(0));
    expect(tester.getRect(duration).right, lessThan(handle.left));
    expect(
      tester.getRect(find.textContaining('data in')).right,
      lessThan(handle.left),
    );
  });

  testWidgets('a pause says how long nothing happened', (tester) async {
    logCall('users', startMs: 0);
    logCall('orders', startMs: 4200);
    await pumpScreen(tester);
    await showTimeline(tester);

    expect(find.byType(TimeGapDivider), findsOneWidget);
    expect(find.text(l10n.timelineIdle('4.1 s')), findsOneWidget);
  });

  testWidgets('folders that all requests share are shortened', (tester) async {
    logCall('1', startMs: 0, path: 'api/v1/users');
    logCall('2', startMs: 200, path: 'api/v1/orders/7');
    await pumpScreen(tester);
    await showTimeline(tester);

    expect(find.text('…/users'), findsOneWidget);
    expect(find.text('…/orders/7'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('GET /api/v1/orders/7,')),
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
    final rows = find.byType(TimelineEntryRow);
    final details = find.textContaining(l10n.frequentCallsCount(5, '2 s'));
    expect(rows, findsNWidgets(6));

    await tester.tap(find.textContaining('/users/{id}'));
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
    final badges = find.descendant(
      of: find.byType(RepeatedRequestsSection),
      matching: find.byType(ISpectBadge),
    );
    expect(badges, findsNothing);

    await tester.tap(title);
    await tester.pumpAndSettle();

    expect(badges, findsNWidgets(4));
  });

  testWidgets('without requests the view says what would appear', (
    tester,
  ) async {
    logger.info('started');
    await pumpScreen(tester);
    await showTimeline(tester);

    expect(find.text(l10n.timelineEmpty), findsOneWidget);
    expect(find.text(l10n.timelineEmptyHint), findsOneWidget);
  });

  for (final (name, size, scale) in [
    ('360 px', _phone, 1.0),
    ('1200 px', _desktop, 1.0),
    ('360 px with 200% text', _phone, 2.0),
    ('1200 px with 200% text', _desktop, 2.0),
  ]) {
    testWidgets('the timeline fits $name', (tester) async {
      logCall('a/very/long/path/that/does/not/fit/on/one/line', startMs: 0);
      logRoute('/a/long/screen/name/that/does/not/fit', ms: 29900);
      logCall('orders', startMs: 30000, status: 500);
      logFrame(ms: 30010);
      logFrame(ms: 30020);
      logQuery(ms: 30500);
      await pumpScreen(tester, size: size, textScale: scale);
      await showTimeline(tester);

      expect(find.byType(TimelineEntryRow), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }
}
