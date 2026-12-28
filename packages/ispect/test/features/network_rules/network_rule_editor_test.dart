import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/logs_screen.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_card.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_detail_view.dart';
import 'package:ispect/src/features/network_rules/controllers/network_rule_editor_controller.dart';
import 'package:ispect/src/features/network_rules/presentation/screens/network_rule_editor_screen.dart';
import 'package:ispect/src/features/network_rules/presentation/screens/network_rules_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/http_logs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = ISpectGeneratedLocalizationEn();
  final rules = ISpectNetworkRules.shared;

  setUp(() {
    ISpect.initialize(
      ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false)),
    );
  });

  tearDown(() async {
    rules.reset();
    await ISpect.dispose();
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    required Widget home,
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
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder field(NetworkRuleField value) => find.byKey(ValueKey(value));

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(FilledButton, l10n.networkRuleSave));
    await tester.pumpAndSettle();
  }

  NetworkRuleHit? take() => rules.take(
    NetworkRuleRequest(
      method: 'GET',
      uri: Uri.parse('https://api.example.com/v1/orders/status'),
    ),
  );

  testWidgets('mocks a captured request from its menu', (tester) async {
    await pumpApp(
      tester,
      home: LogsScreen(
        options: const ISpectOptions(),
        logs: httpLogs('real', body: {'state': 'sent'}),
      ),
    );

    await tester.longPress(find.byType(NetworkTransactionCard));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.networkRuleMock));
    await tester.pumpAndSettle();
    await save(tester);

    final action = take()!.rule.action as NetworkRespondAction;
    expect(action.body, {'state': 'sent'});
    expect(find.byType(NetworkRuleEditorScreen), findsNothing);
  });

  testWidgets('shows invalid JSON at the body and saves nothing', (
    tester,
  ) async {
    await pumpApp(tester, home: const NetworkRuleEditorScreen());

    await tester.ensureVisible(field(NetworkRuleField.body));
    await tester.enterText(field(NetworkRuleField.body), '{"a":');
    await save(tester);

    expect(
      find.descendant(
        of: field(NetworkRuleField.body),
        matching: find.text(l10n.composerErrorInvalidJson),
      ),
      findsOneWidget,
    );
    expect(rules.rules, isEmpty);
  });

  testWidgets('asks before leaving with unsaved input', (tester) async {
    await pumpApp(tester, home: const NetworkRulesScreen());
    await tester.tap(find.byTooltip(l10n.networkRuleNew));
    await tester.pumpAndSettle();
    await tester.enterText(field(NetworkRuleField.name), 'Draft');
    await tester.pump();

    await tester.tap(find.byTooltip(l10n.back));
    await tester.pumpAndSettle();
    expect(find.text(l10n.networkRuleDiscardTitle), findsOneWidget);
    await tester.tap(find.text(l10n.networkRuleDiscard));
    await tester.pumpAndSettle();

    expect(find.byType(NetworkRuleEditorScreen), findsNothing);
    expect(rules.rules, isEmpty);
  });

  for (final size in const [Size(360, 800), Size(1200, 800)]) {
    testWidgets('fits ${size.width.toInt()} px at 200% text', (tester) async {
      await pumpApp(
        tester,
        home: const NetworkRuleEditorScreen(
          rule: NetworkRule(
            id: 'mock',
            name: 'Mock',
            match: NetworkRuleMatch(),
            action: NetworkRespondAction(body: {'token': '[REDACTED]'}),
          ),
        ),
        size: size,
        textScale: 2,
      );

      expect(find.text(l10n.networkRuleKeepMasked), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  group('detail view', () {
    final mockAction = find.byKey(const ValueKey('log-detail-mock-request'));
    final logs = httpLogs('real', body: {'state': 'sent'});

    for (final (name, active, correlated) in [
      ('a response', logs.last, null),
      ('a request with its response', logs.first, logs.last),
    ]) {
      testWidgets('opens the editor from $name', (tester) async {
        await pumpApp(
          tester,
          home: Scaffold(
            body: LogDetailView(activeData: active, correlatedLog: correlated),
          ),
        );

        await tester.tap(mockAction);
        await tester.pumpAndSettle();
        await save(tester);

        final action = take()!.rule.action as NetworkRespondAction;
        expect(action.body, {'state': 'sent'});
      });
    }

    testWidgets('offers no mock without a response', (tester) async {
      await pumpApp(
        tester,
        home: Scaffold(body: LogDetailView(activeData: logs.first)),
      );

      expect(mockAction, findsNothing);
    });
  });

  testWidgets('edits a rule of the given rule set in place', (tester) async {
    const rule = NetworkRule(
      id: 'mock',
      name: 'Mock',
      match: NetworkRuleMatch(),
      action: NetworkRespondAction(body: 'ok'),
    );
    final own = ISpectNetworkRules()..put(rule);
    await pumpApp(tester, home: NetworkRulesScreen(rules: own));

    await tester.ensureVisible(find.byTooltip(l10n.networkRuleEdit));
    await tester.tap(find.byTooltip(l10n.networkRuleEdit));
    await tester.pumpAndSettle();
    await tester.ensureVisible(field(NetworkRuleField.status));
    await tester.enterText(field(NetworkRuleField.status), '503');
    await save(tester);

    expect(own.rules, [
      rule.copyWith(
        action: const NetworkRespondAction(statusCode: 503, body: 'ok'),
      ),
    ]);
    expect(rules.rules, isEmpty);
  });

  group('controller', () {
    NetworkRuleEditorController controller([NetworkRule? rule]) {
      final value = NetworkRuleEditorController(rule: rule);
      addTearDown(value.dispose);
      return value;
    }

    test('keeps masked values only when asked to', () {
      final editor = controller()
        ..setText(NetworkRuleField.body, '{"token":"[REDACTED]"}');

      expect(editor.maskedPaths, ['data.token']);
      expect(editor.save(), isFalse);
      expect(editor.errors, [NetworkRuleError.masked]);

      editor.setKeepMasked(value: true);

      expect(editor.save(), isTrue);
    });

    for (final (body, headers) in const [
      ('[REDACTED]', ''),
      ('[binary 12 bytes]', ''),
      ('<export-output-truncated>', 'content-type: application/json'),
    ]) {
      test('keeps a whole body of $body as text when asked to', () {
        final editor = controller()
          ..setText(NetworkRuleField.headers, headers)
          ..setText(NetworkRuleField.body, body);

        expect(editor.save(), isFalse);
        expect(editor.errors, [NetworkRuleError.masked]);

        editor.setKeepMasked(value: true);

        expect(editor.save(), isTrue);
        expect((take()!.rule.action as NetworkRespondAction).body, body);
      });
    }

    test('saves an untouched JSON string response', () {
      const rule = NetworkRule(
        id: 'mock',
        name: 'Mock',
        match: NetworkRuleMatch(),
        action: NetworkRespondAction(
          headers: {'content-type': 'application/json'},
          body: 'ok',
        ),
      );
      final editor = controller(rule);

      expect(editor.save(), isTrue);
      expect(rules.rules, [rule]);
    });

    test('checks status, delay and call limit', () {
      final editor = controller()
        ..setText(NetworkRuleField.status, '600')
        ..setText(NetworkRuleField.delay, '60001')
        ..setText(NetworkRuleField.callLimit, '0');

      expect(editor.save(), isFalse);
      expect(editor.errors, [
        NetworkRuleError.callLimit,
        NetworkRuleError.status,
        NetworkRuleError.delay,
      ]);
      expect(rules.rules, isEmpty);
    });

    test('keeps the id and the disabled state of an edited rule', () {
      const rule = NetworkRule(
        id: 'mock',
        name: 'Mock',
        match: NetworkRuleMatch(),
        action: NetworkRespondAction(body: 'ok'),
        enabled: false,
      );
      rules.put(rule);
      final editor = controller(rule);

      expect(editor.isDirty, isFalse);
      editor.setText(NetworkRuleField.status, '503');

      expect(editor.isDirty, isTrue);
      expect(editor.save(), isTrue);
      expect(rules.rules, [
        rule.copyWith(
          action: const NetworkRespondAction(statusCode: 503, body: 'ok'),
        ),
      ]);
    });

    for (final (method, host, path, operation, name) in const [
      ('', 'example.com', '', '', 'example.com'),
      ('get', 'example.com', '', '', 'GET example.com'),
      ('', 'example.com', '/users', '', 'example.com/users'),
      ('', 'example.com', 'users', '', 'example.com/users'),
      ('GET', '', '/users', '', 'GET /users'),
      ('', '', '', 'GetCart', 'GetCart'),
      (
        'POST',
        'example.com',
        '/graphql',
        'GetCart',
        'POST example.com/graphql GetCart',
      ),
      ('', '', '', '', 'Any request'),
    ]) {
      test('names an unnamed rule $name from "$method|$host|$path"', () {
        final editor = controller()
          ..setText(NetworkRuleField.method, method)
          ..setText(NetworkRuleField.host, host)
          ..setText(NetworkRuleField.path, path)
          ..setText(NetworkRuleField.operation, operation);

        expect(editor.save(), isTrue);
        expect(rules.rules.single.name, name);
      });
    }
  });

  testWidgets('names a rule for any request from the localized text', (
    tester,
  ) async {
    await pumpApp(tester, home: const NetworkRulesScreen());
    await tester.tap(find.byTooltip(l10n.networkRuleNew));
    await tester.pumpAndSettle();

    await save(tester);

    expect(rules.rules.single.name, l10n.networkRuleAnyRequest);
  });
}
