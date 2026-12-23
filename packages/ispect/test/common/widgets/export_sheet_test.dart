import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/controllers/export_controller.dart';
import 'package:ispect/src/common/models/export_format.dart';
import 'package:ispect/src/common/widgets/export_sheet.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_ru.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_ispect.dart';

void main() {
  final en = ISpectGeneratedLocalizationEn();

  late String? clipboardText;
  late bool clipboardFails;

  setUp(() {
    clipboardText = null;
    clipboardFails = false;
    ISpect.initialize(
      ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false)),
      force: true,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            if (clipboardFails) {
              throw PlatformException(code: 'clipboard-unavailable');
            }
            clipboardText = (call.arguments as Map?)?['text'] as String?;
          }
          return null;
        });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    await ISpect.dispose();
  });

  Future<void> openAndCopy(
    WidgetTester tester,
    ExportContentBuilder contentBuilder, {
    Locale? locale,
  }) async {
    final controller = ExportController(
      availableFormats: const [ExportFormat.text],
      feedbackDuration: Duration.zero,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      appShell(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => ISpectExportSheet.show(
              context,
              controller: controller,
              contentBuilder: contentBuilder,
            ),
            child: const Text('open'),
          ),
        ),
        locale: locale,
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.copy_rounded));
    await tester.pumpAndSettle();
  }

  testWidgets('copies the built content after the sheet closes', (
    tester,
  ) async {
    await openAndCopy(
      tester,
      (_, {required action, redactKeys}) async => 'exported-body',
    );

    expect(clipboardText, 'exported-body');
    expect(find.textContaining(en.logItemCopied), findsOneWidget);
  });

  testWidgets('shows an error instead of a copied toast when building fails', (
    tester,
  ) async {
    await openAndCopy(
      tester,
      (_, {required action, redactKeys}) async =>
          throw StateError('builder failed'),
    );

    expect(clipboardText, isNull);
    expect(find.textContaining(en.logItemCopied), findsNothing);
    expect(find.text(en.copyToClipboardFailed), findsOneWidget);
  });

  testWidgets('shows an error instead of a copied toast when the clipboard '
      'write fails', (tester) async {
    clipboardFails = true;
    await openAndCopy(
      tester,
      (_, {required action, redactKeys}) async => 'exported-body',
    );

    expect(find.textContaining(en.logItemCopied), findsNothing);
    expect(find.text(en.copyToClipboardFailed), findsOneWidget);
  });

  testWidgets('reports a failed copy in the active locale', (tester) async {
    await openAndCopy(
      tester,
      (_, {required action, redactKeys}) async =>
          throw StateError('builder failed'),
      locale: const Locale('ru'),
    );

    expect(
      find.text(ISpectGeneratedLocalizationRu().copyToClipboardFailed),
      findsOneWidget,
    );
  });

  group('sheet framing', () {
    Future<void> openSheet(
      WidgetTester tester, {
      ISpectShareCallback? onShare,
      String? subtitle,
      ExportContentBuilder? contentBuilder,
    }) async {
      final controller = ExportController(
        availableFormats: ExportFormat.values,
        onShare: onShare,
        feedbackDuration: Duration.zero,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        appShell(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => ISpectExportSheet.show(
                context,
                controller: controller,
                subtitle: subtitle,
                contentBuilder:
                    contentBuilder ??
                    (_, {required action, redactKeys}) async => 'body',
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    Finder filledButtonWithText(String text) => find.ancestor(
      of: find.text(text),
      matching: find.byWidgetPredicate((widget) => widget is FilledButton),
    );

    testWidgets('without a host share callback it is an export led by '
        'download', (tester) async {
      await openSheet(tester, subtitle: '3 logs');

      expect(find.text(en.export), findsOneWidget);
      expect(find.text('3 logs'), findsOneWidget);
      expect(filledButtonWithText(en.downloadLogsFile), findsOneWidget);
      expect(find.text(en.share), findsNothing);
    });

    testWidgets('with a host share callback sharing is the primary action', (
      tester,
    ) async {
      await openSheet(tester, onShare: (_) async {});

      expect(filledButtonWithText(en.share), findsOneWidget);
      expect(find.text(en.export), findsNothing);
    });

    testWidgets('the hint follows the selected format', (tester) async {
      await openSheet(tester);

      expect(find.text(en.exportFormatJsonHint), findsOneWidget);

      await tester.tap(find.text('CSV'));
      await tester.pumpAndSettle();

      expect(find.text(en.exportFormatCsvHint), findsOneWidget);
      expect(find.text(en.exportFormatJsonHint), findsNothing);
    });

    testWidgets('locks the format and announces progress while sharing', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final content = Completer<String>();
      await openSheet(
        tester,
        onShare: (_) async {},
        contentBuilder: (_, {required action, redactKeys}) => content.future,
      );

      await tester.tap(find.text(en.share).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      await tester.tap(find.text('CSV'), warnIfMissed: false);
      await tester.pump();

      expect(find.text(en.exportFormatJsonHint), findsOneWidget);
      expect(find.bySemanticsLabel(en.loading), findsOneWidget);

      content.complete('');
      await tester.pumpAndSettle();
      semantics.dispose();
    });

    for (final (action, label, onShare) in [
      ('download', en.downloadLogsFile, null),
      ('share', en.share, (ISpectShareRequest _) async {}),
    ]) {
      testWidgets('shows an error when $action fails', (tester) async {
        await openSheet(
          tester,
          onShare: onShare,
          contentBuilder: (_, {required action, redactKeys}) async =>
              throw StateError('builder failed'),
        );

        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();

        expect(find.text(en.exportFailed), findsOneWidget);
      });
    }
  });
}
