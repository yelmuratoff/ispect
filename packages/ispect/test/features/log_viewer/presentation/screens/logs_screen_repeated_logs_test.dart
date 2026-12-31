import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/widgets/repeat_count_badge.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/logs_screen.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/desktop_log_row.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/log_card.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_detail_view.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/expand_button.dart';

const _phone = Size(390, 844);
const _desktop = Size(1400, 900);

const _longMessage =
    'SocketException: Failed host lookup: '
    'api.staging.payments.example.com (OS Error: nodename nor servname '
    'provided, or not known, errno = 8), retrying the subscription channel';

void main() {
  final l10n = ISpectGeneratedLocalizationEn();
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

  void logRepeats(int count) {
    for (var i = 0; i < count; i++) {
      logger.warning(_longMessage);
    }
  }

  Finder inCard({required bool isExpanded}) => find.descendant(
    of: find.byType(LogCard),
    matching: expandButton(isExpanded: isExpanded),
  );

  Future<void> pumpScreen(
    WidgetTester tester, {
    Size size = _phone,
    ISpectOptions options = const ISpectOptions(),
    double textScale = 1,
    Locale? locale,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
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

  testWidgets('repeats that span days are listed with their dates', (
    tester,
  ) async {
    for (final time in [DateTime(2026, 1, 1, 23), DateTime(2026, 1, 2, 1)]) {
      logger.logData(
        ISpectLogData('retrying', time: time, key: ISpectLogType.info.key),
      );
    }
    await pumpScreen(tester);
    await tester.tap(inCard(isExpanded: false));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.showAllRepeats(2)));
    await tester.pumpAndSettle();

    expect(find.textContaining('01.01.2026 23:00:00'), findsWidgets);
    expect(find.textContaining('02.01.2026 01:00:00'), findsWidgets);
  });

  testWidgets('identical logs share one row that names their count', (
    tester,
  ) async {
    logRepeats(3);
    logger.info('checkout opened');
    final semantics = tester.ensureSemantics();
    await pumpScreen(tester);

    expect(find.byType(LogCard), findsNWidgets(2));
    expect(find.text('×3'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(l10n.identicalLogCount(3))),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets(
    'the grouping toggle brings every log back and folds them again',
    (tester) async {
      logRepeats(3);
      await pumpScreen(tester);

      controller.toggleGroupRepeatedLogs();
      await tester.pumpAndSettle();

      expect(find.byType(LogCard), findsNWidgets(3));
      expect(find.byType(RepeatCountBadge), findsNothing);

      controller.toggleGroupRepeatedLogs();
      await tester.pumpAndSettle();

      expect(find.byType(LogCard), findsOneWidget);
      expect(find.text('×3'), findsOneWidget);
    },
  );

  testWidgets('a custom log builder still receives every log', (tester) async {
    logRepeats(3);
    await pumpScreen(
      tester,
      options: ISpectOptions(logBuilder: (_, log) => Text('row ${log.id}')),
    );

    expect(find.textContaining('row '), findsNWidgets(3));
  });

  testWidgets('a log builder set later unfolds the list, and dropping it folds '
      'the list again', (tester) async {
    logRepeats(3);
    await pumpScreen(tester);
    expect(find.text('×3'), findsOneWidget);

    await pumpScreen(
      tester,
      options: ISpectOptions(logBuilder: (_, log) => Text('row ${log.id}')),
    );
    expect(find.textContaining('row '), findsNWidgets(3));

    await pumpScreen(tester);
    expect(find.text('×3'), findsOneWidget);
  });

  testWidgets('an expanded row stays open as repeats arrive and collapses on '
      'the next tap', (tester) async {
    logRepeats(2);
    await pumpScreen(tester);
    await tester.tap(inCard(isExpanded: false));
    await tester.pumpAndSettle();
    expect(find.text(l10n.showAllRepeats(2)), findsOneWidget);

    logRepeats(1);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text(l10n.showAllRepeats(3)), findsOneWidget);

    await tester.tap(inCard(isExpanded: true));
    await tester.pumpAndSettle();
    expect(find.text(l10n.showAllRepeats(3)), findsNothing);
    expect(controller.activeData, isNull);
  });

  testWidgets('on a phone the list of repeats opens the picked log', (
    tester,
  ) async {
    logRepeats(3);
    await pumpScreen(tester);
    await tester.tap(inCard(isExpanded: false));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.showAllRepeats(3)));
    await tester.pumpAndSettle();

    expect(find.text(l10n.identicalLogCount(3)), findsOneWidget);
    await tester.tap(find.text('#1'));
    await tester.pumpAndSettle();

    final detail = tester.widget<LogDetailView>(find.byType(LogDetailView));
    expect(detail.activeData.id, logger.history.first.id);
  });

  testWidgets('on desktop the context menu leads to a picked log', (
    tester,
  ) async {
    logRepeats(3);
    await pumpScreen(tester, size: _desktop);
    expect(find.byType(DesktopLogRow), findsOneWidget);
    expect(find.text('×3'), findsOneWidget);

    await tester.longPress(find.byType(DesktopLogRow));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.showAllRepeats(3)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('#2'));
    await tester.pumpAndSettle();

    expect(controller.detailData?.id, logger.history[1].id);
  });

  testWidgets('a long run fits a narrow phone with enlarged Russian text', (
    tester,
  ) async {
    logRepeats(1200);
    await pumpScreen(
      tester,
      size: const Size(320, 640),
      textScale: 2,
      locale: const Locale('ru'),
    );
    await tester.tap(inCard(isExpanded: false));
    await tester.pumpAndSettle();
    final showAll = find.text('Показать все 1200');
    await tester.ensureVisible(showAll);
    await tester.pumpAndSettle();
    await tester.tap(showAll);
    await tester.pumpAndSettle();

    expect(find.text('#1200'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
