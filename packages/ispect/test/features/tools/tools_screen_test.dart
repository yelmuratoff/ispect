import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/daily_sessions.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/logs_screen.dart';
import 'package:ispect/src/features/network_rules/presentation/screens/network_rules_screen.dart';
import 'package:ispect/src/features/network_rules/presentation/screens/paused_request_screen.dart';
import 'package:ispect/src/features/tools/controllers/active_changes.dart';
import 'package:ispect/src/features/tools/controllers/app_tools.dart';
import 'package:ispect/src/features/tools/presentation/screens/tools_screen.dart';
import 'package:ispect/src/features/tools/presentation/widgets/active_changes_bar.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = ISpectGeneratedLocalizationEn();
  final shared = ISpectNetworkRules.shared;

  setUp(() {
    ISpect.initialize(
      ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false)),
    );
  });

  tearDown(() async {
    shared.reset();
    await ISpect.dispose();
  });

  Widget app(Widget home, {TransitionBuilder? builder}) =>
      ISpectScopeController(
        model: ISpectScopeModel(isISpectEnabled: true),
        child: MaterialApp(
          localizationsDelegates: ISpectLocalization.localizationDelegates,
          supportedLocales: ISpectLocalization.supportedLocales,
          builder: builder,
          darkTheme: ThemeData.dark(),
          home: home,
        ),
      );

  void useSize(WidgetTester tester, Size size) {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  AppTools tools({
    ISpectNetworkRules? rules,
    List<ActiveChangesSource> sources = const [],
  }) {
    final tools = AppTools(rules: rules, sources: sources);
    addTearDown(tools.dispose);
    return tools;
  }

  Widget panelApp(List<PanelAction> actions) => app(
    const SizedBox.shrink(),
    builder: (_, child) => ISpectBuilder.wrap(
      options: ISpectOptions(
        panelBuilder: (context, data) {
          actions
            ..clear()
            ..addAll(data.actions.whereType<PanelAction>());
          return data.child ?? const SizedBox.shrink();
        },
      ),
      child: child!,
    ),
  );

  testWidgets('has no panel entry without configuration', (tester) async {
    final actions = <PanelAction>[];

    await tester.pumpWidget(panelApp(actions));
    await tester.pumpAndSettle();

    expect(actions, isNotEmpty);
    expect(actions.map((action) => action.label), isNot(contains(l10n.tools)));
  });

  group('network rules undo', () {
    const failure = NetworkFailAction(NetworkFailureKind.timeout);
    NetworkRule rule(String id) => NetworkRule(
      id: id,
      name: 'Rule $id',
      match: const NetworkRuleMatch(),
      action: failure,
    );

    Future<ISpectNetworkRules> pumpRules(WidgetTester tester) async {
      useSize(tester, const Size(500, 1200));
      final rules = ISpectNetworkRules();
      await rules.restorePinned(_Storage());
      for (final id in ['a', 'b', 'c']) {
        rules.put(rule(id));
      }
      await rules.setPinned('b', pinned: true);
      await tester.pumpWidget(app(NetworkRulesScreen(rules: rules)));
      await tester.pumpAndSettle();
      return rules;
    }

    Future<void> undo(WidgetTester tester) async {
      await tester.tap(find.text(l10n.screenshotEditorUndo));
      await tester.pumpAndSettle();
    }

    testWidgets('puts a removed rule back in its place', (tester) async {
      final rules = await pumpRules(tester);

      await tester.tap(find.byTooltip(l10n.networkRuleRemove).at(1));
      await tester.pumpAndSettle();
      expect(rules.rules.map((rule) => rule.id), ['a', 'c']);

      await undo(tester);

      expect(rules.rules.map((rule) => rule.id), ['a', 'b', 'c']);
      expect(rules.isPinned('b'), isTrue);
    });

    testWidgets('puts every rule back after a reset', (tester) async {
      final rules = await pumpRules(tester);

      await tester.tap(find.byTooltip(l10n.resetAll));
      await tester.pumpAndSettle();
      expect(rules.rules, isEmpty);

      await undo(tester);

      expect(rules.rules.map((rule) => rule.id), ['a', 'b', 'c']);
      expect(rules.isPinned('b'), isTrue);
      expect(rules.isPinned('a'), isFalse);
    });
  });

  testWidgets('opens Tools from the log viewer menu without a client', (
    tester,
  ) async {
    useSize(tester, const Size(1200, 3200));
    expect(shared.clients, isEmpty);
    await tester.pumpWidget(app(const LogsScreen(options: ISpectOptions())));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.more_horiz_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text(l10n.toolsDesc), findsOneWidget);
    await tester.tap(find.text(l10n.tools));
    await tester.pumpAndSettle();

    expect(find.byType(ToolsScreen), findsOneWidget);
  });

  testWidgets('puts a paused request before the active changes', (
    tester,
  ) async {
    const pauseRule = NetworkRule(
      id: 'pause',
      name: 'Pause',
      match: NetworkRuleMatch(),
      action: NetworkPauseAction(),
    );
    shared
      ..attach('dio')
      ..put(const NetworkRule.offline())
      ..put(NetworkRule.slowNetwork())
      ..put(pauseRule);
    unawaited(
      shared.pause(
        const NetworkRuleHit(pauseRule),
        NetworkReplayRequest(
          method: 'GET',
          uri: Uri.parse('https://api.example.com/users'),
        ),
      ),
    );
    final actions = <PanelAction>[];
    await tester.pumpWidget(panelApp(actions));
    await tester.pumpAndSettle();

    final entry = actions.singleWhere((action) => action.label == l10n.tools);
    expect(entry.badge?.label, '1');
    expect(entry.tooltip, l10n.pausedRequestsCount(1));

    entry.onPressed();
    await tester.pumpAndSettle();

    expect(find.byType(PausedRequestScreen), findsOneWidget);
    expect(find.byType(ToolsScreen), findsNothing);
    shared.releaseAll();
    await tester.pumpAndSettle();
  });

  testWidgets('shows a restored offline rule in the badge at once', (
    tester,
  ) async {
    final storage = _Storage();
    await tester.runAsync(() async {
      final earlier = ISpectNetworkRules();
      await earlier.restorePinned(storage);
      earlier.put(const NetworkRule.offline());
      await earlier.setPinned('offline', pinned: true);
    });
    shared.attach('dio');
    final restored = shared.restorePinned(storage);
    await tester.pump();
    await restored;
    final actions = <PanelAction>[];

    await tester.pumpWidget(panelApp(actions));

    final entry = actions.singleWhere((action) => action.label == l10n.tools);
    expect(entry.badge?.label, '1');
    await tester.pumpAndSettle();
  });

  for (final (count, text) in [
    (0, null),
    (1, l10n.activeChanges('Change 0')),
    (2, l10n.activeChanges('Change 0, Change 1')),
    (5, l10n.activeChangesMore('Change 0, Change 1', 3)),
  ]) {
    testWidgets('the bar with $count changes', (tester) async {
      await tester.pumpWidget(
        app(
          Scaffold(
            body: ActiveChangesBar(tools: tools(sources: [_Source(count)])),
          ),
        ),
      );
      await tester.pumpAndSettle();

      if (text == null) {
        expect(find.text(l10n.resetAll), findsNothing);
      } else {
        expect(find.text(text), findsOneWidget);
      }
    });
  }

  testWidgets('the bar opens Tools', (tester) async {
    await tester.pumpWidget(
      app(
        Scaffold(
          body: ActiveChangesBar(tools: tools(sources: [_Source(1)])),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(l10n.activeChanges('Change 0')));
    await tester.pumpAndSettle();

    expect(find.byType(ToolsScreen), findsOneWidget);
  });

  testWidgets('says that a change could not be reset', (tester) async {
    final subject = tools(sources: [_Source(1, fails: true)]);
    await tester.pumpWidget(app(ToolsScreen(tools: subject)));
    await tester.pumpAndSettle();

    await tester.tap(find.text(l10n.resetAll));
    await tester.pumpAndSettle();

    expect(find.text(l10n.resetFailed), findsOneWidget);
    expect(find.text(l10n.activeChanges('Change 0')), findsOneWidget);
  });

  testWidgets('shows the setup code and opens the network rules', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(ToolsScreen(tools: tools(rules: ISpectNetworkRules()))),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('ISpectDioRulesInterceptor'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNothing);
    expect(find.text(l10n.launches), findsNothing);

    await tester.tap(find.text(l10n.networkRules));
    await tester.pumpAndSettle();

    expect(find.byType(NetworkRulesScreen), findsOneWidget);
  });

  group('with a file history', () {
    setUp(() async {
      await ISpect.dispose();
      ISpect.initialize(
        ISpectLogger(
          options: ISpectLoggerOptions(useConsoleLogs: false),
          history: _History(),
        ),
      );
    });

    testWidgets('opens the launches', (tester) async {
      await tester.pumpWidget(app(ToolsScreen(tools: tools())));
      await tester.pumpAndSettle();

      await tester.tap(find.text(l10n.launches));
      await tester.pumpAndSettle();

      expect(find.byType(DailySessionsScreen), findsOneWidget);
    });
  });

  for (final width in [360.0, 1200.0]) {
    for (final brightness in Brightness.values) {
      testWidgets('fits $width px at 200% text in ${brightness.name}', (
        tester,
      ) async {
        useSize(tester, Size(width, 800));
        tester.platformDispatcher
          ..textScaleFactorTestValue = 2
          ..platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        final rules = ISpectNetworkRules()
          ..attach('dio')
          ..put(const NetworkRule.offline());

        await tester.pumpWidget(app(ToolsScreen(tools: tools(rules: rules))));
        await tester.pumpAndSettle();

        expect(find.byType(SwitchListTile), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      });
    }
  }

  const respond = NetworkRule(
    id: 'mock',
    name: 'Mock',
    match: NetworkRuleMatch(),
    action: NetworkRespondAction(),
  );

  Finder pin() => find.byIcon(Icons.push_pin_outlined);

  testWidgets('hides the pin button without a storage', (tester) async {
    final rules = ISpectNetworkRules()..put(respond);

    await tester.pumpWidget(app(NetworkRulesScreen(rules: rules)));
    await tester.pumpAndSettle();

    expect(pin(), findsNothing);
  });

  testWidgets('pins a mock and says how it is saved', (tester) async {
    final rules = ISpectNetworkRules()..put(respond);
    await tester.runAsync(() => rules.restorePinned(_Storage()));
    await tester.pumpWidget(app(NetworkRulesScreen(rules: rules)));
    await tester.pumpAndSettle();

    await tester.tap(pin());
    await tester.pumpAndSettle();

    expect(rules.isPinned('mock'), isTrue);
    expect(find.text(l10n.networkRulePinSaved), findsOneWidget);
  });

  testWidgets('pins the offline preset', (tester) async {
    final rules = ISpectNetworkRules()
      ..attach('dio')
      ..put(const NetworkRule.offline());
    await tester.runAsync(() => rules.restorePinned(_Storage()));
    await tester.pumpWidget(app(NetworkRulesScreen(rules: rules)));
    await tester.pumpAndSettle();

    await tester.tap(pin());
    await tester.pumpAndSettle();

    expect(rules.isPinned(const NetworkRule.offline().id), isTrue);
    expect(find.text(l10n.networkRulePinSaved), findsNothing);
  });

  testWidgets('says how a mock is saved only once', (tester) async {
    const second = NetworkRule(
      id: 'second',
      name: 'Second',
      match: NetworkRuleMatch(),
      action: NetworkRespondAction(),
    );
    final rules = ISpectNetworkRules()
      ..put(respond)
      ..put(second);
    await tester.runAsync(() => rules.restorePinned(_Storage()));
    await tester.pumpWidget(app(NetworkRulesScreen(rules: rules)));
    await tester.pumpAndSettle();

    await tester.tap(pin().first);
    await tester.pumpAndSettle();
    expect(find.text(l10n.networkRulePinSaved), findsOneWidget);
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first)
        .clearSnackBars();
    await tester.pumpAndSettle();

    await tester.tap(pin());
    await tester.pumpAndSettle();

    expect(rules.isPinned('second'), isTrue);
    expect(find.text(l10n.networkRulePinSaved), findsNothing);
  });

  testWidgets('the rules screen says that a pin could not be removed', (
    tester,
  ) async {
    final storage = _Storage();
    final rules = ISpectNetworkRules()
      ..attach('dio')
      ..put(const NetworkRule.offline());
    await tester.runAsync(() => rules.restorePinned(storage));
    await tester.pumpWidget(app(NetworkRulesScreen(rules: rules)));
    await tester.pumpAndSettle();
    await tester.tap(pin());
    await tester.pumpAndSettle();
    storage.failsToWrite = true;

    await tester.tap(find.byTooltip(l10n.resetAll));
    await tester.pumpAndSettle();

    expect(rules.rules, isEmpty);
    expect(find.text(l10n.resetFailed), findsOneWidget);
  });

  testWidgets('disables the pin of a rule that cannot be saved', (
    tester,
  ) async {
    final rules = ISpectNetworkRules()
      ..put(
        NetworkRule(
          id: 'mock',
          name: 'Mock',
          match: const NetworkRuleMatch(),
          action: NetworkRespondAction(body: DateTime(2026)),
        ),
      );
    await tester.runAsync(() => rules.restorePinned(_Storage()));

    await tester.pumpWidget(app(NetworkRulesScreen(rules: rules)));
    await tester.pumpAndSettle();

    final button = tester.widget<IconButton>(
      find.ancestor(of: pin(), matching: find.byType(IconButton)),
    );
    expect(button.onPressed, isNull);
    expect(find.textContaining(l10n.networkRulePinUnavailable), findsOneWidget);
  });
}

final class _Source extends ChangeNotifier implements ActiveChangesSource {
  _Source(this.count, {this.fails = false});

  final int count;
  final bool fails;

  @override
  List<ActiveChange> get activeChanges => [
    for (var i = 0; i < count; i++)
      ActiveChange(id: '$i', summary: 'Change $i', label: (_) => 'Change $i'),
  ];

  @override
  Future<bool> resetChanges() async => !fails;
}

final class _History implements FileLogHistory {
  @override
  List<ISpectLogData> get history => const [];

  @override
  void add(ISpectLogData data) {}

  @override
  void clear() {}

  @override
  void dispose() {}

  @override
  Future<void> saveToDailyFile() async {}

  @override
  String get sessionDirectory => 'sessions';

  @override
  Future<List<DateTime>> getAvailableLogDates() async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Storage extends ISpectStorage {
  _Storage() : super(id: 'memory', name: 'Memory', allowsChanges: true);

  final Map<String, Object> values = {};
  bool failsToWrite = false;

  @override
  Future<List<String>> keys() async => values.keys.toList();

  @override
  Future<Object?> read(String key) async => values[key];

  @override
  Future<void> write(String key, Object value) async {
    if (failsToWrite) throw StateError('write failed');
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async => values.remove(key);
}
