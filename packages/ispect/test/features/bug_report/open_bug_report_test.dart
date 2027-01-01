import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/bug_report/controllers/bug_report_controller.dart';
import 'package:ispect/src/features/bug_report/presentation/screens/bug_report_screen.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_about.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/log_context_menu.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_detail_view.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_ispect.dart';

void main() {
  final l10n = ISpectGeneratedLocalizationEn();
  final now = DateTime(2026, 3, 4, 12);
  late ISpectLogger logger;

  setUp(() {
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    ISpect.initialize(logger, force: true);
    logger.clearHistory();
    addTearDown(ISpect.dispose);
  });

  ISpectLogData entry(String text, {DateTime? time, bool failed = true}) =>
      ISpectLogData(
        text,
        time: time ?? DateTime.now(),
        key: failed ? ISpectLogType.error.key : ISpectLogType.info.key,
        logLevel: failed ? LogLevel.error : LogLevel.info,
      );

  ISpectLogData log(String text, {bool failed = true, DateTime? time}) {
    final data = entry(text, failed: failed, time: time);
    logger.logData(data);
    return logger.history.last;
  }

  Widget host(
    Widget child, {
    bool isEnabled = true,
    Key? key,
    ISpectOptions? options,
  }) => MaterialApp(
    key: key,
    localizationsDelegates: ISpectLocalization.localizationDelegates,
    supportedLocales: ISpectLocalization.supportedLocales,
    builder: (context, app) => ISpectBuilder.wrap(
      isISpectEnabled: isEnabled,
      options: options,
      child: app!,
    ),
    home: Scaffold(body: child),
  );

  group('ISpect.openBugReport', skip: !kISpectEnabled, () {
    testWidgets('does nothing without a host', (tester) async {
      expect(ISpect.openBugReport(), isFalse);
    });

    testWidgets('does nothing while ISpect is turned off', (tester) async {
      await tester.pumpWidget(host(const SizedBox(), isEnabled: false));
      await tester.pumpAndSettle();

      expect(ISpect.openBugReport(), isFalse);
      await tester.pumpAndSettle();

      expect(find.byType(BugReportScreen), findsNothing);
    });

    testWidgets('opens one form however often it is called', (tester) async {
      await tester.pumpWidget(host(const SizedBox()));
      await tester.pumpAndSettle();
      final failure = log('payment failed');

      expect(ISpect.openBugReport(), isTrue);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Typed before');
      expect(ISpect.openBugReport(about: failure), isTrue);
      await tester.pumpAndSettle();

      expect(find.byType(BugReportScreen), findsOneWidget);
      expect(find.byType(BugReportAbout), findsOneWidget);
      expect(find.text('Typed before'), findsOneWidget);

      await tester.tap(find.byTooltip(l10n.bugReportRemoveError));
      await tester.pumpAndSettle();

      expect(find.byType(BugReportAbout), findsNothing);
    });

    testWidgets('does nothing while a report is being sent', (tester) async {
      final answer = Completer<String?>();
      await tester.pumpWidget(
        host(
          const SizedBox(),
          options: ISpectOptions(onSendReport: (_) => answer.future),
        ),
      );
      await tester.pumpAndSettle();
      ISpect.openBugReport();
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Broken');
      await tester.tap(find.bySubtype<FilledButton>());
      await tester.pump();

      expect(ISpect.openBugReport(about: log('payment failed')), isFalse);

      answer.complete(null);
      await tester.pumpAndSettle();
      expect(ISpect.openBugReport(), isTrue);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('uses the host that was mounted last', (tester) async {
      final outer = GlobalKey();
      final inner = GlobalKey();
      Widget apps({required bool withInner}) => Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            Positioned.fill(child: host(const SizedBox(), key: outer)),
            if (withInner)
              Positioned.fill(child: host(const SizedBox(), key: inner)),
          ],
        ),
      );
      Finder formIn(Key key) => find.descendant(
        of: find.byKey(key, skipOffstage: false),
        matching: find.byType(BugReportScreen),
        skipOffstage: false,
      );
      await tester.pumpWidget(apps(withInner: false));
      await tester.pumpWidget(apps(withInner: true));
      await tester.pumpAndSettle();

      expect(ISpect.openBugReport(), isTrue);
      await tester.pumpAndSettle();

      expect(formIn(inner), findsOneWidget);
      expect(formIn(outer), findsNothing);

      await tester.pumpWidget(apps(withInner: false));
      expect(ISpect.openBugReport(), isTrue);
      await tester.pumpAndSettle();

      expect(formIn(outer), findsOneWidget);
    });

    testWidgets('does nothing after the host is disposed', (tester) async {
      await tester.pumpWidget(host(const SizedBox()));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());

      expect(ISpect.openBugReport(), isFalse);
    });
  });

  group('the report of a failed log', skip: !kISpectEnabled, () {
    late BugReportController controller;

    setUp(() {
      controller = BugReportController(
        clock: () => now,
        save: (content, {required fileName}) async => fileName,
      );
      addTearDown(controller.dispose);
    });

    for (final (ago, expected) in [
      (const Duration(seconds: 30), BugReportWindow.fiveMinutes),
      (const Duration(minutes: 10), BugReportWindow.fifteenMinutes),
      (const Duration(hours: 1), BugReportWindow.session),
    ]) {
      test('has the window ${expected.name} for a log $ago old', () {
        final failure = log('failed', time: now.subtract(ago));

        controller.open(about: failure);

        expect(controller.window, expected);
        expect(controller.contents.logs, [failure]);
        expect(controller.about!.logId, failure.id);
      });
    }

    test('keeps a longer window the tester chose', () {
      controller
        ..open()
        ..selectWindow(BugReportWindow.session)
        ..attachAbout(log('failed', time: now));

      expect(controller.window, BugReportWindow.session);
    });

    test('adds a log that the history does not have, in order', () {
      final earlier = log(
        'before',
        time: now.subtract(const Duration(minutes: 3)),
      );
      final later = log(
        'after',
        time: now.subtract(const Duration(minutes: 1)),
      );
      final missing = entry(
        'failed',
        time: now.subtract(const Duration(minutes: 2)),
      );

      controller.open(about: missing);

      expect(controller.contents.logs, [earlier, missing, later]);
    });

    test('still reaches the error when the form is opened again later', () {
      var time = now;
      final reopened = BugReportController(clock: () => time);
      addTearDown(reopened.dispose);
      final failure = log('failed', time: now);
      reopened.open(about: failure);

      time = now.add(const Duration(minutes: 10));
      logger.clearHistory();
      reopened.open();

      expect(reopened.about!.logId, failure.id);
      expect(reopened.window, BugReportWindow.fifteenMinutes);
      expect(reopened.contents.logs, contains(failure));
    });

    testWidgets('is a button only when it can be opened', (tester) async {
      final semantics = tester.ensureSemantics();
      final step = SessionStep(
        logId: '1',
        time: now,
        kind: SessionStepKind.error,
        text: 'payment failed',
        isFailure: true,
      );
      final button = find.bySemanticsIdentifier('ispect-bug-report-open-about');
      await tester.pumpWidget(appShell(BugReportAbout(step: step)));
      expect(button, findsNothing);

      await tester.pumpWidget(
        appShell(BugReportAbout(step: step, onTap: () {})),
      );

      expect(
        tester.getSemantics(button),
        isSemantics(isButton: true, hasTapAction: true),
      );
      semantics.dispose();
    });

    test('takes no log that is not a failure', () {
      controller.open(about: log('fine', failed: false, time: now));

      expect(controller.about, isNull);
    });

    test('names the error first and forgets it after sending', () async {
      const secret = 'hunter2secret';
      late ISpectReportRequest sent;
      controller
        ..open(about: log('password=$secret', time: now))
        ..whatHappened = 'Broken';

      await controller.send(
        onSendReport: (request) async {
          sent = request;
          return null;
        },
      );

      expect(sent.markdown, startsWith('### Error\n\n2026-03-04 12:00:00 '));
      expect(sent.report.about, isNotNull);
      expect(sent.markdown, isNot(contains(secret)));
      expect(sent.sessionJson, isNot(contains(secret)));
      expect(sent.report.about!.text, isNot(contains(secret)));
      expect(controller.about, isNull);
    });
  });

  group('the report block', skip: !kISpectEnabled, () {
    const service = LogsJsonService();

    Future<Map<String, Object?>> block({SessionStep? about}) async {
      final json = await service.exportToJson(
        const [],
        report: ISpectBugReport(
          whatHappened: 'Broken',
          expected: '',
          createdAt: now,
          about: about,
        ),
      );
      return jsonDecode(json) as Map<String, Object?>;
    }

    final step = SessionStep(
      logId: '1',
      time: now,
      kind: SessionStepKind.error,
      text: 'password=hunter2secret',
      isFailure: true,
    );

    test('keeps the error redacted', () async {
      final json = jsonEncode(await block(about: step));

      final about = service.getReportFromJson(json)!.about!;

      expect(about.logId, '1');
      expect(json, isNot(contains('hunter2secret')));
    });

    test('opens without an error', () async {
      final document = await block();

      expect(document['report'], isNot(contains('about')));
      expect(service.getReportFromJson(jsonEncode(document))!.about, isNull);
    });

    test('ignores an error that cannot be read', () async {
      final document = await block(about: step);
      (document['report']! as Map<String, Object?>)['about'] = {'logId': 5};

      final report = service.getReportFromJson(jsonEncode(document))!;

      expect(report.about, isNull);
      expect(report.whatHappened, 'Broken');
    });
  });

  group('the report action of a log', skip: !kISpectEnabled, () {
    final menuAction = find.widgetWithText(
      ISpectBorderedSurface,
      l10n.bugReport,
    );
    Future<void> openMenu(WidgetTester tester, ISpectLogData data) async {
      await tester.pumpWidget(
        appShell(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showLogContextMenu(
                context: context,
                position: Offset.zero,
                data: data,
              ),
              child: const Text('menu'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('menu'));
      await tester.pumpAndSettle();
    }

    Future<void> mountHost(WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(400, 1600)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    Widget hostedMenu(ISpectLogData data) => host(
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showLogContextMenu(
            context: context,
            position: Offset.zero,
            data: data,
          ),
          child: const Text('menu'),
        ),
      ),
    );

    testWidgets('opens the form from a failed log of this session', (
      tester,
    ) async {
      await mountHost(tester);
      final failure = log('payment failed');
      await tester.pumpWidget(hostedMenu(failure));
      await tester.pumpAndSettle();
      await tester.tap(find.text('menu'));
      await tester.pumpAndSettle();

      await tester.tap(menuAction);
      await tester.pumpAndSettle();

      expect(find.byType(BugReportAbout), findsOneWidget);
    });

    testWidgets('is not offered for a log that did not fail', (tester) async {
      await mountHost(tester);
      await tester.pumpWidget(hostedMenu(log('all fine', failed: false)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('menu'));
      await tester.pumpAndSettle();

      expect(find.text(l10n.open), findsOneWidget);
      expect(menuAction, findsNothing);
    });

    testWidgets('is not offered for a log of a file', (tester) async {
      await mountHost(tester);
      await tester.pumpWidget(hostedMenu(entry('imported failure')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('menu'));
      await tester.pumpAndSettle();

      expect(find.text(l10n.open), findsOneWidget);
      expect(menuAction, findsNothing);
    });

    testWidgets('is not offered without a host', (tester) async {
      await openMenu(tester, log('payment failed'));

      expect(find.text(l10n.open), findsOneWidget);
      expect(menuAction, findsNothing);
    });

    testWidgets('is in the app bar of the details of a failed log', (
      tester,
    ) async {
      await mountHost(tester);
      final failure = log('payment failed');
      final fine = log('all fine', failed: false);
      Widget details(ISpectLogData data) => host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => LogDetailView(activeData: data).push(context),
            child: const Text('details'),
          ),
        ),
        key: ValueKey(data.id),
      );

      for (final (data, matcher) in [
        (failure, findsOneWidget),
        (fine, findsNothing),
      ]) {
        await tester.pumpWidget(
          ISpectScopeController(
            model: ISpectScopeModel(isISpectEnabled: true),
            child: details(data),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('details'));
        await tester.pumpAndSettle();

        expect(
          find.widgetWithIcon(
            ISpectAppBarIconButton,
            Icons.bug_report_outlined,
          ),
          matcher,
        );
      }
    });
  });
}
