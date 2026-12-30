import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integrations_example/go_router.dart';
import 'package:ispect/ispect.dart';
import 'package:material_ui/material_ui.dart';

const _secret = 'raw-secret-value';

Widget _page(String name) => Scaffold(body: Text(name));

GoRouter _router({required bool notify}) => GoRouter(
  initialLocation: '/a',
  observers: ISpectNavigatorObserver.observers(
    observer: ISpectNavigatorObserver(),
  ),
  routes: [
    ShellRoute(
      observers: ISpectNavigatorObserver.nested(),
      notifyRootObserver: notify,
      builder: (_, _, child) => child,
      routes: [
        GoRoute(
          path: '/a',
          name: 'a',
          builder: (_, _) => _page('A'),
          routes: [
            GoRoute(
              path: 'detail/:id',
              name: 'detail',
              builder: (_, _) => _page('Detail'),
            ),
          ],
        ),
        GoRoute(path: '/b', name: 'b', builder: (_, _) => _page('B')),
      ],
    ),
    StatefulShellRoute.indexedStack(
      notifyRootObserver: notify,
      builder: (_, _, shell) => ISpectTabObserver(
        currentIndex: shell.currentIndex,
        names: const ['t1', 't2'],
        child: shell,
      ),
      branches: [
        StatefulShellBranch(
          observers: ISpectNavigatorObserver.nested(),
          routes: [
            GoRoute(path: '/t1', name: 't1', builder: (_, _) => _page('T1')),
          ],
        ),
        StatefulShellBranch(
          observers: ISpectNavigatorObserver.nested(),
          routes: [
            GoRoute(
              path: '/t2',
              name: 't2',
              builder: (_, _) => _page('T2'),
              routes: [
                GoRoute(
                  path: 'item',
                  name: 'item',
                  builder: (_, _) => _page('Item'),
                ),
              ],
            ),
          ],
        ),
      ],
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

  for (final notify in [true, false]) {
    testWidgets('logs each route and tab switch once, notify=$notify', (
      tester,
    ) async {
      final router = _router(notify: notify);

      Future<List<String>> step(VoidCallback action) async {
        final before = routes().length;
        action();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        return routes().sublist(before);
      }

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
      expect(to(routes(), 'a'), hasLength(1));

      final pushed = await step(
        () => router.push<void>('/a/detail/42?token=$_secret'),
      );
      expect(to(pushed, 'detail'), hasLength(1));
      expect(await step(() => router.pop()), [
        'Pop | detail (Page) → a (Page)',
      ]);

      expect(to(await step(() => router.go('/b')), 'b'), hasLength(1));
      expect(to(await step(() => router.go('/t1')), 't1'), hasLength(1));

      final first = await step(() => router.go('/t2'));
      expect(
        first.where((entry) => entry == 'Replace | t1 (Page) → t2 (Page)'),
        hasLength(1),
      );
      expect(
        to(first, 't2').where((entry) => entry.startsWith('Push')),
        hasLength(1),
      );

      expect(await step(() => router.go('/t1')), [
        'Replace | t2 (Page) → t1 (Page)',
      ]);
      expect(await step(() => router.go('/t2')), [
        'Replace | t1 (Page) → t2 (Page)',
      ]);

      final item = await step(() => router.push<void>('/t2/item'));
      expect(to(item, 'item'), hasLength(1));
      expect(await step(() => router.pop()), ['Pop | item (Page) → t2 (Page)']);

      expect(
        logger.history.map((entry) => entry.textMessage).join(),
        isNot(contains(_secret)),
      );
    });
  }
}
