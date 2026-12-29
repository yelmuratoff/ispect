import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/links/link_masking.dart';
import 'package:ispect/src/features/links/links_controller.dart';
import 'package:ispect/src/features/links/links_screen.dart';
import 'package:ispect/src/features/tools/controllers/app_tools.dart';
import 'package:ispect/src/features/tools/presentation/screens/tools_screen.dart';
import 'package:material_ui/material_ui.dart';

const _secret = 'hunter2-secret-value';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = ISpectGeneratedLocalizationEn();
  late ISpectLogger logger;

  setUp(() {
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    ISpect.initialize(logger);
  });

  tearDown(ISpect.dispose);

  List<String> messages() =>
      logger.history.map((log) => log.messageText).toList();

  group('maskLink', () {
    for (final link in [
      'myapp://auth/callback?code=abc&state=xyz#access_token=$_secret',
      'https://user:$_secret@host/',
      'https://host/?access%5Ftoken=$_secret',
      'https://host/?password=$_secret&password=$_secret',
      'https://host/#/reset?token=$_secret',
      'myapp:token=$_secret',
      'myapp:reset/token=$_secret',
      '/reset?token=$_secret',
      'myapp://open/user=42/token=$_secret',
      'myapp:user=42/token=$_secret',
      'https://host/#/reset/token=$_secret',
      '/reset/token%3D$_secret',
      'myapp://open/token=head/$_secret',
      'https://host/#token=head/$_secret==',
      'myapp:user=token=$_secret',
      'https://host/?next=%2Freset%2Ftoken%3D$_secret',
      'https://host/#access_token=head%2F$_secret%3D&state=xyz',
      'https://host/#access_token=head/$_secret=&state=xyz',
      'https://host/#token=head%26$_secret%3Dx',
      'https://host/#token=head;$_secret',
      'myapp:token=head/$_secret=&state=xyz',
    ]) {
      test('hides the secret of $link', () {
        final masked = maskLink(Uri.parse(link));

        expect(masked.text, isNot(contains(_secret)));
        expect(masked.parameters.toString(), isNot(contains(_secret)));
      });
    }

    test('keeps what is not sensitive', () {
      final masked = maskLink(Uri.parse('myapp://shop/item?id=42#reviews'));

      expect(masked.text, 'myapp://shop/item?id=42#reviews');
      expect(masked.parameters, [(name: 'id', value: '42')]);
    });

    test('keeps the assignments of a path that are not sensitive', () {
      final masked = maskLink(Uri.parse('myapp://open/user=42/tab=2'));

      expect(masked.text, 'myapp://open/user=42/tab=2');
      expect(masked.parameters, [
        (name: 'user', value: '42'),
        (name: 'tab', value: '2'),
      ]);
    });

    test('keeps every value of a repeated name', () {
      final masked = maskLink(Uri.parse('/search?tag=a&tag=b'));

      expect(masked.parameters, [
        (name: 'tag', value: 'a'),
        (name: 'tag', value: 'b'),
      ]);
    });
  });

  group('LinksController', () {
    test('accepts a full link or a path that starts with /', () {
      expect(LinksController.parse(' myapp://home '), isNotNull);
      expect(LinksController.parse('/settings'), isNotNull);
      expect(LinksController.parse('settings'), isNull);
      expect(LinksController.parse(''), isNull);
    });

    test('keeps the last 20 links, newest first, each once', () async {
      final links = LinksController()..onOpenLink = (_) {};
      addTearDown(links.dispose);

      for (var i = 0; i < 25; i++) {
        await links.open(Uri.parse('/page/$i'));
      }
      await links.open(Uri.parse('/page/10'));

      expect(links.recent, hasLength(20));
      expect(links.recent.first.link.path, '/page/10');
      expect(
        links.recent.where((entry) => entry.link.path == '/page/10'),
        hasLength(1),
      );
      links.clear();
      expect(links.recent, isEmpty);
    });

    test('logs the masked link as a step', () async {
      final links = LinksController()..onOpenLink = (_) {};
      addTearDown(links.dispose);

      await links.open(Uri.parse('myapp://home?token=$_secret'));

      final change = logger.history
          .singleWhere((log) => log.key == ISpectLogType.appChange.key)
          .messageText;
      expect(change, startsWith('ISpect opened link myapp://home'));
      expect(messages().join(), isNot(contains(_secret)));
      final steps = SessionSteps.of(logger.history);
      expect(steps.single.text, isNot(contains(_secret)));
    });

    test('masks a secret behind other assignments of the path', () async {
      final links = LinksController()..onOpenLink = (_) {};
      addTearDown(links.dispose);

      await links.open(Uri.parse('myapp://open/user=42/token=$_secret'));

      expect(links.recent.single.masked.text, isNot(contains(_secret)));
      expect(messages().join(), isNot(contains(_secret)));
      final steps = SessionSteps.of(logger.history);
      expect(steps.single.text, isNot(contains(_secret)));
    });

    test('masks a token followed by another parameter', () async {
      final links = LinksController()..onOpenLink = (_) {};
      addTearDown(links.dispose);

      await links.open(Uri.parse('myapp:token=head/$_secret=&state=xyz'));

      expect(links.recent.single.masked.text, isNot(contains(_secret)));
      expect(links.recent.single.masked.text, endsWith('&state=xyz'));
      expect(messages().join(), isNot(contains(_secret)));
      final steps = SessionSteps.of(logger.history);
      expect(steps.single.text, isNot(contains(_secret)));
    });

    test('reports a failing app without the link', () async {
      final links = LinksController()
        ..onOpenLink = (link) => throw StateError('$link');
      addTearDown(links.dispose);

      final opened = await links.open(Uri.parse('/reset?token=$_secret'));

      expect(opened, isFalse);
      expect(messages().join(), isNot(contains(_secret)));
      expect(
        logger.history.map((log) => '${log.exception}').join(),
        isNot(contains(_secret)),
      );
    });
  });

  group('screen', () {
    Future<List<Uri>> pumpTools(
      WidgetTester tester, {
      bool fails = false,
      void Function(NavigatorState navigator)? onOpen,
    }) async {
      final opened = <Uri>[];
      final navigator = GlobalKey<NavigatorState>();
      final tools = AppTools(
        options: ISpectOptions(
          onOpenLink: (link) {
            opened.add(link);
            onOpen?.call(navigator.currentState!);
            if (fails) throw StateError('boom');
          },
        ),
      );
      addTearDown(tools.dispose);
      await tester.pumpWidget(
        ISpectScopeController(
          model: ISpectScopeModel(isISpectEnabled: true),
          child: MaterialApp(
            navigatorKey: navigator,
            localizationsDelegates: ISpectLocalization.localizationDelegates,
            supportedLocales: ISpectLocalization.supportedLocales,
            home: Scaffold(body: ToolsScreen(tools: tools)),
          ),
        ),
      );
      await tester.tap(find.text(l10n.links));
      await tester.pumpAndSettle();
      return opened;
    }

    Future<void> submit(WidgetTester tester, String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.tap(find.text(l10n.open));
      await tester.pumpAndSettle();
    }

    testWidgets('says what it accepts', (tester) async {
      final opened = await pumpTools(tester);

      await submit(tester, 'settings');

      expect(find.text(l10n.linksInvalid), findsOneWidget);
      expect(opened, isEmpty);
    });

    testWidgets('closes ISpect and then opens the link', (tester) async {
      String? routeAtOpen;
      final opened = await pumpTools(
        tester,
        onOpen: (navigator) => navigator.popUntil((route) {
          routeAtOpen = route.settings.name;
          return true;
        }),
      );

      await submit(tester, 'myapp://home');

      expect(opened, [Uri.parse('myapp://home')]);
      expect(routeAtOpen, Navigator.defaultRouteName);
      expect(find.byType(LinksScreen), findsNothing);
    });

    testWidgets('shows a toast when the app fails', (tester) async {
      await pumpTools(tester, fails: true);

      await submit(tester, 'myapp://home');

      expect(find.text(l10n.linksFailed), findsOneWidget);
    });

    testWidgets('opens a recent link again and clears the list', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final opened = await pumpTools(tester);
      await submit(tester, 'myapp://home?token=$_secret');
      await tester.tap(find.text(l10n.links));
      await tester.pumpAndSettle();

      expect(find.textContaining(_secret), findsNothing);
      expect(find.bySemanticsLabel(RegExp(_secret)), findsNothing);
      await tester.tap(find.textContaining('myapp://home'));
      await tester.pumpAndSettle();
      expect(opened, hasLength(2));
      expect(opened.last.queryParameters['token'], _secret);

      await tester.tap(find.text(l10n.links));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.linksClear));
      await tester.pumpAndSettle();

      expect(find.textContaining('myapp://home'), findsNothing);
      semantics.dispose();
    });
  });
}
