import 'package:auto_route/auto_route.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integrations_example/auto_route.dart';
import 'package:ispect/ispect.dart';
import 'package:material_ui/material_ui.dart';

Widget _page(String name) => Scaffold(body: Text(name));

NamedRouteDef _leaf(String name, String path, {bool initial = false}) =>
    NamedRouteDef(
      name: name,
      path: path,
      initial: initial,
      builder: (_, _) => _page(name),
    );

RootStackRouter _router() => RootStackRouter.build(
  routes: [
    _leaf('Home', '/', initial: true),
    NamedRouteDef(
      name: 'Shell',
      path: '/shell',
      builder: (_, _) => const AutoRouter(),
      children: [_leaf('Inner1', '', initial: true), _leaf('Inner2', 'two')],
    ),
    NamedRouteDef(
      name: 'Tabs',
      path: '/tabs',
      builder: (_, _) => const AutoTabsRouter(
        routes: [NamedRoute('Tab1'), NamedRoute('Tab2')],
      ),
      children: [_leaf('Tab1', 'one'), _leaf('Tab2', 'two')],
    ),
  ],
);

void main() {
  late ISpectLogger logger;

  setUpAll(() {
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    ISpect.initialize(logger);
  });

  setUp(() => logger.clearHistory());
  tearDown(ISpectNavigatorObserver.resetCurrent);

  List<String> routes() => [
    for (final entry in logger.history)
      if (entry.key == ISpectLogType.route.key)
        '${entry.message}'.split('\n').first,
  ];

  Iterable<String> to(List<String> entries, String name) =>
      entries.where((entry) => entry.contains('→ $name ('));

  testWidgets('logs each nested route and tab switch once', (tester) async {
    final observer = ISpectNavigatorObserver();
    ISpectNavigatorObserver.observers(observer: observer);
    final router = _router();

    Future<List<String>> step(VoidCallback action) async {
      final before = routes().length;
      action();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      return routes().sublist(before);
    }

    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router.config(
          navigatorObservers: () => [ISpectAutoRouteObserver(parent: observer)],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(to(routes(), 'Home'), hasLength(1));

    final shell = await step(() => router.navigatePath('/shell'));
    expect(to(shell, 'Shell'), hasLength(1));
    expect(to(shell, 'Inner1'), hasLength(1));

    final inner = await step(() => router.navigatePath('/shell/two'));
    expect(to(inner, 'Inner2'), hasLength(1));
    expect(await step(() => router.maybePopTop()), [
      'Pop | Inner2 (Page) → Inner1 (Page)',
    ]);

    final tabs = await step(() => router.navigatePath('/tabs/one'));
    expect(to(tabs, 'Tabs'), hasLength(1));
    expect(to(tabs, 'Tab1'), isEmpty);

    expect(await step(() => router.navigatePath('/tabs/two')), [
      'Replace | Tab1 (Page) → Tab2 (Page)',
    ]);
    expect(await step(() => router.navigatePath('/tabs/one')), [
      'Replace | Tab2 (Page) → Tab1 (Page)',
    ]);
    expect(await step(() => router.navigatePath('/tabs/two')), [
      'Replace | Tab1 (Page) → Tab2 (Page)',
    ]);
  });
}
