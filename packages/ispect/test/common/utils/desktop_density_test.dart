import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/logs_screen.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/log_card.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/step_tile.dart';
import 'package:material_ui/material_ui.dart';

const _touch = {
  TargetPlatform.android,
  TargetPlatform.fuchsia,
  TargetPlatform.iOS,
};

void main() {
  for (final platform in TargetPlatform.values) {
    final isTouch = _touch.contains(platform);
    final target = isTouch ? 48.0 : 32.0;
    final only = TargetPlatformVariant.only(platform);

    group(platform.name, () {
      setUp(() {
        final logger = ISpectLogger(
          options: ISpectLoggerOptions(useConsoleLogs: false),
        );
        ISpect.initialize(logger);
        addTearDown(ISpect.dispose);
        logger
          ..clearHistory()
          ..logData(
            ISpectLogData('Tap "pay"', key: ISpectLogType.userAction.key),
          );
      });

      Future<ISpectViewController> pumpScreen(
        WidgetTester tester, {
        double width = 800,
      }) async {
        tester.view
          ..physicalSize = Size(width, 700)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final controller = ISpectViewController();
        addTearDown(controller.dispose);
        const options = ISpectOptions(recordUserActions: true);
        await tester.pumpWidget(
          ISpectScopeController(
            model: ISpectScopeModel(isISpectEnabled: true, options: options),
            child: MaterialApp(
              localizationsDelegates: ISpectLocalization.localizationDelegates,
              supportedLocales: ISpectLocalization.supportedLocales,
              home: LogsScreen(options: options, controller: controller),
            ),
          ),
        );
        await tester.pumpAndSettle();
        return controller;
      }

      testWidgets('the app bar is ${isTouch ? 'full' : 'compact'} at 800 px', (
        tester,
      ) async {
        await pumpScreen(tester);

        final context = tester.element(find.byType(SearchBar));
        expect(
          context.ispectAppBarToolbarHeight,
          isTouch ? isNull : ISpectDesktopMetrics.toolbarHeight,
        );
        expect(
          context.ispectInputMinHeight,
          isTouch
              ? ISpectDesktopMetrics.defaultInputMinHeight
              : ISpectDesktopMetrics.inputMinHeight,
        );
      }, variant: only);

      testWidgets('the app bar stays compact on a wide window', (tester) async {
        await pumpScreen(tester, width: 1200);

        expect(
          tester.element(find.byType(SearchBar)).ispectAppBarToolbarHeight,
          ISpectDesktopMetrics.toolbarHeight,
        );
      }, variant: only);

      testWidgets('rows and buttons are at least $target px', (tester) async {
        final controller = await pumpScreen(tester);
        final icons = find.byType(SquareIconButton);
        for (var i = 0; i < tester.widgetList(icons).length; i++) {
          expect(tester.getSize(icons.at(i)), Size.square(target));
        }
        Rect chip(int index) => tester.getRect(
          find.descendant(of: icons.at(index), matching: find.byType(Ink)),
        );
        expect(chip(1).left - chip(0).right, greaterThanOrEqualTo(4));

        controller.setViewMode(LogsViewMode.steps);
        await tester.pumpAndSettle();

        expect(
          tester.getSize(find.byType(StepTile)).height,
          inInclusiveRange(target, isTouch ? 48 : 40),
        );
        expect(
          tester
              .getSize(
                find.ancestor(
                  of: find.byIcon(Icons.copy_rounded),
                  matching: find.byWidgetPredicate(
                    (widget) => widget is TextButton,
                  ),
                ),
              )
              .height,
          target,
        );
        expect(tester.takeException(), isNull);
      }, variant: only);
    });
  }
}
