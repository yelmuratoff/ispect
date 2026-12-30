import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/services/session_steps_service.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_ar.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/logs_screen.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/app_bar/filter_button.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_detail_view.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/step_tile.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/steps_view.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/time_gap_divider.dart';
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

  void logTap(String text, {int seconds = 0}) => logger.logData(
    ISpectLogData(
      text,
      time: t0.add(Duration(seconds: seconds)),
      key: ISpectLogType.userAction.key,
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
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final options = ISpectOptions(recordUserActions: recording);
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

  testWidgets('a failure has an icon and the word', (tester) async {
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
      find.descendant(of: tile, matching: find.text(l10n.requestFailed)),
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

  testWidgets('the actions row lines up with the search row', (tester) async {
    logTap('Tap "pay"');
    await pumpScreen(tester);
    await showSteps(tester);

    expect(
      tester.getRect(find.text(l10n.stepCount(1))).left,
      tester.getRect(find.byType(SearchBar)).left,
    );
    expect(
      tester.getRect(find.text(l10n.copy)).right,
      moreOrLessEquals(
        tester.getRect(find.byType(ISpectFilterButton)).right,
        epsilon: 1,
      ),
    );
  });

  testWidgets('a pause between steps is shown', (tester) async {
    logTap('Tap "cart"');
    logTap('Tap "pay"', seconds: 9);
    logTap('Tap "done"', seconds: 84);
    await pumpScreen(tester);
    await showSteps(tester);

    final gap = find.byType(TimeGapDivider);
    expect(gap, findsOneWidget);
    expect(
      find.descendant(
        of: gap,
        matching: find.text(l10n.timeGapMinutesSeconds(1, 15)),
      ),
      findsOneWidget,
    );
    expect(
      tester.getRect(gap).top,
      greaterThan(tester.getRect(find.byType(StepTile).at(1)).top),
    );
    expect(
      tester.getRect(gap).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(StepTile).at(2)).top),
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

    expect(find.byTooltip(l10n.stepsCopyMarkdown), findsOneWidget);
    await tester.tap(find.text(l10n.copy));
    await tester.pumpAndSettle();

    expect(copied, ['1. 12:00:00 Tap "pay"\n2. 12:00:01 FormatException']);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('without recording and steps shows the setup line', (
    tester,
  ) async {
    final copied = mockClipboard(tester);
    await pumpScreen(tester, recording: false);
    await showSteps(tester);

    expect(find.text(l10n.stepsTapsOff), findsOneWidget);
    expect(find.text(stepsSetupLine), findsOneWidget);
    expect(find.byType(StepsActions), findsNothing);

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
    expect(find.byTooltip(arabic.stepsCopyMarkdown), findsOneWidget);
    expect(find.text(arabic.requestFailed), findsOneWidget);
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
