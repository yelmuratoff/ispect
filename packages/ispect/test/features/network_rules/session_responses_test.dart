import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/logs_screen.dart';
import 'package:ispect/src/features/network_rules/presentation/screens/network_rules_screen.dart';
import 'package:ispect/src/features/network_rules/presentation/screens/session_responses_screen.dart';
import 'package:ispect/src/features/network_rules/services/session_responses.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/http_logs.dart';

const _cart = 'https://api.example.com/v1/cart';
const _profile = 'https://api.example.com/v1/profile';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = ISpectGeneratedLocalizationEn();
  final start = DateTime(2026, 1, 1, 12);
  Finder addButton() =>
      find.bySemanticsIdentifier('ispect-session-responses-add');
  Finder repeatButton() =>
      find.bySemanticsIdentifier('ispect-session-repeat-responses');
  late ISpectNetworkRules rules;

  setUp(() {
    rules = ISpectNetworkRules()..attach('dio');
    ISpect.initialize(
      ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false)),
    );
    addTearDown(ISpect.dispose);
  });

  List<ISpectLogData> exchange(
    int second, {
    String url = _cart,
    int statusCode = 200,
    Object? body = const {'total': 1},
  }) => httpLogs(
    '$second',
    url: url,
    statusCode: statusCode,
    body: body,
    time: start.add(Duration(seconds: second)),
  );

  NetworkRespondAction? answer(String url) {
    final hit = rules.take(
      NetworkRuleRequest(method: 'GET', uri: Uri.parse(url)),
    );
    return hit?.rule.action as NetworkRespondAction?;
  }

  Future<void> add(List<ISpectLogData> logs) async =>
      addSessionResponses(await sessionResponsesOf(logs), rules: rules);

  group('sessionResponsesOf', () {
    test('repeats the responses of an endpoint in order', () async {
      await add([
        ...exchange(1),
        ...exchange(2, statusCode: 500, body: {'error': 'busy'}),
        ...exchange(3, body: {'total': 2}),
      ]);

      expect(answer(_cart)?.body, {'total': 1});
      expect(answer(_cart)?.statusCode, 500);
      expect(answer(_cart)?.body, {'total': 2});
      expect(answer(_cart)?.body, {'total': 2});
      expect(answer(_profile), isNull);
    });

    test('keeps a fixed path apart from one with an id', () async {
      const users = 'https://api.example.com/users';
      await add([
        ...exchange(1, url: '$users/42', body: {'name': 'Ann'}),
        ...exchange(2, url: '$users/me', body: {'name': 'Me'}),
      ]);

      expect(answer('$users/me')?.body, {'name': 'Me'});
      expect(answer('$users/42')?.body, {'name': 'Ann'});
    });

    test('gives a fixed path with hidden values no answer of '
        'another path', () async {
      const users = 'https://api.example.com/users';
      await add([
        ...exchange(1, url: '$users/42', body: {'name': 'Ann'}),
        ...exchange(2, url: '$users/me', body: {'email': '[REDACTED]'}),
        ...exchange(3),
      ]);

      expect(answer('$users/me'), isNull);
      expect(answer('$users/42'), isNull);
      expect(answer(_cart)?.body, {'total': 1});
    });

    test('orders the responses by time when the file lists them '
        'newest first', () async {
      final logs = [
        ...exchange(1),
        ...exchange(2, body: {'total': 2}),
      ];
      await add(logs.reversed.toList());

      expect(answer(_cart)?.body, {'total': 1});
      expect(answer(_cart)?.body, {'total': 2});
    });

    test('leaves out responses that would answer other requests', () async {
      await add([
        ...exchange(1, url: '/v1/cart'),
        ...exchange(2, url: 'https://api.example.com/**'),
        ...exchange(3, url: 'https://api.example.com/v1/*'),
      ]);

      expect(rules.rules, isEmpty);
    });

    test('joins equal responses in a row', () async {
      final logs = [
        ...exchange(1),
        ...exchange(2, url: _profile),
        ...exchange(3),
        ...exchange(4, body: {'total': 2}),
      ];
      final responses = await sessionResponsesOf(logs);
      await add(logs);

      expect(responses.map((response) => response.count), [2, 1, 1]);
      expect(answer(_cart)?.body, {'total': 1});
      expect(answer(_cart)?.body, {'total': 1});
      expect(answer(_cart)?.body, {'total': 2});
    });

    test('turns off a response with hidden values', () async {
      final responses = await sessionResponsesOf([
        ...exchange(1, body: {'email': '[REDACTED]'}),
        ...exchange(2, url: _profile),
      ]);

      expect(responses.map((response) => response.needsValues), [true, false]);
      expect(responses.map((response) => response.rule.enabled), [false, true]);
    });

    test('turns off a response whose body was not captured', () async {
      final responses = await sessionResponsesOf([
        ...exchange(1, body: null),
        ...exchange(2, url: _profile, statusCode: 204, body: null),
      ]);

      expect(responses.map((response) => response.rule.enabled), [false, true]);
    });

    test('keeps the newest responses of a long session', () async {
      final responses = await sessionResponsesOf([
        for (var i = 0; i < 250; i++)
          ...exchange(i, url: 'https://api.example.com/v1/items/a$i/name'),
      ]);

      expect(responses, hasLength(200));
      expect(responses.last.rule.name, 'GET /v1/items/a249/name');
    });
  });

  test('replaces the responses of another session only', () async {
    rules.put(const NetworkRule.offline());
    await add([...exchange(1), ...exchange(2, url: _profile)]);
    await add(exchange(3, body: {'total': 3}));

    expect(rules.rules.map((rule) => rule.id), ['offline', 'session-0']);
  });

  group('canRepeatResponses', () {
    test('needs a client and a response', () {
      final noClient = ISpectNetworkRules();

      expect(canRepeatResponses(exchange(1), rules: rules), isTrue);
      expect(canRepeatResponses(exchange(1), rules: noClient), isFalse);
      expect(canRepeatResponses([exchange(1).first], rules: rules), isFalse);
      expect(canRepeatResponses(const [], rules: rules), isFalse);
    });
  });

  group('screens', () {
    Future<void> pump(
      WidgetTester tester,
      Widget home, {
      Size size = const Size(390, 844),
      double textScale = 1,
    }) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ISpectScopeController(
          model: ISpectScopeModel(isISpectEnabled: true),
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

    for (final (size, scale) in [
      (const Size(390, 844), 1.0),
      (const Size(320, 640), 2.0),
    ]) {
      testWidgets('adds the responses at ${size.width.toInt()} px and '
          '$scale text scale', (tester) async {
        await pump(
          tester,
          SessionResponsesScreen(
            logs: [
              ...exchange(1),
              ...exchange(2, url: _profile, body: {'email': '[REDACTED]'}),
            ],
            rules: rules,
          ),
          size: size,
          textScale: scale,
        );

        expect(find.text(l10n.sessionResponsesMaskedHint), findsOneWidget);
        expect(find.text(l10n.sessionResponsesAdd(2)), findsOneWidget);
        expect(rules.rules, isEmpty);

        await tester.tap(addButton());
        await tester.pumpAndSettle();

        expect(rules.rules.map((rule) => rule.enabled), [true, false]);
        expect(find.byType(NetworkRulesScreen), findsOneWidget);
        expect(find.byType(SessionResponsesScreen), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('undoes the replacement of earlier ones', (tester) async {
      await add(exchange(1));
      final edited = rules.rules.single.copyWith(name: 'Edited');
      rules.put(edited);
      await pump(
        tester,
        SessionResponsesScreen(
          logs: [
            ...exchange(1, url: _profile),
            ...exchange(2),
          ],
          rules: rules,
        ),
      );
      await tester.tap(addButton());
      await tester.pumpAndSettle();
      expect(rules.rules, hasLength(2));
      expect(find.text(l10n.sessionResponsesReplaced), findsOneWidget);

      await tester.tap(find.text(l10n.screenshotEditorUndo));
      await tester.pumpAndSettle();

      expect(rules.rules, [edited]);
    });

    testWidgets('a report offers them', (tester) async {
      final report = ISpectBugReport(
        whatHappened: 'Wrong total',
        expected: '',
        createdAt: start,
      );
      final content = await tester.runAsync(
        () => const LogsJsonService().exportToJson(exchange(1), report: report),
      );
      ISpectNetworkRules.shared.attach('dio');
      await pump(tester, ISpectSessionScreen(content: content!));
      await tester.tap(repeatButton());
      await tester.pumpAndSettle();

      expect(find.byType(SessionResponsesScreen), findsOneWidget);
      expect(find.text('GET /v1/cart'), findsOneWidget);
    });

    testWidgets('the menu of a saved session offers them', (tester) async {
      ISpectNetworkRules.shared.attach('dio');
      await pump(
        tester,
        LogsScreen(options: const ISpectOptions(), logs: exchange(1)),
      );

      await tester.tap(find.byTooltip(l10n.moreOptions).first);
      await tester.pumpAndSettle();
      final item = find.text(l10n.sessionResponses);
      await tester.scrollUntilVisible(
        item,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(item);
      await tester.pumpAndSettle();

      expect(find.byType(SessionResponsesScreen), findsOneWidget);
    });
  });
}
