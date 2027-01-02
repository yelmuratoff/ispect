import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/bug_report/controllers/bug_report_controller.dart';
import 'package:ispect/src/features/bug_report/controllers/unsent_reports.dart';
import 'package:ispect/src/features/bug_report/presentation/screens/bug_report_screen.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_submit_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/ispect_texts_in.dart';
import '../../helpers/memory_report_store.dart';

void main() {
  const secret =
      'sk_live_'
      '51H8xQ2eZvKYlo2C9aBcDeFgH';
  const ticket = ISpectReportText(id: 'ticket', label: 'Ticket');
  final l10n = ISpectGeneratedLocalizationEn();
  final start = DateTime(2026, 3, 4, 12);

  late ISpectLogger logger;
  late MemoryReportStore store;
  late DateTime now;
  late List<BugReportController> controllers;

  Future<String?> offline(ISpectReportRequest _) async =>
      throw StateError('offline');

  BugReportController newController({bool isWeb = false}) {
    final controller = BugReportController(
      clock: () => now,
      isWeb: isWeb,
      sendTimeout: const Duration(seconds: 5),
    );
    controllers.add(controller);
    return controller;
  }

  Future<BugReportController> launch() async {
    final controller = newController();
    await controller.useStore(store);
    return controller;
  }

  Future<BugReportOutcome> keep(
    BugReportController controller,
    String text,
  ) async {
    controller
      ..open()
      ..whatHappened = text;
    await controller.send(onSendReport: offline);
    return controller.keepForLater();
  }

  setUp(() {
    logger = ISpectFlutter.init(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
    ISpect.initialize(logger, force: true);
    logger.clearHistory();
    store = MemoryReportStore();
    now = start;
    controllers = [];
  });

  tearDown(() async {
    for (final controller in controllers) {
      controller.dispose();
    }
    await ISpect.dispose();
  });

  group('unsent reports', skip: !kISpectEnabled, () {
    test('are not offered without a store', () async {
      final controller = newController()
        ..open()
        ..whatHappened = 'Broken';
      await controller.send(onSendReport: offline);

      expect(controller.isNotSent, isTrue);
      expect(controller.canKeep, isFalse);
      expect(await controller.keepForLater(), BugReportOutcome.busy);
      expect(controller.whatHappened, 'Broken');
    });

    test('are not kept in files on web', () async {
      final controller = newController(isWeb: true);
      await controller.useStore(ISpectFileReportStore());

      expect(controller.unsent.isAvailable, isFalse);
    });

    test('are kept only after sending failed', () async {
      final controller = await launch();
      controller
        ..open()
        ..whatHappened = 'Broken';

      expect(controller.canKeep, isFalse);
      expect(await controller.keepForLater(), BugReportOutcome.busy);
      expect(store.reportKeys, isEmpty);
    });

    test('clear the draft and survive a restart', () async {
      final controller = await launch();
      logger.error('payment failed');

      expect(await keep(controller, 'Broken'), BugReportOutcome.kept);
      expect(controller.whatHappened, isEmpty);
      expect(controller.hasFailed, isFalse);
      expect(controller.isSending, isFalse);

      final restarted = await launch();
      late ISpectReportRequest sent;
      final link = await restarted.unsent.sendAgain(
        restarted.unsent.reports.single,
        (request) async {
          sent = request;
          return ' SHOP-1 ';
        },
      );

      expect(link, 'SHOP-1');
      expect(sent.title, 'Broken');
      expect(sent.markdown, startsWith('### What went wrong?'));
      expect(sent.fileName, 'ispect-report-2026-03-04.json');
      expect(sent.report.whatHappened, 'Broken');
      expect(sent.sessionJson, contains('payment failed'));
      expect(restarted.unsent.reports, isEmpty);
      expect(store.values, isEmpty);
    });

    test('keep the id they were first sent with', () async {
      final ids = <String>[];
      Future<String?> send(ISpectReportRequest request) async {
        ids.add(request.id);
        if (ids.length < 3) throw StateError('offline');
        return null;
      }

      final controller = await launch();
      controller
        ..open()
        ..whatHappened = 'Broken';
      await controller.send(onSendReport: send);
      await controller.keepForLater();
      for (var i = 0; i < 2; i++) {
        final unsent = (await launch()).unsent;
        await unsent.sendAgain(unsent.reports.single, send);
      }

      expect(ids, hasLength(3));
      expect(ids.toSet(), hasLength(1));
    });

    test('carry the text as it is when they are kept', () async {
      final controller = await launch();
      controller
        ..open()
        ..whatHappened = 'Before';
      await controller.send(onSendReport: offline);
      controller.whatHappened = 'After';
      await controller.keepForLater();

      expect(controller.unsent.reports.single.title, 'After');
    });

    test('reach the store redacted', () async {
      final controller = await launch();
      controller
        ..open(customFields: const [ticket])
        ..setFieldValue(ticket, 'token=$secret');
      logger.error('Authorization: Bearer $secret');
      await keep(controller, 'Broken, api_key=$secret');
      controller.whatHappened = 'Again, api_key=$secret';
      await controller.unsent.flushDraft();

      expect(store.values, hasLength(3));
      for (final value in store.values.values) {
        expect(value, isNot(contains(secret)));
      }
    });

    test('stay when sending again fails', () async {
      final controller = await launch();
      await keep(controller, 'Broken');
      final report = controller.unsent.reports.single;

      expect(await controller.unsent.sendAgain(report, offline), isNull);
      expect(controller.unsent.hasFailed(report), isTrue);
      expect(controller.unsent.isSending, isFalse);
      expect(controller.unsent.reports, [report]);
      expect(
        logger.history.last.message,
        'Bug report not sent again: StateError',
      );
    });

    test('are sent once however often they are asked to', () async {
      final controller = await launch();
      await keep(controller, 'Broken');
      final report = controller.unsent.reports.single;
      final answer = Completer<String?>();
      var calls = 0;
      Future<String?> onSendReport(ISpectReportRequest _) {
        calls++;
        return answer.future;
      }

      final first = controller.unsent.sendAgain(report, onSendReport);
      await pumpEventQueue();
      expect(await controller.unsent.sendAgain(report, onSendReport), isNull);
      expect((await controller.unsent.delete(report)).isDone, isFalse);
      answer.complete(null);

      expect(await first, '');
      expect(calls, 1);
    });

    test('leave the list once sent even if the file stays', () async {
      final controller = await launch();
      await keep(controller, 'Broken');
      store
        ..failsToDelete = true
        ..failsToWrite = true;

      final link = await controller.unsent.sendAgain(
        controller.unsent.reports.single,
        (_) async => null,
      );

      expect(link, '');
      expect(controller.unsent.reports, isEmpty);
    });

    test('keep the draft when the store does not take them', () async {
      final controller = await launch();
      store.failsToWrite = true;

      expect(await keep(controller, 'Broken'), BugReportOutcome.notKept);
      expect(controller.whatHappened, 'Broken');
      expect(controller.canKeep, isTrue);
      expect(controller.isSending, isFalse);
      expect(controller.unsent.reports, isEmpty);
      expect(logger.history.last.message, 'Bug report not kept: StateError');
    });

    test('hold the newest five', () async {
      final controller = await launch();
      for (var i = 0; i < 7; i++) {
        now = now.add(const Duration(minutes: 1));
        await keep(controller, 'Report $i');
      }
      await pumpEventQueue();

      expect(controller.unsent.reports.map((report) => report.title), [
        for (var i = 6; i > 1; i--) 'Report $i',
      ]);
      expect(store.reportKeys, hasLength(UnsentReports.maxReports));
    });

    test('are deleted after seven days', () async {
      await keep(await launch(), 'Old');
      now = start.add(const Duration(days: 3));
      await keep(await launch(), 'New');

      now = start.add(UnsentReports.keptFor);
      final controller = await launch();

      expect(controller.unsent.reports.single.title, 'New');
      expect(store.reportKeys, hasLength(1));
    });

    test('leave nothing behind when the list is unreadable', () async {
      await keep(await launch(), 'Broken');
      store.values['unsent-reports'] = 'not json';
      store.values['other-key'] = 'not ours';

      final controller = await launch();

      expect(controller.unsent.reports, isEmpty);
      expect(store.reportKeys, isEmpty);
      expect(store.values, contains('other-key'));
    });

    test('are not lost when the store is locked at the start', () async {
      await keep(await launch(), 'Old');
      store.failsToRead = true;
      final controller = await launch();
      now = now.add(const Duration(minutes: 1));

      expect(await keep(controller, 'New'), BugReportOutcome.notKept);
      expect(controller.whatHappened, 'New');

      store.failsToRead = false;
      expect(await controller.keepForLater(), BugReportOutcome.kept);
      for (final unsent in [controller.unsent, (await launch()).unsent]) {
        expect(unsent.reports.map((report) => report.title), ['New', 'Old']);
      }
    });

    test('are listed even if the old ones cannot be deleted', () async {
      await keep(await launch(), 'Old');
      now = start.add(const Duration(days: 3));
      await keep(await launch(), 'New');
      now = start.add(UnsentReports.keptFor);
      store.failsToDelete = true;

      expect((await launch()).unsent.reports.single.title, 'New');
    });

    test('are deleted at the next opening once they are a week old', () async {
      final controller = await launch();
      await keep(controller, 'Broken');
      now = start.add(UnsentReports.keptFor);

      controller.open();
      await pumpEventQueue();

      expect(controller.unsent.reports, isEmpty);
      expect(store.values, isEmpty);
    });

    test('can be deleted when their file is unreadable', () async {
      final controller = await launch();
      await keep(controller, 'Broken');
      store.failsToRead = true;

      final deletion = await controller.unsent.delete(
        controller.unsent.reports.single,
      );

      expect(deletion, (isDone: true, undo: null));
      expect(store.values, isEmpty);
    });

    test('are not offered again when only the list stays behind', () async {
      final controller = await launch();
      await keep(controller, 'First');
      now = now.add(const Duration(minutes: 1));
      await keep(controller, 'Second');
      store.failsToWrite = true;
      await controller.unsent.sendAgain(
        controller.unsent.reports.first,
        (_) async => null,
      );
      store.failsToWrite = false;

      expect((await launch()).unsent.reports.single.title, 'First');
    });

    test('leave the store that was replaced while they were sent', () async {
      final controller = await launch();
      await keep(controller, 'Broken');
      final answer = Completer<String?>();
      final sending = controller.unsent.sendAgain(
        controller.unsent.reports.single,
        (_) => answer.future,
      );
      await controller.useStore(MemoryReportStore(store.values));
      answer.complete(null);

      expect(await sending, '');
      expect(controller.unsent.reports, isEmpty);
      expect(store.values, isEmpty);
    });

    test('stay whole when their deletion cannot be written', () async {
      final controller = await launch();
      await keep(controller, 'First');
      now = now.add(const Duration(minutes: 1));
      await keep(controller, 'Second');
      final report = controller.unsent.reports.first;
      store.failsToWrite = true;

      final deletion = await controller.unsent.delete(report);

      expect(deletion, (isDone: false, undo: null));
      expect(store.values, contains(report.id));
      store.failsToWrite = false;
      final sent = <String>[];
      await controller.unsent.sendAgain(report, (request) async {
        sent.add(request.title);
        return null;
      });
      expect(sent, ['Second']);
    });

    test('are gone once the list is written without them', () async {
      final controller = await launch();
      await keep(controller, 'First');
      now = now.add(const Duration(minutes: 1));
      await keep(controller, 'Second');
      store.failsToDelete = true;

      final deletion = await controller.unsent.delete(
        controller.unsent.reports.first,
      );

      expect(deletion.isDone, isTrue);
      expect(controller.unsent.reports.single.title, 'First');
      store.failsToDelete = false;
      await launch();
      expect(store.reportKeys, hasLength(1));
    });

    test('come back into the store that is used by then', () async {
      final controller = await launch();
      await keep(controller, 'Broken');
      final deletion = await controller.unsent.delete(
        controller.unsent.reports.single,
      );
      final next = MemoryReportStore();
      await controller.useStore(next);

      expect(await deletion.undo!(), isTrue);
      expect(controller.unsent.reports.single.title, 'Broken');
      expect(next.reportKeys, hasLength(1));
    });

    test('hold the new one after the clock moved back', () async {
      final controller = await launch();
      for (var i = 0; i < UnsentReports.maxReports; i++) {
        now = now.add(const Duration(minutes: 1));
        await keep(controller, 'Report $i');
      }
      now = start.subtract(const Duration(hours: 1));

      expect(await keep(controller, 'New'), BugReportOutcome.kept);
      await pumpEventQueue();

      expect(controller.unsent.reports.map((report) => report.title), [
        'Report 4',
        'Report 3',
        'Report 2',
        'Report 1',
        'New',
      ]);
      expect(store.reportKeys, hasLength(UnsentReports.maxReports));
    });

    test('are listed at the next opening when the store was locked', () async {
      await keep(await launch(), 'Old');
      store.failsToRead = true;
      final controller = await launch();
      store.failsToRead = false;
      expect(controller.unsent.reports, isEmpty);

      controller.open();
      await pumpEventQueue();

      expect(controller.unsent.reports.single.title, 'Old');
    });

    test('come back after an undone deletion', () async {
      final controller = await launch();
      await keep(controller, 'Broken');
      final report = controller.unsent.reports.single;

      final deletion = await controller.unsent.delete(report);

      expect(deletion.isDone, isTrue);
      expect(store.values, isEmpty);
      expect(await deletion.undo!(), isTrue);
      expect(controller.unsent.reports, [report]);
      expect((await launch()).unsent.reports.single.title, 'Broken');
    });
  });

  group('stored draft', skip: !kISpectEnabled, () {
    test('returns after a restart', () async {
      final controller = await launch();
      controller.open(customFields: const [ticket]);
      controller
        ..whatHappened = 'Half a sen'
        ..expected = 'A total'
        ..setFieldValue(ticket, 'SHOP-1')
        ..close(controller.opening);
      await pumpEventQueue();

      final restarted = await launch();

      expect(restarted.whatHappened, 'Half a sen');
      expect(restarted.expected, 'A total');
      expect(restarted.fieldValue(ticket), 'SHOP-1');
    });

    testWidgets('is written once typing pauses', (tester) async {
      final controller = await launch();
      store.calls = 0;
      for (final text in ['B', 'Br', 'Bro']) {
        controller.whatHappened = text;
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(store.calls, 0);

      await tester.pump(const Duration(seconds: 1));

      expect(store.calls, 1);
      expect(store.values['report-draft'], contains('"Bro"'));
    });

    test('is written before another store takes over', () async {
      final controller = await launch();
      controller.whatHappened = 'Half a sen';

      await controller.useStore(MemoryReportStore(store.values));

      expect((await launch()).whatHappened, 'Half a sen');
    });

    test('moves to another store', () async {
      final controller = await launch();
      controller.whatHappened = 'Half a sen';
      final next = MemoryReportStore();

      await controller.useStore(next);
      await controller.unsent.flushDraft();

      expect(next.values['report-draft'], contains('Half a sen'));
    });

    test('does not replace what is typed already', () async {
      final first = await launch();
      first.whatHappened = 'Old';
      await first.unsent.flushDraft();

      final controller = newController()..whatHappened = 'New';
      await controller.useStore(store);

      expect(controller.whatHappened, 'New');
    });

    test('is deleted once sent, emptied or a week old', () async {
      final controller = await launch();
      Future<void> type(String text) {
        controller.whatHappened = text;
        return controller.unsent.flushDraft();
      }

      controller.open();
      await type('Broken');
      expect(store.values, isNotEmpty);
      await controller.send(onSendReport: (_) async => null);
      await pumpEventQueue();
      expect(store.values, isEmpty);

      await type('Broken');
      await type('');
      expect(store.values, isEmpty);

      await type('Broken');
      now = start.add(UnsentReports.keptFor);
      expect((await launch()).whatHappened, isEmpty);
      expect(store.values, isEmpty);
    });
  });

  group('BugReportScreen', skip: !kISpectEnabled, () {
    Finder byId(String id) => find.bySemanticsIdentifier(id);

    Future<BugReportController> openForm(
      WidgetTester tester, {
      required ISpectSendReportCallback? onSendReport,
      List<String> kept = const [],
      String text = '',
      Size size = const Size(400, 900),
      double textScale = 1,
      Locale locale = const Locale('en'),
    }) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final controller = await launch();
      for (final text in kept) {
        now = now.add(const Duration(minutes: 1));
        await keep(controller, text);
      }
      controller.whatHappened = text;
      final model = ISpectScopeModel(
        isISpectEnabled: true,
        options: ISpectOptions(onSendReport: onSendReport, reportStore: store),
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: ISpectLocalization.localizationDelegates,
          supportedLocales: ISpectLocalization.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: Localizations.override(
              context: context,
              delegates: [ISpectTextsIn(locale)],
              child: child,
            ),
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push(
                  BugReportScreen.route(model: model, controller: controller),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return controller;
    }

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    testWidgets('offers to send later once sending failed', (tester) async {
      final controller = await openForm(
        tester,
        onSendReport: offline,
        text: 'Broken',
      );
      expect(byId('ispect-bug-report-send-later'), findsNothing);

      await tap(tester, byId('ispect-bug-report-send'));
      await tap(tester, byId('ispect-bug-report-send-later'));

      expect(find.byType(BugReportScreen), findsNothing);
      expect(find.text(l10n.bugReportKept(7)), findsOneWidget);
      expect(controller.unsent.reports.single.title, 'Broken');
    });

    testWidgets('sends a kept report again and shows its link', (tester) async {
      final controller = await openForm(
        tester,
        onSendReport: (_) async => 'SHOP-1',
        kept: ['Broken'],
      );
      expect(find.text('Broken'), findsNothing);

      await tap(tester, find.text(l10n.bugReportUnsent(1)));
      expect(find.text('Broken'), findsOneWidget);
      expect(find.text('Mar 4, 12:01'), findsOneWidget);
      await tap(tester, byId('ispect-bug-report-send-again'));

      expect(find.text('SHOP-1'), findsOneWidget);
      expect(find.byType(BugReportScreen), findsOneWidget);
      expect(find.text(l10n.bugReportUnsent(1)), findsNothing);
      expect(controller.unsent.reports, isEmpty);
    });

    testWidgets('says that a kept report is still not sent', (tester) async {
      await openForm(tester, onSendReport: offline, kept: ['Broken']);
      await tap(tester, find.text(l10n.bugReportUnsent(1)));
      await tap(tester, byId('ispect-bug-report-send-again'));

      expect(find.text(l10n.bugReportStillUnsent), findsOneWidget);
      expect(find.text('Broken'), findsOneWidget);
    });

    testWidgets('undoes the deletion of a kept report', (tester) async {
      await openForm(tester, onSendReport: offline, kept: ['Broken']);
      await tap(tester, find.text(l10n.bugReportUnsent(1)));
      await tap(tester, byId('ispect-bug-report-delete-unsent'));
      expect(find.text(l10n.bugReportUnsent(1)), findsNothing);

      await tester.tap(find.text(l10n.screenshotEditorUndo));
      await tester.pumpAndSettle();

      expect(find.text(l10n.bugReportUnsent(1)), findsOneWidget);
    });

    testWidgets('says that a kept report was not deleted', (tester) async {
      await openForm(tester, onSendReport: offline, kept: ['Broken']);
      store.failsToDelete = true;
      await tap(tester, find.text(l10n.bugReportUnsent(1)));
      await tap(tester, byId('ispect-bug-report-delete-unsent'));

      expect(find.text(l10n.bugReportNotDeleted), findsOneWidget);
      expect(find.text('Broken'), findsOneWidget);
    });

    testWidgets('only deletes kept reports without a way to send', (
      tester,
    ) async {
      await openForm(tester, onSendReport: null, kept: ['Broken']);
      await tap(tester, find.text(l10n.bugReportUnsent(1)));

      expect(byId('ispect-bug-report-send-again'), findsNothing);
      expect(byId('ispect-bug-report-delete-unsent'), findsOneWidget);
    });

    const layouts = <String, ({Size size, double textScale, double keyboard})>{
      'on a phone': (size: Size(400, 900), textScale: 1, keyboard: 0),
      'over a keyboard': (size: Size(400, 900), textScale: 1, keyboard: 320),
      'with large text': (size: Size(320, 640), textScale: 2, keyboard: 0),
      'on a desktop': (size: Size(1400, 900), textScale: 1, keyboard: 0),
    };
    for (final MapEntry(key: name, value: layout) in layouts.entries) {
      testWidgets('keeps a message off the actions $name', (tester) async {
        final controller = await openForm(
          tester,
          onSendReport: (_) async => 'https://tracker.example.com/SHOP-1',
          kept: ['Broken'],
          size: layout.size,
          textScale: layout.textScale,
        );
        tester.view.viewInsets = FakeViewPadding(bottom: layout.keyboard);
        await tester.pumpAndSettle();
        await tap(tester, byId('ispect-bug-report-unsent'));
        await tap(tester, byId('ispect-bug-report-send-again'));

        expect(tester.takeException(), isNull);
        expect(controller.unsent.reports, isEmpty);
        final message = tester.getRect(
          find
              .descendant(
                of: find.byType(SnackBar),
                matching: find.byType(Material),
              )
              .first,
        );
        final actions = tester.getRect(find.byType(BugReportSubmitBar));
        final send = tester.getRect(byId('ispect-bug-report-send'));
        expect(message.top, greaterThanOrEqualTo(0));
        expect(message.overlaps(send), isFalse);
        expect(
          actions.bottom,
          lessThanOrEqualTo(layout.size.height - layout.keyboard),
        );
      });
    }

    for (final (:keyboard, :isVisible) in [
      (keyboard: 320.0, isVisible: false),
      (keyboard: 0.0, isVisible: true),
    ]) {
      testWidgets('sending ${isVisible ? 'keeps' : 'ends'} text input with a '
          '${keyboard.toInt()} px keyboard', (tester) async {
        await openForm(tester, onSendReport: offline, text: 'Broken');
        await tester.showKeyboard(find.byType(EditableText).first);
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();
        expect(tester.testTextInput.isVisible, isTrue);

        await tester.tap(byId('ispect-bug-report-send'));
        await tester.pumpAndSettle();

        expect(tester.testTextInput.isVisible, isVisible);
      });
    }

    for (final locale in ISpectLocalization.supportedLocales) {
      testWidgets('fits 320 px with 200% text in $locale', (tester) async {
        await openForm(
          tester,
          onSendReport: offline,
          kept: ['The total is wrong after I change the amount twice'],
          text: 'Broken',
          size: const Size(320, 640),
          textScale: 2,
          locale: locale,
        );
        await tap(tester, byId('ispect-bug-report-unsent'));
        await tap(tester, byId('ispect-bug-report-send-again'));
        await tap(tester, byId('ispect-bug-report-send'));

        expect(tester.takeException(), isNull);
        for (final id in [
          'ispect-bug-report-send-again',
          'ispect-bug-report-delete-unsent',
          'ispect-bug-report-send-later',
        ]) {
          final size = tester.getSize(byId(id));
          expect(size.width, lessThanOrEqualTo(320));
          expect(size.height, greaterThanOrEqualTo(48));
        }
      });
    }
  });
}
