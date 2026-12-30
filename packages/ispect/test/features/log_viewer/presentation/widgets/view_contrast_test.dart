import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/logs_screen.dart';
import 'package:material_ui/material_ui.dart';

const _minTextContrast = 4.5;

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

  Future<void> pumpView(
    WidgetTester tester,
    LogsViewMode mode,
    ISpectThemeMode themeMode,
  ) async {
    const options = ISpectOptions(recordUserActions: true);
    await tester.pumpWidget(
      ISpectScopeController(
        model: ISpectScopeModel(
          isISpectEnabled: true,
          options: options,
          theme: ISpectTheme(themeMode: themeMode),
        ),
        child: MaterialApp(
          localizationsDelegates: ISpectLocalization.localizationDelegates,
          supportedLocales: ISpectLocalization.supportedLocales,
          home: LogsScreen(options: options, controller: controller),
        ),
      ),
    );
    controller.setViewMode(mode);
    await tester.pumpAndSettle();
  }

  double contrastOf(WidgetTester tester, Finder finder) {
    final paragraph = tester.renderObject<RenderParagraph>(finder);
    final background = Theme.of(tester.element(finder)).scaffoldBackgroundColor;
    final color = Color.alphaBlend(paragraph.text.style!.color!, background);
    final [darker, lighter] = [
      color.computeLuminance(),
      background.computeLuminance(),
    ]..sort();
    return (lighter + 0.05) / (darker + 0.05);
  }

  for (final themeMode in [ISpectThemeMode.dark, ISpectThemeMode.light]) {
    group('text is readable in the ${themeMode.name} theme', () {
      testWidgets('without requests', (tester) async {
        await pumpView(tester, LogsViewMode.timeline, themeMode);

        for (final text in [
          l10n.timelineEmpty,
          l10n.timelineEmptyHint,
          l10n.search,
        ]) {
          expect(
            contrastOf(tester, find.text(text)),
            greaterThanOrEqualTo(_minTextContrast),
            reason: text,
          );
        }
      });

      testWidgets('with steps', (tester) async {
        logger.logData(
          ISpectLogData(
            'Tap "pay"',
            time: DateTime(2026, 1, 1, 12),
            key: ISpectLogType.userAction.key,
          ),
        );
        await pumpView(tester, LogsViewMode.steps, themeMode);

        for (final text in ['12:00:00', l10n.stepCount(1), l10n.copy]) {
          expect(
            contrastOf(tester, find.text(text)),
            greaterThanOrEqualTo(_minTextContrast),
            reason: text,
          );
        }
      });

      testWidgets('in the log counter', (tester) async {
        logger.info('started');
        await pumpView(tester, LogsViewMode.list, themeMode);

        expect(
          contrastOf(tester, find.text(l10n.logCount(1))),
          greaterThanOrEqualTo(_minTextContrast),
        );
      });
    });
  }
}
