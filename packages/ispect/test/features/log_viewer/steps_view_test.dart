import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/services/session_steps_service.dart';
import 'package:ispect/src/common/widgets/export_sheet.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_ar.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/logs_screen.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_detail_view.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/step_tile.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/steps_screen_header.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/steps_view.dart';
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

  void logTap(String text, {int seconds = 0, String? route}) => logger.logData(
    ISpectLogData(
      text,
      time: t0.add(Duration(seconds: seconds)),
      key: ISpectLogType.userAction.key,
      additionalData: {
        if (route != null) TraceKeys.meta: {'route': route},
      },
    ),
  );

  void logRoute(String message, {int seconds = 0}) => logger.logData(
    ISpectLogData(
      message,
      time: t0.add(Duration(seconds: seconds)),
      key: ISpectLogType.route.key,
    ),
  );

  void logFailure({int seconds = 1}) => logger.logData(
    ISpectLogData(
      'Payment failed',
      time: t0.add(Duration(seconds: seconds)),
      key: ISpectLogType.error.key,
      logLevel: LogLevel.error,
      exception: const FormatException('bad'),
    ),
  );

  Future<void> pumpScreen(
    WidgetTester tester, {
    Size size = _phone,
    double textScale = 1,
    bool recording = true,
    Locale? locale,
    ISpectShareCallback? onShare,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final options = ISpectOptions(
      recordUserActions: recording,
      onShare: onShare,
    );
    await tester.pumpWidget(
      ISpectScopeController(
        model: ISpectScopeModel(isISpectEnabled: true, options: options),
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
          home: LogsScreen(options: options, controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> showSteps(WidgetTester tester) async {
    controller.setViewMode(LogsViewMode.steps);
    await tester.pumpAndSettle();
  }

  List<String> stepTexts(WidgetTester tester) => [
    for (final tile in tester.widgetList<StepTile>(find.byType(StepTile)))
      tile.step.text,
  ];

  List<String> mockClipboard(WidgetTester tester) {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    return copied;
  }

  testWidgets('the menu switches between the three views', (tester) async {
    logTap('Tap "pay"');
    await pumpScreen(tester);

    await tester.tap(find.byTooltip(l10n.logsViewCurrent(l10n.logsViewList)));
    await tester.pumpAndSettle();

    expect(find.text(l10n.logsViewList), findsOneWidget);
    expect(find.text(l10n.logsViewTimeline), findsOneWidget);
    await tester.tap(find.text(l10n.logsViewSteps));
    await tester.pumpAndSettle();

    expect(controller.viewMode, LogsViewMode.steps);
    expect(stepTexts(tester), ['Tap "pay"']);
    expect(
      find.byTooltip(l10n.logsViewCurrent(l10n.logsViewSteps)),
      findsOneWidget,
    );
  });

  testWidgets('the menu opens below its button', (tester) async {
    await pumpScreen(tester);
    final button = find.byTooltip(l10n.logsViewCurrent(l10n.logsViewList));
    final bottom = tester.getRect(button).bottom;

    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(
      tester.getRect(find.text(l10n.logsViewList)).top,
      greaterThanOrEqualTo(bottom),
    );
  });

  testWidgets('the menu marks the current view with a check only', (
    tester,
  ) async {
    await pumpScreen(tester);
    await tester.tap(find.byTooltip(l10n.logsViewCurrent(l10n.logsViewList)));
    await tester.pumpAndSettle();

    final checks = find.byIcon(Icons.check_rounded);
    expect(
      find
          .ancestor(of: checks, matching: find.byType(Visibility))
          .evaluate()
          .where((element) => (element.widget as Visibility).visible),
      hasLength(1),
    );
    expect({
      for (var i = 0; i < LogsViewMode.values.length; i++)
        tester.getRect(checks.at(i)).right,
    }, hasLength(1));
    final highlight = Theme.of(
      tester.element(find.text(l10n.logsViewList)),
    ).highlightColor;
    expect(
      find.byWidgetPredicate(
        (widget) => widget is ColoredBox && widget.color == highlight,
      ),
      findsNothing,
    );
  });

  testWidgets('the menu opens from the keyboard', (tester) async {
    await pumpScreen(tester, size: _desktop);

    Focus.of(
      tester.element(find.byIcon(Icons.view_list_rounded)),
    ).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(find.text(l10n.logsViewSteps), findsOneWidget);
  });

  testWidgets('steps follow the filters', (tester) async {
    logTap('Tap "pay"');
    logFailure();
    await pumpScreen(tester);
    await showSteps(tester);
    expect(stepTexts(tester), ['Tap "pay"', 'FormatException']);

    controller.addLogTypeKeyFilter(ISpectLogType.error.key);
    await tester.pumpAndSettle();

    expect(stepTexts(tester), ['FormatException']);
  });

  testWidgets('search moves between matching steps', (tester) async {
    logTap('Tap "cart"');
    logger.info('cart loaded');
    logTap('Tap "cart again"', seconds: 2);
    await pumpScreen(tester, size: _desktop);
    await showSteps(tester);

    await tester.enterText(find.byType(SearchBar), 'cart');
    await tester.pump(const Duration(milliseconds: 301));
    await tester.pump(const Duration(milliseconds: 301));
    await tester.pumpAndSettle();

    List<bool> focused() => [
      for (final tile in tester.widgetList<StepTile>(find.byType(StepTile)))
        tile.isFocusedMatch,
    ];
    expect(controller.searchMatchCount, 2);
    expect(focused(), [true, false]);

    await tester.tap(find.byTooltip(l10n.nextMatch));
    await tester.pumpAndSettle();

    expect(focused(), [false, true]);
  });

  testWidgets('a failure has an icon and is read as one', (tester) async {
    logFailure();
    await pumpScreen(tester);
    await showSteps(tester);

    final tile = find.byType(StepTile);
    expect(
      find.descendant(
        of: tile,
        matching: find.byIcon(Icons.error_outline_rounded),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        '1, 12:00:01, FormatException, ${l10n.requestFailed}',
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: tile, matching: find.text('12:00:01')),
      findsOneWidget,
    );
  });

  testWidgets('a step opens its entry on a phone', (tester) async {
    logTap('Tap "pay"');
    await pumpScreen(tester);
    await showSteps(tester);

    await tester.tap(find.byType(StepTile));
    await tester.pumpAndSettle();

    expect(find.byType(LogDetailView), findsOneWidget);
  });

  testWidgets('a step opens its entry on a desktop', (tester) async {
    logTap('Tap "pay"');
    await pumpScreen(tester, size: _desktop);
    await showSteps(tester);

    await tester.tap(find.byType(StepTile));
    await tester.pumpAndSettle();

    expect(controller.detailData, same(logger.history.single));
    expect(find.byType(LogDetailView), findsOneWidget);
  });

  testWidgets('the list is lazy', (tester) async {
    for (var i = 0; i < 200; i++) {
      logTap('Tap $i', seconds: i);
    }
    await pumpScreen(tester);
    await showSteps(tester);

    expect(tester.widgetList(find.byType(StepTile)).length, lessThan(100));
  });

  testWidgets('counts steps instead of logs', (tester) async {
    logTap('Tap "pay"');
    logger.info('not a step');
    logFailure();
    await pumpScreen(tester);
    expect(find.textContaining(l10n.logCount(3)), findsOneWidget);

    await showSteps(tester);

    expect(find.text(l10n.stepCount(2)), findsOneWidget);
    expect(find.textContaining(l10n.logCount(3)), findsNothing);
    expect(find.text(l10n.errorCount(1)), findsOneWidget);
  });

  testWidgets('the step count lines up with the search row', (tester) async {
    logTap('Tap "pay"');
    await pumpScreen(tester);
    await showSteps(tester);

    expect(
      tester.getRect(find.text(l10n.stepCount(1))).left,
      tester.getRect(find.byType(SearchBar)).left,
    );
  });

  testWidgets('steps stand under the screen they happened on', (tester) async {
    logRoute('Push | / (Page) → /home (Page)');
    logTap('Tap "cart"', seconds: 5);
    logRoute('Push | /home (Page) → /cart (Page)', seconds: 6);
    logTap('Tap "pay"', seconds: 9);
    logFailure(seconds: 84);
    await pumpScreen(tester);
    await showSteps(tester);

    final headers = find.byType(StepsScreenHeader);
    expect(headers, findsNWidgets(2));
    expect(
      find.descendant(of: headers.first, matching: find.text('/home')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: headers.last,
        matching: find.text('12:00:06 · 1 min 18 s'),
      ),
      findsOneWidget,
    );
    expect(stepTexts(tester), ['Tap "cart"', 'Tap "pay"', 'FormatException']);
    expect(find.text('+5 s'), findsOneWidget);
    expect(find.text('+3 s'), findsOneWidget);
    expect(find.text('+1 min 18 s'), findsOneWidget);
    expect(find.text('5 steps · 2 screens'), findsOneWidget);
    expect(
      find.bySemanticsLabel('1, Opened /home, 12:00:00 · 6 s'),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byType(StepTile).last, matching: find.text('5')),
      findsOneWidget,
    );
  });

  testWidgets('a screen header opens its navigation entry', (tester) async {
    logRoute('Push | / (Page) → /home (Page)');
    await pumpScreen(tester, size: _desktop);
    await showSteps(tester);

    await tester.tap(find.byType(StepsScreenHeader));
    await tester.pumpAndSettle();

    expect(controller.detailData, same(logger.history.single));
    expect(
      tester
          .widget<StepsScreenHeader>(find.byType(StepsScreenHeader))
          .isSelected,
      isTrue,
    );
  });

  testWidgets('search stops on a screen header', (tester) async {
    logRoute('Push | / (Page) → /home (Page)');
    logTap('Tap "pay"', seconds: 1);
    await pumpScreen(tester, size: _desktop);
    await showSteps(tester);

    await tester.enterText(find.byType(SearchBar), '/home');
    await tester.pump(const Duration(milliseconds: 301));
    await tester.pump(const Duration(milliseconds: 301));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<StepsScreenHeader>(find.byType(StepsScreenHeader))
          .isFocusedMatch,
      isTrue,
    );
  });

  testWidgets('equal steps in a row share one row', (tester) async {
    logFailure();
    logFailure(seconds: 2);
    logFailure(seconds: 9);
    await pumpScreen(tester);
    await showSteps(tester);

    expect(stepTexts(tester), ['FormatException', 'FormatException']);
    expect(find.text('×2'), findsOneWidget);
    expect(find.text(l10n.stepCount(3)), findsOneWidget);
    expect(
      find.descendant(of: find.byType(StepTile).last, matching: find.text('3')),
      findsOneWidget,
    );
  });

  test('a tap on another route starts a screen of its own', () {
    logTap('Tap "a"', route: '/home');
    logTap('Tap "b"', seconds: 1, route: '/home');
    logTap('Tap "c"', seconds: 2, route: '/cart');
    final logs = logger.history;

    final list = SessionStepsService().build(logs, source: logs);

    expect(
      [
        for (final row in list.rows)
          if (row is StepsScreenRow) row.name else '-',
      ],
      ['/home', '-', '-', '/cart', '-'],
    );
    expect(list.screenCount, 2);
    expect(list.rows.whereType<StepsScreenRow>().first.number, isNull);
  });

  test('steps after a route without a name do not join the last screen', () {
    logRoute('Push | / (Page) → /home (Page)');
    logRoute('Push | /home (Page) → Unknown (Page)', seconds: 3);
    logTap('Tap "a"', seconds: 5);
    logRoute('Pop | Unknown (Page) → /home (Page)', seconds: 6);
    final logs = logger.history;

    final list = SessionStepsService().build(logs, source: logs);
    final screens = list.rows.whereType<StepsScreenRow>().toList();

    expect(screens.map((row) => row.name), ['/home', null, '/home']);
    expect(screens.map((row) => row.isReturn), [false, false, true]);
    expect(screens[1].duration, const Duration(seconds: 3));
    expect(
      list.rows.whereType<StepsEntryRow>().single.offset,
      const Duration(seconds: 2),
    );
  });

  test('a secret in a route name is masked in the header', () {
    logRoute('Push | / (Page) → /reset?password=hunter2 (Page)');
    final logs = logger.history;

    final list = SessionStepsService().build(logs, source: logs);

    expect(
      (list.rows.single as StepsScreenRow).name,
      isNot(contains('hunter2')),
    );
  });

  testWidgets('steps carry the numbers of the Markdown copy', (tester) async {
    logTap('Tap "pay"');
    logger.info('not a step');
    logFailure();
    await pumpScreen(tester);
    await showSteps(tester);

    for (final (index, number) in ['1', '2'].indexed) {
      final tile = find.byType(StepTile).at(index);
      expect(
        find.descendant(of: tile, matching: find.text(number)),
        findsOneWidget,
      );
    }
    expect(find.bySemanticsLabel('1, 12:00:00, Tap "pay"'), findsOneWidget);
  });

  testWidgets('copies the steps as Markdown', (tester) async {
    final copied = mockClipboard(tester);
    logTap('Tap "pay"');
    logFailure();
    await pumpScreen(tester);
    await showSteps(tester);

    await tester.tap(find.byTooltip(l10n.export));
    await tester.pumpAndSettle();
    expect(find.text(l10n.stepCount(2)), findsNWidgets(2));
    expect(find.text(l10n.bugReportSave), findsOneWidget);
    await tester.tap(find.text(l10n.stepsCopyMarkdown));
    await tester.pumpAndSettle();

    expect(copied, ['1. 12:00:00 Tap "pay"\n2. 12:00:01 FormatException']);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('the share button shares the steps only in the steps view', (
    tester,
  ) async {
    logTap('Tap "pay"');
    logger.info('not a step');
    await pumpScreen(tester, onShare: (_) async {});

    Future<void> expectShared(String tooltip, String subtitle) async {
      await tester.tap(find.byTooltip(tooltip));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(ISpectExportSheet),
          matching: find.text(subtitle),
        ),
        findsOneWidget,
      );
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
    }

    await expectShared(l10n.shareLogsFile, l10n.logCount(2));
    await showSteps(tester);
    await expectShared(l10n.share, l10n.stepCount(1));
    controller.setViewMode(LogsViewMode.timeline);
    await tester.pumpAndSettle();
    await expectShared(l10n.shareLogsFile, l10n.logCount(2));
  });

  testWidgets('without steps the share button shares the logs', (tester) async {
    logger.info('not a step');
    await pumpScreen(tester);
    await showSteps(tester);

    await tester.tap(find.byTooltip(l10n.exportLogs));
    await tester.pumpAndSettle();

    expect(find.text(l10n.downloadLogsFile), findsOneWidget);
    expect(find.text(l10n.stepsCopyMarkdown), findsNothing);
  });

  testWidgets('without recording and steps shows the setup line', (
    tester,
  ) async {
    final copied = mockClipboard(tester);
    await pumpScreen(tester, recording: false);
    await showSteps(tester);

    expect(find.text(l10n.stepsTapsOff), findsOneWidget);
    expect(find.text(stepsSetupLine), findsOneWidget);
    expect(find.byType(StepsSummary), findsNothing);

    await tester.tap(find.text(l10n.copy));
    await tester.pumpAndSettle();

    expect(copied, [stepsSetupLine]);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('without recording the notice can be dismissed', (tester) async {
    logFailure();
    await pumpScreen(tester, recording: false);
    await showSteps(tester);

    expect(find.text(l10n.stepsTapsOff), findsOneWidget);
    expect(find.byType(StepTile), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(StepsTapsOffNotice),
        matching: find.byType(IconButton),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.stepsTapsOff), findsNothing);
    expect(find.byType(StepTile), findsOneWidget);
  });

  testWidgets('with recording and no entries says when steps appear', (
    tester,
  ) async {
    await pumpScreen(tester);
    await showSteps(tester);

    expect(find.text(l10n.stepsEmpty), findsOneWidget);
    expect(find.text(l10n.stepsEmptyHint), findsOneWidget);
    expect(find.text(stepsSetupLine), findsNothing);
  });

  testWidgets('filters that hide everything offer to clear them', (
    tester,
  ) async {
    logTap('Tap "pay"');
    await pumpScreen(tester);
    await showSteps(tester);

    controller.addLogTypeKeyFilter(ISpectLogType.info.key);
    await tester.pumpAndSettle();

    expect(find.text(l10n.noMatchingLogs), findsOneWidget);
    await tester.tap(find.text(l10n.clearAllFilters));
    await tester.pumpAndSettle();
    expect(find.byType(StepTile), findsOneWidget);
  });

  for (final (name, size, scale) in [
    ('360 px', _phone, 1.0),
    ('1200 px', _desktop, 1.0),
    ('360 px with 200% text', _phone, 2.0),
    ('1200 px with 200% text', _desktop, 2.0),
  ]) {
    for (final recording in [true, false]) {
      testWidgets('fits $name, recording: $recording', (tester) async {
        logRoute('Push | / (Page) → /a/very/long/name/of/a/screen (Page)');
        logTap('Tap FilledButton "a_very_long_identifier_of_a_button" /cart');
        logFailure();
        await pumpScreen(
          tester,
          size: size,
          textScale: scale,
          recording: recording,
        );
        await showSteps(tester);

        await tester.scrollUntilVisible(
          find.text('FormatException'),
          200,
          scrollable: find
              .descendant(
                of: find.byType(CustomScrollView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      });

      testWidgets('empty state fits $name, recording: $recording', (
        tester,
      ) async {
        await pumpScreen(
          tester,
          size: size,
          textScale: scale,
          recording: recording,
        );
        await showSteps(tester);

        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('reads in Arabic', (tester) async {
    final arabic = ISpectGeneratedLocalizationAr();
    logFailure();
    await pumpScreen(tester, locale: const Locale('ar'));
    await showSteps(tester);

    expect(find.text(arabic.stepCount(1)), findsOneWidget);
    expect(find.byTooltip(arabic.export), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(arabic.requestFailed)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('steps are built once per list and generation', () {
    logTap('Tap "pay"');
    final logs = logger.history;
    final service = SessionStepsService();
    final first = service.build(logs, source: logs);

    expect(service.build(logs, source: logs), same(first));
    expect(
      service.build(logs, source: logs, generation: 1),
      isNot(same(first)),
    );
  });
}
