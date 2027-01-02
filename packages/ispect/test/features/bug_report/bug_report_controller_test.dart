import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/bug_report/controllers/bug_report_controller.dart';
import 'package:ispect/src/features/replay/screen_recorder.dart';
import 'package:ispect/src/features/screen_capture/screen_capture.dart';

final class _FakeCapture implements ScreenCapture {
  int _taken = 0;

  @override
  Future<CapturedScreen?> take({
    required double pixelRatio,
    required int maxBytes,
    bool requestFrame = true,
  }) async => (
    image: ISpectReportImage.tryParse(
      Uint8List(33)
        ..setAll(0, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        ..setAll(8, [0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52])
        ..setAll(16, [0, 0, 0, ++_taken, 0, 0, 0, 1]),
    )!,
    recordTime: Duration.zero,
  );
}

void main() {
  final now = DateTime(2026, 3, 4, 12);
  late ISpectLogger logger;
  late List<String> contents;
  late List<String> fileNames;
  late List<ISpectShareRequest> requests;
  late Completer<void>? gate;
  late bool fails;
  late BugReportController controller;

  Future<void> onShare(ISpectShareRequest request) async =>
      requests.add(request);

  setUp(() {
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    ISpect.initialize(logger);
    logger.clearHistory();
    contents = [];
    fileNames = [];
    requests = [];
    gate = null;
    fails = false;
    controller = BugReportController(
      clock: () => now,
      share:
          (
            content, {
            required fileName,
            required pictures,
            required onShare,
          }) async {
            await gate?.future;
            if (fails) throw StateError('no share');
            contents.add(content);
            fileNames.add(fileName);
            await onShare(
              const ISpectShareRequest(
                filePaths: ['report.json'],
                subject: 'x',
              ),
            );
          },
      save: (content, {required fileName}) async {
        contents.add(content);
        fileNames.add(fileName);
        return '/logs/$fileName.json';
      },
    );
  });

  tearDown(() async {
    controller.dispose();
    await ISpect.dispose();
  });

  void log(String text, {Duration ago = Duration.zero, bool error = false}) =>
      logger.logData(
        ISpectLogData(
          text,
          time: now.subtract(ago),
          key: error ? ISpectLogType.error.key : ISpectLogType.info.key,
          logLevel: error ? LogLevel.error : LogLevel.info,
        ),
      );

  List<String?> messages() => [
    for (final entry in controller.contents.logs) entry.message,
  ];

  group('BugReportController', skip: !kISpectEnabled, () {
    test('takes the last five minutes by default', () {
      log('old', ago: const Duration(minutes: 6));
      log('recent', ago: const Duration(minutes: 4));
      log('failure', error: true);

      controller.open();

      expect(controller.window, BugReportWindow.fiveMinutes);
      expect(messages(), ['recent', 'failure']);
      expect(controller.contents.errors, 1);
      expect(controller.contents.requests, 0);
      expect(controller.contents.steps.map((step) => step.text), ['failure']);
    });

    test('writes the changes taken when it was opened', () async {
      final changes = ['Theme: dark'];
      controller
        ..open(activeChanges: changes)
        ..whatHappened = 'Broken';
      changes.clear();

      await controller.send();

      final report = const LogsJsonService().getReportFromJson(
        contents.single,
      )!;
      expect(report.activeChanges, ['Theme: dark']);

      controller.open();

      expect(controller.activeChanges, isEmpty);
    });

    test('changes the list with the window', () {
      log('old', ago: const Duration(minutes: 20));
      log('minute', ago: const Duration(seconds: 30));
      controller
        ..open()
        ..selectWindow(BugReportWindow.oneMinute);
      expect(messages(), ['minute']);

      controller.selectWindow(BugReportWindow.session);

      expect(messages(), ['old', 'minute']);
      expect(controller.contents.from, isNull);
    });

    test('counts a request once', () {
      for (final type in [
        ISpectLogType.httpRequest,
        ISpectLogType.httpResponse,
      ]) {
        logger.logData(
          ISpectLogData(
            type.key,
            time: now,
            key: type.key,
            additionalData: const <String, dynamic>{
              TraceKeys.category: TraceCategoryIds.network,
              TraceKeys.meta: <String, dynamic>{'requestId': 'one'},
            },
          ),
        );
      }

      controller.open();

      expect(controller.contents.requests, 1);
    });

    test('keeps the list it took when it was opened', () {
      log('before');
      controller.open();
      log('while typing');

      expect(messages(), ['before']);

      controller.open();

      expect(messages(), ['before', 'while typing']);
    });

    testWidgets('fixes the replay of the window when it is opened', (
      tester,
    ) async {
      var time = now.subtract(const Duration(minutes: 7));
      final capture = _FakeCapture();
      final recorder = ScreenRecorder(
        capture: capture,
        isHostVisible: () => true,
        maxBytes: 1024,
        clock: () => time,
      )..start();
      final replaying = BugReportController(
        clock: () => now,
        recorder: recorder,
        save: (content, {required fileName}) async {
          contents.add(content);
          return fileName;
        },
      );
      addTearDown(replaying.dispose);
      Future<void> record(Duration ago) async {
        time = now.subtract(ago);
        await tester.pump(const Duration(seconds: 1));
      }

      Future<int> sentFrames() async {
        replaying.whatHappened = 'Broken';
        final sending = replaying.send();
        await tester.pump();
        await sending;
        return const LogsJsonService()
            .getReportFromJson(contents.last)!
            .frames
            .length;
      }

      await record(const Duration(minutes: 7));
      await record(const Duration(minutes: 3));
      await record(const Duration(minutes: 2));
      replaying.open();
      await record(Duration.zero);

      expect(replaying.replayFrames, hasLength(2));
      expect(replaying.contents.replayDuration, const Duration(minutes: 1));
      expect(replaying.includesReplay, isTrue);
      replaying.selectWindow(BugReportWindow.session);
      expect(replaying.replayFrames, hasLength(3));
      expect(replaying.contents.replayDuration, const Duration(minutes: 5));

      replaying.includesReplay = false;
      expect(await sentFrames(), 0);
      expect(replaying.includesReplay, isTrue);

      replaying.open();
      expect(await sentFrames(), 3);

      replaying.open();
      recorder.stop();
      expect(await sentFrames(), 0);
    });

    test('asks for the text before it sends', () async {
      controller
        ..open()
        ..whatHappened = '  \n ';

      final outcome = await controller.send(onShare: onShare);

      expect(outcome, BugReportOutcome.missingText);
      expect(controller.isTextMissing, isTrue);
      expect(contents, isEmpty);
    });

    test('shares the report and keeps the draft until it is cleared', () async {
      log('recent');
      controller
        ..open()
        ..whatHappened = 'Payment "failed"\nsecond line 🙂'
        ..expected = 'A receipt'
        ..selectWindow(BugReportWindow.oneMinute);

      final outcome = await controller.send(onShare: onShare);

      expect(outcome, BugReportOutcome.shared);
      final report = const LogsJsonService().getReportFromJson(
        contents.single,
      )!;
      expect(report.whatHappened, 'Payment "failed"\nsecond line 🙂');
      expect(report.expected, 'A receipt');
      expect(report.from, now.subtract(const Duration(minutes: 1)));
      expect(fileNames.single, 'ispect-report-2026-03-04');
      expect(requests.single.subject, 'Payment "failed"');
      expect(requests.single.filePaths, ['report.json']);
      expect(controller.expected, 'A receipt');
      expect(controller.hasSharedDraft, isTrue);

      controller.clearSharedDraft();

      expect(controller.whatHappened, isEmpty);
      expect(controller.expected, isEmpty);
      expect(controller.window, BugReportWindow.fiveMinutes);
    });

    test('an opening before the shared draft is cleared keeps it', () async {
      controller
        ..open()
        ..whatHappened = 'Broken';
      await controller.send(onShare: onShare);
      controller
        ..close(controller.opening)
        ..clearSharedDraftAfter(Duration.zero)
        ..open();
      await Future<void>.delayed(Duration.zero);

      expect(controller.whatHappened, 'Broken');
    });

    test('a failure to send after sharing keeps the draft', () async {
      controller
        ..open()
        ..whatHappened = 'Broken';
      await controller.send(onShare: onShare);
      final outcome = await controller.send(
        onSendReport: (_) async => throw StateError('offline'),
      );

      expect(outcome, BugReportOutcome.notSent);
      expect(controller.hasSharedDraft, isFalse);
      controller.clearSharedDraft();
      expect(controller.whatHappened, 'Broken');
    });

    test('the next opening keeps a shared draft that was kept', () async {
      controller
        ..open()
        ..whatHappened = 'Broken';
      await controller.send(onShare: onShare);
      controller
        ..close(controller.opening)
        ..keepSharedDraft()
        ..open();

      expect(controller.whatHappened, 'Broken');
    });

    test('saves the file without a share callback', () async {
      controller
        ..open()
        ..whatHappened = 'Broken';

      final outcome = await controller.send();

      expect(outcome, BugReportOutcome.saved);
      expect(controller.savedPath, '/logs/ispect-report-2026-03-04.json');
      expect(jsonDecode(contents.single), containsPair('logs', isEmpty));
    });

    test('cuts the subject and masks what is sensitive in it', () async {
      controller
        ..open()
        ..whatHappened = 'password=hunter2secret ${'long ' * 40}';

      await controller.send(onShare: onShare);

      final subject = requests.single.subject!;
      expect(subject, isNot(contains('hunter2secret')));
      expect(subject.runes.length, lessThanOrEqualTo(80));
      expect(contents.single, isNot(contains('hunter2secret')));
    });

    test('does not start twice', () async {
      gate = Completer<void>();
      controller
        ..open()
        ..whatHappened = 'Broken';

      final first = controller.send(onShare: onShare);
      expect(controller.isSending, isTrue);
      expect(await controller.send(onShare: onShare), BugReportOutcome.busy);

      gate!.complete();
      expect(await first, BugReportOutcome.shared);
      expect(contents, hasLength(1));
    });

    test('keeps the draft when sharing fails', () async {
      fails = true;
      controller
        ..open()
        ..whatHappened = 'Broken';

      final outcome = await controller.send(onShare: onShare);

      expect(outcome, BugReportOutcome.failed);
      expect(controller.hasFailed, isTrue);
      expect(controller.isSending, isFalse);
      expect(controller.whatHappened, 'Broken');
    });

    test('shows the metadata as it will be sent', () async {
      controller.open(
        metadataProvider: () async =>
            const ISpectMetadata(appName: 'Shop', device: 'Pixel 8'),
      );
      expect(controller.metadataState, BugReportMetadataState.loading);

      controller.whatHappened = 'Broken';
      await controller.send(onShare: onShare);

      expect(controller.metadataState, BugReportMetadataState.ready);
      expect(controller.metadataFields, {
        'appName': 'Shop',
        'device': 'Pixel 8',
      });
      expect(contents.single, contains('Pixel 8'));
    });

    test('sends without metadata when the provider fails', () async {
      controller
        ..open(metadataProvider: () => throw StateError('no metadata'))
        ..whatHappened = 'Broken';

      final outcome = await controller.send(onShare: onShare);

      expect(outcome, BugReportOutcome.shared);
      expect(controller.metadataState, BugReportMetadataState.failed);
    });

    test('shares the Markdown of the report as the text', () async {
      log('failure', error: true);
      controller
        ..open()
        ..whatHappened = 'Broken';

      await controller.send(onShare: onShare);

      expect(requests.single.text, startsWith('### What went wrong?'));
      expect(requests.single.text, contains('failure'));
    });

    test('gives the Markdown and keeps the draft when copying', () async {
      controller
        ..open()
        ..whatHappened = 'Broken';

      final copy = await controller.copyText();

      expect(copy.outcome, BugReportOutcome.copied);
      expect(copy.text, startsWith('### What went wrong?\n\nBroken'));
      expect(controller.whatHappened, 'Broken');
      expect(controller.sentCount, 0);
      expect(contents, isEmpty);
    });

    test('asks for the description before copying', () async {
      controller.open();

      final copy = await controller.copyText();

      expect(copy.outcome, BugReportOutcome.missingText);
      expect(copy.text, isNull);
      expect(controller.isTextMissing, isTrue);
    });

    test('keeps secrets out of the Markdown', () async {
      const secret = 'hunter2secret';
      log('password=$secret', error: true);
      controller
        ..open(
          metadataProvider: () => const ISpectMetadata(
            appName: 'Shop',
            extra: {'password': secret},
          ),
        )
        ..whatHappened = 'Broken password=$secret'
        ..expected = 'token=$secret';

      final copy = await controller.copyText();
      await controller.send(onShare: onShare);

      expect(copy.text, contains('Shop'));
      expect(copy.text, isNot(contains(secret)));
      expect(requests.single.text, isNot(contains(secret)));
      expect(requests.single.subject, isNot(contains(secret)));
    });

    test('sends a redacted request and clears the draft', () async {
      const secret = 'hunter2secret';
      log('password=$secret', error: true);
      late ISpectReportRequest sent;
      controller
        ..open(
          metadataProvider: () => const ISpectMetadata(
            appName: 'Shop',
            extra: {'password': secret},
          ),
        )
        ..whatHappened = 'Broken password=$secret\nmore';

      final outcome = await controller.send(
        onSendReport: (request) async {
          sent = request;
          return ' APP-7 ';
        },
      );

      expect(outcome, BugReportOutcome.sent);
      expect(controller.sentLink, 'APP-7');
      expect(controller.whatHappened, isEmpty);
      expect(controller.sentCount, 1);
      expect(contents, isEmpty);
      expect(sent.fileName, 'ispect-report-2026-03-04.json');
      expect(sent.title, startsWith('Broken'));
      expect(sent.title, isNot(contains('more')));
      expect(sent.markdown, startsWith('### What went wrong?'));
      expect(
        const LogsJsonService().getReportFromJson(sent.sessionJson)!.steps,
        hasLength(1),
      );
      for (final text in [
        sent.title,
        sent.markdown,
        sent.sessionJson,
        sent.report.whatHappened,
        sent.report.steps.single.text,
      ]) {
        expect(text, isNot(contains(secret)));
      }
    });

    test('marks a title that was cut short', () async {
      late ISpectReportRequest sent;
      controller
        ..open()
        ..whatHappened = '${'word ' * 15}tail is too long';

      await controller.send(
        onSendReport: (request) async {
          sent = request;
          return null;
        },
      );

      expect(sent.title, '${'word ' * 15}tail…');
    });

    test('has no link when sending returns none', () async {
      controller
        ..open()
        ..whatHappened = 'Broken';

      final outcome = await controller.send(onSendReport: (_) async => null);

      expect(outcome, BugReportOutcome.sent);
      expect(controller.sentLink, isEmpty);
    });

    test('needs no text about an error and takes the title from it', () async {
      controller
        ..open()
        ..attachAbout(
          ISpectLogData(
            'Payment failed',
            time: now,
            key: ISpectLogType.error.key,
            logLevel: LogLevel.error,
          ),
        );
      late ISpectReportRequest sent;

      final outcome = await controller.send(
        onSendReport: (request) async {
          sent = request;
          return null;
        },
      );

      expect(outcome, BugReportOutcome.sent);
      expect(sent.title, contains('Payment failed'));
      expect(sent.markdown, isNot(contains('What went wrong?')));
    });

    test('takes a picture in place of the text', () async {
      final withPicture = BugReportController(capture: _FakeCapture());
      addTearDown(withPicture.dispose);
      withPicture.open();
      await pumpEventQueue();
      Future<BugReportOutcome> send() =>
          withPicture.send(onSendReport: (_) async => null);

      expect(await send(), BugReportOutcome.missingText);
      expect(withPicture.isTextMissing, isTrue);
      withPicture.attachScreenshot();

      expect(withPicture.isTextMissing, isFalse);
      expect(await send(), BugReportOutcome.sent);
    });

    test('puts the picture into the request', () async {
      final withPicture = BugReportController(capture: _FakeCapture());
      addTearDown(withPicture.dispose);
      late ISpectReportRequest sent;
      withPicture.open();
      await pumpEventQueue();
      withPicture
        ..attachScreenshot()
        ..whatHappened = 'Broken';

      await withPicture.send(
        onSendReport: (request) async {
          sent = request;
          return null;
        },
      );

      expect(sent.report.screenshot, isNotNull);
    });

    test('keeps the draft and logs no content when sending fails', () async {
      controller
        ..open()
        ..whatHappened = 'Broken widget';

      final outcome = await controller.send(
        onSendReport: (_) async => throw StateError('Broken widget refused'),
      );

      expect(outcome, BugReportOutcome.notSent);
      expect(controller.isNotSent, isTrue);
      expect(controller.isSending, isFalse);
      expect(controller.whatHappened, 'Broken widget');
      expect(logger.history.last.message, 'Bug report not sent: StateError');
    });

    group('the id of a request', () {
      const severity = ISpectReportText(id: 'severity', label: 'Severity');

      Future<String> failToSend() async {
        late String id;
        await controller.send(
          onSendReport: (request) async {
            id = request.id;
            throw StateError('offline');
          },
        );
        return id;
      }

      setUp(
        () => controller
          ..open(customFields: const [severity])
          ..whatHappened = 'Broken',
      );

      test('stays when the same report is sent again', () async {
        final id = await failToSend();

        expect(id, matches(RegExp(r'^[a-z0-9]{16}$')));
        expect(await failToSend(), id);

        controller
          ..close(controller.opening)
          ..open(customFields: const [severity]);
        expect(await failToSend(), id);
      });

      final changes = <String, void Function()>{
        'the text': () => controller.whatHappened = 'Broken badly',
        'the expectation': () => controller.expected = 'Works',
        'a field': () => controller.setFieldValue(severity, 'High'),
        'the window': () => controller.selectWindow(BugReportWindow.session),
        'the error': () => controller.attachAbout(
          ISpectLogData(
            'failed',
            time: now,
            key: ISpectLogType.error.key,
            logLevel: LogLevel.error,
          ),
        ),
      };
      for (final MapEntry(key: name, value: change) in changes.entries) {
        test('is new once $name changed', () async {
          final id = await failToSend();
          change();

          expect(await failToSend(), isNot(id));
        });
      }

      test('is new for the next report with the same text', () async {
        late String id;
        await controller.send(
          onSendReport: (request) async {
            id = request.id;
            return null;
          },
        );
        controller.whatHappened = 'Broken';

        expect(await failToSend(), isNot(id));
      });
    });

    test('sends once however often it is asked to', () async {
      final answer = Completer<String?>();
      var calls = 0;
      Future<String?> onSendReport(ISpectReportRequest request) {
        calls++;
        return answer.future;
      }

      controller
        ..open()
        ..whatHappened = 'Broken';

      final first = controller.send(onSendReport: onSendReport);
      final second = await controller.send(onSendReport: onSendReport);
      answer.complete(null);

      expect(second, BugReportOutcome.busy);
      expect(await first, BugReportOutcome.sent);
      expect(calls, 1);
    });

    test('keeps the draft when sending never answers', () async {
      final hanging = BugReportController(sendTimeout: Duration.zero);
      addTearDown(hanging.dispose);
      hanging
        ..open()
        ..whatHappened = 'Broken';

      final outcome = await hanging.send(
        onSendReport: (_) => Completer<String?>().future,
      );

      expect(outcome, BugReportOutcome.notSent);
      expect(hanging.isSending, isFalse);
      expect(hanging.whatHappened, 'Broken');
    });

    test('finishes sending after the form and its owner are gone', () async {
      final disposed = BugReportController();
      final answer = Completer<String?>();
      disposed
        ..open()
        ..whatHappened = 'Broken';
      final sending = disposed.send(onSendReport: (_) => answer.future);
      disposed
        ..close(disposed.opening)
        ..dispose();
      answer.complete('APP-1');

      expect(await sending, BugReportOutcome.sent);
    });

    test('offers the current screen after a replay frame is taken', () async {
      final withPicture = BugReportController(capture: _FakeCapture());
      addTearDown(withPicture.dispose);
      withPicture.open();
      await pumpEventQueue();
      final frame = (await _FakeCapture().take(pixelRatio: 1, maxBytes: 1024))!;
      final other = ISpectReportImage.tryParse(
        Uint8List.fromList(frame.image.png)..[19] = 9,
      )!;

      withPicture.useReplayFrame(other);

      expect(withPicture.screenshot, same(other));
      expect(withPicture.canUseCurrentScreen, isTrue);
    });
  });
}
