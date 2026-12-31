import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late ISpectLogger logger;

  setUp(() {
    ISpectNavigatorObserver.resetCurrent();
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    ISpect.initialize(logger, force: true);
  });

  tearDown(() async {
    await ISpect.dispose();
    ISpectNavigatorObserver.resetCurrent();
  });

  PageRoute<void> page(String name) => MaterialPageRoute<void>(
    settings: RouteSettings(name: name),
    builder: (_) => const SizedBox.shrink(),
  );

  DialogRoute<void> dialog(BuildContext context) =>
      DialogRoute<void>(context: context, builder: (_) => const SizedBox());

  Future<BuildContext> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    return tester.element(find.byType(SizedBox));
  }

  Iterable<String> steps() =>
      SessionSteps.of(logger.history).map((step) => step.text);

  group('a pop is logged when its push was', () {
    test('returning from an app page', () {
      final home = page('/home');
      final details = page('/details');
      ISpectNavigatorObserver()
        ..didPush(details, home)
        ..didPop(details, home);

      expect(steps(), ['Opened /details', 'Returned to /home']);
    });

    test('returning from an ISpect page is not a step', () {
      final home = page('/home');
      final viewer = page('ISpect Log Screen');
      final observer = ISpectNavigatorObserver()
        ..didPush(viewer, home)
        ..didPop(viewer, home);

      expect(steps(), isEmpty);
      expect(observer.transitions, isEmpty);
    });

    test('returning from an ISpect page is logged on request', () {
      final home = page('/home');
      final viewer = page('ISpect Log Screen');
      ISpectNavigatorObserver(isLogInternalRoutes: true)
        ..didPush(viewer, home)
        ..didPop(viewer, home);

      expect(steps(), ['Opened ISpect Log Screen', 'Returned to /home']);
    });

    testWidgets('closing a dialog is not a step by default', (tester) async {
      final route = dialog(await pumpApp(tester));
      final home = page('/home');
      ISpectNavigatorObserver()
        ..didPush(route, home)
        ..didPop(route, home);

      expect(steps(), isEmpty);
    });

    testWidgets('closing a dialog is logged with isLogModals', (tester) async {
      final route = dialog(await pumpApp(tester));
      final home = page('/home');
      ISpectNavigatorObserver(isLogModals: true)
        ..didPush(route, home)
        ..didPop(route, home);

      expect(steps(), hasLength(2));
      expect(steps().last, 'Returned to /home');
    });
  }, skip: !kISpectEnabled);
}
