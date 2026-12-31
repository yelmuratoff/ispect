import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/widgets/ispect_search_highlight_surface.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/logs_screen.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/error_navigator.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/log_card.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_card.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_detail_view.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/time_gap_divider.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/expand_button.dart';
import '../../../../helpers/http_logs.dart';

const _phone = Size(390, 844);
const _desktop = Size(1400, 900);

void main() {
  final l10n = ISpectGeneratedLocalizationEn();
  final start = DateTime(2026, 1, 1, 12);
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

  void add(String id, int seconds, {bool isError = false}) => logger.logData(
    ISpectLogData(
      'message $id',
      id: id,
      time: start.add(Duration(seconds: seconds)),
      key: isError ? ISpectLogType.error.key : ISpectLogType.info.key,
      logLevel: isError ? LogLevel.error : LogLevel.info,
    ),
  );

  void addErrorsAmongLogs() {
    for (var i = 0; i < 60; i++) {
      add('$i', i, isError: const {5, 10, 30}.contains(i));
    }
  }

  Future<void> pumpScreen(
    WidgetTester tester, {
    Size size = _phone,
    double textScale = 1,
    Locale? locale,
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

  Finder inRequest({required bool isExpanded}) => find.descendant(
    of: find.byType(NetworkTransactionCard),
    matching: expandButton(isExpanded: isExpanded),
  );

  Finder jump(String identifier) => find.byWidgetPredicate(
    (widget) =>
        widget is Semantics && widget.properties.identifier == identifier,
  );
  final next = jump('ispect-next-error');
  final previous = jump('ispect-previous-error');

  Iterable<String> markedLogs(WidgetTester tester) => tester
      .widgetList<LogCard>(
        find.ancestor(
          of: find.byWidgetPredicate(
            (widget) =>
                widget is ISpectSearchHighlightSurface &&
                widget.searchMatchState == SearchMatchState.focused,
          ),
          matching: find.byType(LogCard),
        ),
      )
      .map((card) => card.data.id);

  testWidgets('on a phone the control walks the errors without opening them', (
    tester,
  ) async {
    addErrorsAmongLogs();
    await pumpScreen(tester);

    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(markedLogs(tester), ['30']);
    expect(find.text('message 31'), findsOneWidget);

    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(markedLogs(tester), ['10']);

    await tester.tap(previous);
    await tester.pumpAndSettle();
    expect(markedLogs(tester), ['30']);
    expect(controller.activeData, isNull);
  });

  testWidgets('without errors there is nothing to jump between', (
    tester,
  ) async {
    add('A', 0);
    await pumpScreen(tester);
    expect(find.byType(ErrorNavigator), findsNothing);
  });

  testWidgets('on desktop E and Shift+E select the next and previous error', (
    tester,
  ) async {
    addErrorsAmongLogs();
    await pumpScreen(tester, size: _desktop);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pumpAndSettle();
    expect(controller.activeData?.id, '30');

    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pumpAndSettle();
    expect(controller.activeData?.id, '10');

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(controller.activeData?.id, '30');
  });

  testWidgets('E pressed again before the list settles goes one further', (
    tester,
  ) async {
    for (var i = 0; i < 200; i++) {
      add('$i', i, isError: const {20, 100, 150}.contains(i));
    }
    await pumpScreen(tester, size: _desktop);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pump(const Duration(milliseconds: 50));
    expect(controller.activeData?.id, '150');

    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pumpAndSettle();
    expect(controller.activeData?.id, '100');
  });

  testWidgets('a jump starts from what is on screen after scrolling away', (
    tester,
  ) async {
    for (var i = 0; i < 200; i++) {
      add('$i', i, isError: const {20, 100, 150}.contains(i));
    }
    await pumpScreen(tester, size: _desktop);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pumpAndSettle();

    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    position.jumpTo(position.maxScrollExtent * 0.7);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pumpAndSettle();

    expect(controller.activeData?.id, '20');
  });

  testWidgets('Tab reaches the control and Enter jumps to the next error', (
    tester,
  ) async {
    addErrorsAmongLogs();
    await pumpScreen(tester, size: _desktop);
    add('selected', 61);
    await tester.pumpAndSettle();

    final target = Focus.of(
      tester.element(
        find.descendant(
          of: next,
          matching: find.byIcon(Icons.keyboard_arrow_down_rounded),
        ),
      ),
    );
    for (var i = 0; i < 200 && !target.hasPrimaryFocus; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(target.hasPrimaryFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(controller.activeData?.id, '30');

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(controller.activeData?.id, '10');
    expect(controller.detailData, isNull);
  });

  testWidgets('a new search marks its own match after an error jump', (
    tester,
  ) async {
    addErrorsAmongLogs();
    await pumpScreen(tester);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(markedLogs(tester), ['30']);

    controller.searchByCorrelationId('message 31');
    await tester.pumpAndSettle();

    expect(markedLogs(tester), ['31']);
  });

  testWidgets('a pause between logs is labelled in its two largest units', (
    tester,
  ) async {
    add('A', 0);
    add('B', 12);
    add('C', 12 + 150);
    add('D', 12 + 150 + 7300);
    add('E', 12 + 150 + 7300 + 51 * 3600);
    await pumpScreen(tester);

    expect(find.byType(TimeGapDivider), findsNWidgets(4));
    expect(find.text(l10n.timeGapSeconds(12)), findsOneWidget);
    expect(find.text(l10n.timeGapMinutesSeconds(2, 30)), findsOneWidget);
    expect(find.text(l10n.timeGapHoursMinutes(2, 1)), findsOneWidget);
    expect(find.text(l10n.timeGapDaysHours(2, 3)), findsOneWidget);
  });

  testWidgets('an expanded request stays open when a pause appears above it', (
    tester,
  ) async {
    httpLogs('A', time: start).forEach(logger.logData);
    await pumpScreen(tester);
    await tester.tap(inRequest(isExpanded: false));
    await tester.pumpAndSettle();

    add('B', 60);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.byType(TimeGapDivider), findsOneWidget);
    expect(inRequest(isExpanded: true), findsOneWidget);
  });

  double rowsOpacity(WidgetTester tester, String key) => tester
      .widget<SliverFadeTransition>(find.byKey(ValueKey(key)))
      .opacity
      .value;

  testWidgets('another view fades in', (tester) async {
    add('A', 0, isError: true);
    await pumpScreen(tester);
    expect(rowsOpacity(tester, 'list-rows'), 1);

    controller.setViewMode(LogsViewMode.steps);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(rowsOpacity(tester, 'steps-rows'), inExclusiveRange(0, 1));

    await tester.pumpAndSettle();
    expect(rowsOpacity(tester, 'steps-rows'), 1);
  });

  testWidgets('another view shows at once when the device reduces motion', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    add('A', 0, isError: true);
    await pumpScreen(tester);

    controller.setViewMode(LogsViewMode.timeline);
    await tester.pump();
    expect(rowsOpacity(tester, 'timeline-rows'), 1);
  });

  for (final (name, size) in [('phone', _phone), ('desktop', _desktop)]) {
    testWidgets('on a $name a request stays expanded when it joins a run', (
      tester,
    ) async {
      httpLogs('A').forEach(logger.logData);
      final [request, response] = httpLogs('B');
      logger.logData(request);
      await pumpScreen(tester, size: size);
      await tester.tap(inRequest(isExpanded: false).first);
      await tester.pumpAndSettle();
      expect(inRequest(isExpanded: true), findsOneWidget);

      logger.logData(response);
      await tester.pumpAndSettle();

      expect(find.byType(NetworkTransactionCard), findsOneWidget);
      expect(inRequest(isExpanded: true), findsOneWidget);

      await tester.tap(inRequest(isExpanded: true));
      await tester.pumpAndSettle();
      expect(inRequest(isExpanded: true), findsNothing);
    });
  }

  testWidgets('typing E in the search field does not jump to an error', (
    tester,
  ) async {
    addErrorsAmongLogs();
    await pumpScreen(tester, size: _desktop);

    await tester.tap(find.byType(TextField).first);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pumpAndSettle();

    expect(controller.activeData, isNull);
  });

  testWidgets('identical requests share a card that opens the picked one', (
    tester,
  ) async {
    [
      ...httpLogs('A', durationMs: 48),
      ...httpLogs('B', durationMs: 310),
    ].forEach(logger.logData);
    final semantics = tester.ensureSemantics();
    await pumpScreen(tester);

    expect(find.byType(NetworkTransactionCard), findsOneWidget);
    expect(find.text('×2'), findsOneWidget);
    expect(find.text('48–310 ms'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(l10n.identicalRequestCount(2))),
      findsOneWidget,
    );

    await tester.tap(inRequest(isExpanded: false));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.showAllRepeats(2)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('#1'));
    await tester.pumpAndSettle();

    final detail = tester.widget<LogDetailView>(find.byType(LogDetailView));
    expect(detail.activeData.id, 'RESPONSE-A');
    expect(detail.correlatedLog?.id, 'REQUEST-A');
    semantics.dispose();
  });

  testWidgets('on desktop the menu of a folded request lists every one', (
    tester,
  ) async {
    [...httpLogs('A'), ...httpLogs('B')].forEach(logger.logData);
    await pumpScreen(tester, size: _desktop);

    await tester.longPress(find.byType(NetworkTransactionCard));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.showAllRepeats(2)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('#1'));
    await tester.pumpAndSettle();

    expect(controller.detailData?.id, 'RESPONSE-A');
    expect(
      tester
          .widget<NetworkTransactionCard>(find.byType(NetworkTransactionCard))
          .isSelected,
      isTrue,
    );
  });

  testWidgets('a right click on a request opens its menu', (tester) async {
    httpLogs('A').forEach(logger.logData);
    await pumpScreen(tester, size: _desktop);

    await tester.tap(
      find.byType(NetworkTransactionCard),
      buttons: kSecondaryButton,
    );
    await tester.pumpAndSettle();

    expect(jump('ispect-log-action-copy'), findsOneWidget);
  });

  testWidgets('a jump tells which error out of how many is marked', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    addErrorsAmongLogs();
    await pumpScreen(tester);
    expect(find.text('1/3'), findsNothing);

    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text('1/3'), findsOneWidget);
    expect(find.bySemanticsLabel(l10n.errorPosition(1, 3)), findsOneWidget);

    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text('2/3'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the control stays above the system navigation bar', (
    tester,
  ) async {
    addErrorsAmongLogs();
    tester.view.padding = const FakeViewPadding(bottom: 34);
    await pumpScreen(tester);

    expect(tester.getRect(next).bottom, lessThanOrEqualTo(_phone.height - 34));
  });

  testWidgets('a jump lands at once with reduced motion', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    addErrorsAmongLogs();
    await pumpScreen(tester);

    await tester.tap(next);
    await tester.pump();
    await tester.pump();

    expect(find.text('message 30'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('the new logs button goes away once used while paused', (
    tester,
  ) async {
    addErrorsAmongLogs();
    await pumpScreen(tester, size: _desktop);
    await tester.tap(jump('ispect-live-tail'));
    await tester.pumpAndSettle();
    add('60', 60);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    final pill = jump('ispect-new-logs').hitTestable();
    expect(pill, findsOneWidget);

    await tester.tap(pill);
    await tester.pumpAndSettle();

    expect(pill, findsNothing);
  });

  testWidgets('new logs are announced after the history is full', (
    tester,
  ) async {
    logger.configure(options: logger.options.copyWith(maxHistoryItems: 60));
    addErrorsAmongLogs();
    await pumpScreen(tester, size: _desktop);
    final pill = jump('ispect-new-logs').hitTestable();
    await tester.drag(find.text('message 50'), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(pill, findsNothing);

    add('60', 60);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(logger.history, hasLength(60));
    expect(pill, findsOneWidget);
  });

  for (final locale in ISpectLocalization.supportedLocales.where(
    GlobalMaterialLocalizations.delegate.isSupported,
  )) {
    testWidgets('fits a narrow phone with enlarged text in $locale', (
      tester,
    ) async {
      [...httpLogs('A'), ...httpLogs('B')].forEach(logger.logData);
      add('C', 3600 * 30, isError: true);
      await pumpScreen(
        tester,
        size: const Size(320, 640),
        textScale: 2,
        locale: locale,
      );

      expect(find.byType(TimeGapDivider), findsOneWidget);
      expect(find.byType(ErrorNavigator), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
