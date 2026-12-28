import 'dart:ui' as ui;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/bug_report/presentation/screens/screenshot_editor_screen.dart';
import 'package:material_ui/material_ui.dart';

Future<ISpectReportImage> _picture(int width, int height) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = const Color(0xFF3366CC),
  );
  final picture = recorder.endRecording();
  final image = picture.toImageSync(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return ISpectReportImage.tryParse(data!.buffer.asUint8List())!;
}

void main() {
  final l10n = ISpectGeneratedLocalizationEn();
  const picture = ValueKey('ispect-screenshot-editor-picture');
  const firstArea = ValueKey(0);

  Future<List<ISpectReportImage?>> openEditor(
    WidgetTester tester, {
    Size size = const Size(400, 800),
    Size pictureSize = const Size(200, 400),
    double textScale = 1,
    int maxBytes = 1 << 20,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final image = (await tester.runAsync(
      () => _picture(pictureSize.width.toInt(), pictureSize.height.toInt()),
    ))!;
    final model = ISpectScopeModel(isISpectEnabled: true);
    final results = <ISpectReportImage?>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: ISpectLocalization.localizationDelegates,
        supportedLocales: ISpectLocalization.supportedLocales,
        builder: (context, child) => ISpectScopeController(
          model: model,
          child: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => results.add(
              await Navigator.of(context).push(
                ScreenshotEditorScreen.route(
                  model: model,
                  image: image,
                  maxBytes: maxBytes,
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return results;
  }

  Future<void> waitFor(WidgetTester tester, bool Function() isDone) async {
    for (var attempt = 0; attempt < 500 && !isDone(); attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(isDone(), isTrue);
  }

  Future<void> press(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  Future<void> addArea(WidgetTester tester) async {
    await press(tester, l10n.screenshotEditorHide);
    await press(tester, l10n.screenshotEditorAddArea);
  }

  group('screenshot editor screen', skip: !kISpectEnabled, () {
    testWidgets('hides a rectangle for a tap and for a drag', (tester) async {
      await openEditor(tester);
      await press(tester, l10n.screenshotEditorHide);
      final bounds = tester.getRect(find.byKey(picture));

      await tester.tapAt(bounds.center);
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byKey(firstArea)).width,
        moreOrLessEquals(bounds.width / 10, epsilon: 0.01),
      );

      await tester.dragFrom(bounds.center, Offset(bounds.width, bounds.height));
      await tester.pumpAndSettle();
      final dragged = tester.getRect(find.byKey(const ValueKey(1)));
      expect(dragged.right, moreOrLessEquals(bounds.right, epsilon: 0.01));
      expect(dragged.bottom, moreOrLessEquals(bounds.bottom, epsilon: 0.01));
    });

    testWidgets('moves and resizes an area with the keyboard', (tester) async {
      await openEditor(tester);
      await addArea(tester);
      final added = tester.getRect(find.byKey(firstArea));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      final moved = tester.getRect(find.byKey(firstArea));
      expect(moved.left, greaterThan(added.left));
      expect(moved.width, moreOrLessEquals(added.width, epsilon: 0.01));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(
        tester.getRect(find.byKey(firstArea)).height,
        greaterThan(added.height),
      );
    });

    testWidgets('moves and resizes an area for a screen reader', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openEditor(tester);
      await addArea(tester);

      Future<void> perform(String label) async {
        final node = tester.getSemantics(
          find.bySemanticsLabel(l10n.screenshotEditorArea(1)),
        );
        tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(
          node.id,
          SemanticsAction.customAction,
          CustomSemanticsAction.getIdentifier(
            CustomSemanticsAction(label: label),
          ),
        );
        await tester.pump();
      }

      final added = tester.getRect(find.byKey(firstArea));
      await perform(l10n.screenshotEditorMoveLeft);
      expect(tester.getRect(find.byKey(firstArea)).left, lessThan(added.left));
      await perform(l10n.screenshotEditorWider);
      expect(
        tester.getRect(find.byKey(firstArea)).width,
        greaterThan(added.width),
      );
      semantics.dispose();
    });

    testWidgets('returns a new picture on Done', (tester) async {
      final results = await openEditor(tester);
      await addArea(tester);

      await tester.tap(find.text(l10n.screenshotEditorDone));
      await waitFor(tester, () => results.isNotEmpty);
      await tester.pumpAndSettle();

      expect(results.single, isNotNull);
      expect(find.byType(ScreenshotEditorScreen), findsNothing);
    });

    testWidgets('stays open when the picture cannot be saved', (tester) async {
      final results = await openEditor(tester, maxBytes: 1);
      await addArea(tester);

      await tester.tap(find.text(l10n.screenshotEditorDone));
      await waitFor(
        tester,
        () => find.text(l10n.screenshotEditorFailed).evaluate().isNotEmpty,
      );

      expect(results, isEmpty);
      expect(find.byKey(firstArea), findsOneWidget);
    });

    testWidgets('leaves at once without marks', (tester) async {
      final results = await openEditor(tester);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(ScreenshotEditorScreen), findsNothing);
      expect(results, [null]);
    });

    testWidgets('asks before it discards marks', (tester) async {
      final results = await openEditor(tester);
      await addArea(tester);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await press(tester, l10n.networkRuleKeepEditing);
      expect(find.byKey(firstArea), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await press(tester, l10n.networkRuleDiscard);

      expect(find.byType(ScreenshotEditorScreen), findsNothing);
      expect(results, [null]);
    });

    for (final size in const [Size(360, 640), Size(1200, 800)]) {
      for (final pictureSize in const [Size(200, 400), Size(400, 200)]) {
        testWidgets('fits $size with a $pictureSize picture and large text', (
          tester,
        ) async {
          await openEditor(
            tester,
            size: size,
            pictureSize: pictureSize,
            textScale: 2,
          );
          await addArea(tester);

          final bounds = tester.getRect(find.byKey(picture));
          expect(bounds.width, greaterThan(0));
          expect(bounds.right, lessThanOrEqualTo(size.width));
          expect(bounds.bottom, lessThanOrEqualTo(size.height));
          expect(
            tester.getSize(find.bySubtype<FilledButton>()).height,
            greaterThanOrEqualTo(48),
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
