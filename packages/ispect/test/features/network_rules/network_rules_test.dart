import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/widgets/resizable_split_view.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/logs_screen.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/desktop_log_row.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_badges.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_card.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_desktop_row.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_detail_view.dart';
import 'package:ispect/src/features/network_rules/controllers/paused_request_controller.dart';
import 'package:ispect/src/features/network_rules/presentation/screens/network_rules_screen.dart';
import 'package:ispect/src/features/network_rules/presentation/screens/paused_request_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/http_logs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = ISpectGeneratedLocalizationEn();
  final rules = ISpectNetworkRules.shared;
  late ISpectLogger logger;

  setUp(() {
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    ISpect.initialize(logger);
  });

  tearDown(() async {
    rules.reset();
    await ISpect.dispose();
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    required Widget home,
    TransitionBuilder? wrap,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ISpectScopeController(
        model: ISpectScopeModel(
          isISpectEnabled: true,
          options: const ISpectOptions(),
        ),
        child: MaterialApp(
          localizationsDelegates: ISpectLocalization.localizationDelegates,
          supportedLocales: ISpectLocalization.supportedLocales,
          builder: (context, child) {
            final media = MediaQuery.of(context);
            final scaler = TextScaler.linear(textScale);
            return MediaQuery(
              data: media.copyWith(textScaler: scaler),
              child: wrap == null ? child! : wrap(context, child),
            );
          },
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Offset stashedTab(WidgetTester tester) {
    final host = tester.renderObject(
      find.byWidgetPredicate((w) => w.runtimeType.toString() == 'PanelHost'),
    );
    bool isInPanel(Object target) {
      var node = target is RenderObject ? target : null;
      while (node != null) {
        if (identical(node, host)) return true;
        node = node.parent;
      }
      return false;
    }

    final rows = <double>[];
    for (var y = 0.0; y < 800; y += 4) {
      final result = HitTestResult();
      WidgetsBinding.instance.hitTestInView(
        result,
        Offset(390, y),
        tester.view.viewId,
      );
      if (result.path.any((entry) => isInPanel(entry.target))) rows.add(y);
    }
    return Offset(390, (rows.first + rows.last) / 2);
  }

  testWidgets('switches offline on and off in four taps', (tester) async {
    rules.attach('dio');
    await pumpApp(
      tester,
      home: const SizedBox.shrink(),
      wrap: (context, child) => ISpectBuilder.wrap(child: child!),
      size: const Size(400, 800),
    );
    final label = l10n.networkRuleOffline;
    final offline = find.widgetWithText(SwitchListTile, label);

    await tester.tapAt(stashedTab(tester));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    await tester.tap(offline);
    await tester.pumpAndSettle();

    expect(rules.rules.map((rule) => rule.id), ['offline']);

    await tester.tap(offline);
    await tester.pumpAndSettle();

    expect(rules.isActive, isFalse);
  });

  testWidgets('reset all empties the rules and hides the bar', (tester) async {
    rules.put(const NetworkRule.offline());
    await pumpApp(tester, home: const LogsScreen(options: ISpectOptions()));
    final text = l10n.activeChanges(l10n.networkRuleOffline);
    final summary = find.text(text);
    expect(summary, findsOneWidget);

    await tester.tap(find.text(l10n.resetAll));
    await tester.pumpAndSettle();

    expect(rules.rules, isEmpty);
    expect(summary, findsNothing);
  });

  testWidgets('shows the setup line when no client is attached', (
    tester,
  ) async {
    await pumpApp(
      tester,
      home: NetworkRulesScreen(rules: ISpectNetworkRules()),
    );

    expect(find.textContaining('ISpectDioRulesInterceptor'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNothing);
    expect(find.text(l10n.networkRulesEmpty), findsOneWidget);
  });

  testWidgets('says that ISpect mocked a call', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpApp(
      tester,
      home: LogsScreen(
        options: const ISpectOptions(),
        logs: httpLogs(
          'mocked',
          rule: {'id': 'mock', 'name': 'Mock', 'action': 'respond'},
        ),
      ),
    );

    expect(find.text(l10n.mockedByIspect), findsOneWidget);
    expect(find.bySemanticsLabel(l10n.mockedByIspect), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('fits 360 px at 200% text', (tester) async {
    rules
      ..attach('dio')
      ..put(const NetworkRule.offline())
      ..put(NetworkRule.slowNetwork())
      ..put(
        const NetworkRule(
          id: 'mock',
          name: 'A mock rule with a rather long descriptive name',
          match: NetworkRuleMatch(),
          action: NetworkRespondAction(),
        ),
      );
    const size = Size(360, 800);

    await pumpApp(
      tester,
      home: const NetworkRulesScreen(),
      size: size,
      textScale: 2,
    );
    expect(tester.takeException(), isNull);

    await pumpApp(
      tester,
      home: LogsScreen(
        key: UniqueKey(),
        options: const ISpectOptions(),
        logs: httpLogs(
          'delayed',
          rule: {'id': 'slow-network', 'name': 'Slow', 'action': 'delay'},
        ),
      ),
      size: size,
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
  });

  for (final mockedFirst in [true, false]) {
    final order = mockedFirst ? 'before' : 'after';
    testWidgets('keeps a mocked call $order a real one in its own row', (
      tester,
    ) async {
      const rule = {'id': 'mock', 'name': 'Mock', 'action': 'respond'};
      await pumpApp(
        tester,
        home: LogsScreen(
          options: const ISpectOptions(),
          logs: [
            ...httpLogs('first', body: 'ok', rule: mockedFirst ? rule : null),
            ...httpLogs(
              'second',
              body: 'ok',
              rule: mockedFirst ? null : rule,
              time: DateTime(2026, 1, 1, 12, 0, 1),
            ),
          ],
        ),
      );

      expect(find.byType(NetworkTransactionCard), findsNWidgets(2));
      expect(find.byType(NetworkRuleBadge), findsOneWidget);
    });
  }

  testWidgets('fits the rules screen at 1200 px and 200% text', (tester) async {
    rules
      ..attach('dio')
      ..put(const NetworkRule.offline())
      ..put(
        const NetworkRule(
          id: 'mock',
          name: 'A mock rule with a rather long descriptive name',
          match: NetworkRuleMatch(),
          action: NetworkRespondAction(),
        ),
      );

    await pumpApp(
      tester,
      home: const NetworkRulesScreen(),
      size: const Size(1200, 800),
      textScale: 2,
    );

    expect(find.byType(SwitchListTile), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  const failed = {'id': 'offline', 'name': 'Offline', 'action': 'fail'};

  Future<void> narrowList(WidgetTester tester) async {
    await tester.drag(
      find.descendant(
        of: find.byType(ResizableSplitView),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is GestureDetector &&
              widget.onHorizontalDragUpdate != null,
        ),
      ),
      const Offset(-600, 0),
    );
    await tester.pumpAndSettle();
  }

  void expectBadge(WidgetTester tester, Finder row) {
    final badge = find.descendant(
      of: row,
      matching: find.byType(NetworkRuleBadge),
    );
    expect(badge, findsOneWidget);
    expect(tester.getSemantics(badge), isSemantics(label: l10n.failedByIspect));
    expect(tester.takeException(), isNull);
  }

  for (final paired in [true, false]) {
    final kind = paired ? 'transaction' : 'log';
    final row = find.byType(
      paired ? NetworkTransactionDesktopRow : DesktopLogRow,
    );
    late ISpectViewController controller;
    late ISpectLogData failedCall;

    Future<void> pumpLogs(
      WidgetTester tester, {
      required Size size,
      double textScale = 1,
    }) async {
      final pair = httpLogs('failed', rule: failed);
      failedCall = pair.last;
      controller = ISpectViewController(groupHttpLogs: paired);
      addTearDown(controller.dispose);
      await pumpApp(
        tester,
        home: LogsScreen(
          options: const ISpectOptions(),
          controller: controller,
          logs: paired ? pair : [failedCall],
        ),
        size: size,
        textScale: textScale,
      );
      expect(row, findsOneWidget);
    }

    Future<void> openDetail(WidgetTester tester) async {
      controller.selectAndFollowDetail(failedCall);
      await tester.pumpAndSettle();
      expect(find.byType(LogDetailView), findsOneWidget);
    }

    testWidgets('marks a desktop $kind row at 1200 px and 200% text', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpLogs(tester, size: const Size(1200, 800), textScale: 2);
      expectBadge(tester, row);

      await openDetail(tester);

      expectBadge(tester, row);
      semantics.dispose();
    });

    testWidgets('marks a desktop $kind row in the narrowest list', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpLogs(tester, size: const Size(1024, 768));
      await openDetail(tester);

      await narrowList(tester);

      expect(tester.getSize(row).width, lessThan(360));
      expectBadge(tester, row);
      semantics.dispose();
    });
  }

  test('logs rules that are turned on and off', () async {
    rules.put(const NetworkRule.offline());
    await Future<void>.delayed(Duration.zero);
    rules.reset();
    await Future<void>.delayed(Duration.zero);

    expect(
      logger.history
          .where((log) => log.key == ISpectLogType.appChange.key)
          .map((log) => log.message),
      ['ISpect network rule on: Offline', 'ISpect network rule off: Offline'],
    );
  });

  test('logs rules that are already on at initialization', () async {
    await ISpect.dispose();
    rules.put(const NetworkRule.offline());
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));

    ISpect.initialize(logger);
    await Future<void>.delayed(Duration.zero);

    final changes = logger.history.where(
      (log) => log.key == ISpectLogType.appChange.key,
    );
    expect(changes.map((log) => log.message), [
      'ISpect network rule on: Offline',
    ]);
  });

  testWidgets('closing the paused request screen releases the request', (
    tester,
  ) async {
    const rule = NetworkRule(
      id: 'pause',
      name: 'Pause',
      match: NetworkRuleMatch(),
      action: NetworkPauseAction(),
    );
    rules.put(rule);
    PausedRequestDecision? decision;
    unawaited(
      rules
          .pause(
            const NetworkRuleHit(rule),
            NetworkReplayRequest(
              method: 'GET',
              uri: Uri.parse('https://api.example.com/users'),
            ),
          )
          .then((value) => decision = value),
    );

    await pumpApp(
      tester,
      home: PausedRequestScreen(request: rules.paused.single),
      size: const Size(360, 800),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    expect(find.text(l10n.pausedRequestLiveValues), findsOneWidget);
    expect(decision, isNull);

    await pumpApp(tester, home: const SizedBox.shrink());

    expect(decision, isA<ContinuePausedRequest>());
    expect(rules.paused, isEmpty);
  });

  testWidgets('the paused request screen has an empty state', (tester) async {
    await pumpApp(tester, home: const PausedRequestScreen());

    expect(find.text(l10n.pausedRequestReleased), findsOneWidget);
  });

  Future<PausedRequestDecision> pauseRequest() {
    const rule = NetworkRule(
      id: 'pause',
      name: 'Pause',
      match: NetworkRuleMatch(),
      action: NetworkPauseAction(),
    );
    rules.put(rule);
    return rules.pause(
      const NetworkRuleHit(rule),
      NetworkReplayRequest(
        method: 'POST',
        uri: Uri.parse('https://api.example.com/users'),
        headers: const {'x-test': 'old'},
        body: const JsonReplayBody({'name': 'old'}),
      ),
    );
  }

  testWidgets('disposing the panel releases a paused request', (tester) async {
    PausedRequestDecision? decision;
    unawaited(pauseRequest().then((value) => decision = value));
    await pumpApp(
      tester,
      home: const SizedBox.shrink(),
      wrap: (context, child) => ISpectBuilder.wrap(child: child!),
    );
    expect(decision, isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    expect(decision, isA<ContinuePausedRequest>());
    expect(rules.paused, isEmpty);
  });

  Future<void> openPausedRequest(WidgetTester tester) async {
    await pumpApp(
      tester,
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PausedRequestScreen(request: rules.paused.single),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> enter(
    WidgetTester tester,
    PausedRequestField field,
    String value,
  ) => tester.enterText(
    find.descendant(
      of: find.byKey(ValueKey(field)),
      matching: find.byType(EditableText),
    ),
    value,
  );

  Future<void> choose(WidgetTester tester, String label) async {
    await tester.tap(find.widgetWithText(ChoiceChip, label));
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
  }

  testWidgets('submits an edited header and body', (tester) async {
    PausedRequestDecision? decision;
    unawaited(pauseRequest().then((value) => decision = value));
    await openPausedRequest(tester);

    await enter(tester, PausedRequestField.headers, 'x-test: new');
    await enter(tester, PausedRequestField.body, '{"name":"new"}');
    await submit(tester);

    final edited = (decision! as ContinuePausedRequest).edited!;
    expect(edited.headers, {'x-test': 'new'});
    expect((edited.body! as JsonReplayBody).value, {'name': 'new'});
    expect(find.byType(PausedRequestScreen), findsNothing);
  });

  testWidgets('keeps the request paused on invalid input', (tester) async {
    PausedRequestDecision? decision;
    unawaited(pauseRequest().then((value) => decision = value));
    await openPausedRequest(tester);

    await enter(tester, PausedRequestField.url, 'nonsense');
    await enter(tester, PausedRequestField.body, '{');
    await submit(tester);

    expect(find.text(l10n.pausedRequestUrlError), findsOneWidget);
    expect(find.text(l10n.composerErrorInvalidJson), findsOneWidget);
    expect(decision, isNull);
    expect(rules.paused, hasLength(1));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('submits a fake response', (tester) async {
    PausedRequestDecision? decision;
    unawaited(pauseRequest().then((value) => decision = value));
    await openPausedRequest(tester);

    await choose(tester, l10n.networkRuleRespond);
    await enter(tester, PausedRequestField.status, '503');
    await enter(tester, PausedRequestField.responseBody, '{"ok":false}');
    await submit(tester);

    final response = (decision! as RespondToPausedRequest).response;
    expect(response.statusCode, 503);
    expect(response.body, {'ok': false});
  });

  testWidgets('submits a failure', (tester) async {
    PausedRequestDecision? decision;
    unawaited(pauseRequest().then((value) => decision = value));
    await openPausedRequest(tester);

    await choose(tester, l10n.networkRuleFail);
    await choose(tester, l10n.networkRuleTimeoutSummary);
    await submit(tester);

    expect((decision! as FailPausedRequest).kind, NetworkFailureKind.timeout);
  });

  test('dispose removes every rule', () async {
    rules.put(const NetworkRule.offline());

    await ISpect.dispose();

    expect(rules.rules, isEmpty);
  });
}
