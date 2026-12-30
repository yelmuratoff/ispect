import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/observers/transition.dart';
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

  const skip = !kISpectEnabled;

  List<String> routeMessages() => [
    for (final entry in logger.history)
      if (entry.key == ISpectLogType.route.key) entry.message ?? '',
  ];

  Iterable<String?> destinations(ISpectNavigatorObserver observer) =>
      observer.transitions.map((transition) => transition.to?.name);

  testWidgets('one shared observer in two navigators asserts', (tester) async {
    final shared = ISpectNavigatorObserver();
    final errors = <Object>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (details) => errors.add(details.exception);
    try {
      await tester.pumpWidget(
        MaterialApp(
          navigatorObservers: [shared],
          home: _inner(GlobalKey<NavigatorState>(), [shared]),
        ),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    } finally {
      FlutterError.onError = previous;
    }

    expect(errors, contains(isA<AssertionError>()));
  });

  testWidgets('nested observers log routes of the inner navigator', (
    tester,
  ) async {
    final parent = ISpectNavigatorObserver();
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [parent],
        home: _inner(key, ISpectNavigatorObserver.nested(parent: parent)),
      ),
    );

    key.currentState!.push(_route('details')).ignore();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      routeMessages().where((message) => message.contains('→ details')),
      hasLength(1),
    );
  }, skip: skip);

  testWidgets('two calls of nested() can serve two navigators', (tester) async {
    final parent = ISpectNavigatorObserver();
    final first = ISpectNavigatorObserver.nested(parent: parent);
    final second = ISpectNavigatorObserver.nested(parent: parent);

    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            Expanded(
              child: _inner(GlobalKey<NavigatorState>(), first, 'first'),
            ),
            Expanded(
              child: _inner(GlobalKey<NavigatorState>(), second, 'second'),
            ),
          ],
        ),
      ),
    );

    expect(first.single, isNot(same(second.single)));
    expect(tester.takeException(), isNull);
    expect(destinations(parent), containsAll(<String>['first', 'second']));
  }, skip: skip);

  testWidgets('an event that root and nested both report is logged once', (
    tester,
  ) async {
    var pushes = 0;
    final parent = ISpectNavigatorObserver(onPush: (_, __) => pushes++);
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        home: _inner(key, [
          parent,
          ...ISpectNavigatorObserver.nested(parent: parent),
        ]),
      ),
    );

    key.currentState!.push(_route('details')).ignore();
    await tester.pumpAndSettle();
    key.currentState!.pop();
    await tester.pumpAndSettle();

    expect(pushes, 2);
    expect(routeMessages(), hasLength(3));
    expect(parent.transitions.map((transition) => transition.type), [
      TransitionType.push,
      TransitionType.push,
      TransitionType.pop,
    ]);
  }, skip: skip);

  testWidgets('nested routes appear in transitions of the parent', (
    tester,
  ) async {
    final parent = ISpectNavigatorObserver();
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [parent],
        home: _inner(key, ISpectNavigatorObserver.nested(parent: parent)),
      ),
    );

    key.currentState!.push(_route('details')).ignore();
    await tester.pumpAndSettle();

    expect(destinations(parent), containsAll(<String>['inner', 'details']));
  }, skip: skip);

  testWidgets(
    'nested() without a parent reports to the observer that observers() '
    'installs later',
    (tester) async {
      final nested = ISpectNavigatorObserver.nested();
      final root = ISpectNavigatorObserver.observers();
      await tester.pumpWidget(
        MaterialApp(
          navigatorObservers: root,
          home: _inner(GlobalKey<NavigatorState>(), nested),
        ),
      );

      expect(destinations(ISpectNavigatorObserver.current!), contains('inner'));
    },
    skip: skip,
  );

  test(
    'recordTab logs a replace from Home to Profile and adds a transition',
    () {
      final observer = ISpectNavigatorObserver()
        ..recordTab(name: 'Profile', previous: 'Home');

      expect(routeMessages(), ['Replace | Home (Page) → Profile (Page)']);
      final transition = observer.transitions.single;
      expect(transition.type, TransitionType.replace);
      expect(transition.from?.name, 'Home');
      expect(transition.to?.name, 'Profile');
    },
    skip: skip,
  );

  test('recordTab redacts a token in the name', () {
    final observer = ISpectNavigatorObserver()
      ..recordTab(
        name: '/profile?token=TAB_SECRET',
        previous: '/home?token=PREVIOUS_SECRET',
      );

    final captured = '${routeMessages()} ${observer.transitions}';
    expect(captured, contains('/profile'));
    expect(captured, isNot(contains('TAB_SECRET')));
    expect(captured, isNot(contains('PREVIOUS_SECRET')));
  }, skip: skip);
}

Widget _inner(
  GlobalKey<NavigatorState> key,
  List<NavigatorObserver> observers, [
  String name = 'inner',
]) => Navigator(
  key: key,
  observers: observers,
  initialRoute: name,
  onGenerateRoute: (settings) => _route(settings.name!),
);

Route<void> _route(String name) => MaterialPageRoute<void>(
  settings: RouteSettings(name: name),
  builder: (_) => const SizedBox.shrink(),
);
