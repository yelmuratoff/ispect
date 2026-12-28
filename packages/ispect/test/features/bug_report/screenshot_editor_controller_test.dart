import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/bug_report/controllers/screenshot_editor_controller.dart';

const _secret = Rect.fromLTRB(20, 20, 60, 50);
const _budget = 1 << 20;

Future<ISpectReportImage> _picture(Color secret, {bool isNoisy = false}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawRect(
      const Rect.fromLTWH(0, 0, 200, 100),
      Paint()..color = const Color(0xFF3366CC),
    );
  if (isNoisy) {
    final random = math.Random(1);
    for (var x = 0; x < 200; x += 2) {
      for (var y = 0; y < 100; y += 2) {
        canvas.drawRect(
          Rect.fromLTWH(x.toDouble(), y.toDouble(), 2, 2),
          Paint()..color = Color(0xFF000000 | random.nextInt(1 << 24)),
        );
      }
    }
  }
  canvas.drawRect(
    _secret,
    Paint()
      ..color = secret
      ..isAntiAlias = false,
  );
  final picture = recorder.endRecording();
  final image = picture.toImageSync(200, 100);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return ISpectReportImage.tryParse(data!.buffer.asUint8List())!;
}

Future<Color> _pixel(ISpectReportImage picture, int x, int y) async {
  final codec = await ui.instantiateImageCodec(picture.png);
  final image = (await codec.getNextFrame()).image;
  final data = await image.toByteData();
  final offset = (y * image.width + x) * 4;
  image.dispose();
  codec.dispose();
  final bytes = data!.buffer.asUint8List();
  return Color.fromARGB(
    bytes[offset + 3],
    bytes[offset],
    bytes[offset + 1],
    bytes[offset + 2],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const black = Color(0xFF000000);
  const red = Color(0xFFFF0000);
  const green = Color(0xFF00FF00);

  Future<ScreenshotEditorController> create({
    Color secret = red,
    bool isNoisy = false,
  }) async {
    final controller = ScreenshotEditorController(
      await _picture(secret, isNoisy: isNoisy),
    );
    addTearDown(controller.dispose);
    return controller;
  }

  void hide(ScreenshotEditorController controller, Offset from, Offset to) {
    controller
      ..tool = ScreenshotTool.hide
      ..beginAt(from)
      ..extendTo(to)
      ..end();
  }

  Rect areaOf(ScreenshotEditorController controller) =>
      (controller.marks.single as HiddenArea).rect;

  group('screenshot editor controller', skip: !kISpectEnabled, () {
    test('leaves nothing of a hidden area in the file', () async {
      final first = await create();
      final second = await create(secret: green);
      expect(first.image.png, isNot(second.image.png));

      for (final controller in [first, second]) {
        controller
          ..beginAt(const Offset(10, 35))
          ..extendTo(const Offset(100, 35))
          ..end();
        hide(controller, const Offset(20.4, 20.6), const Offset(59.5, 49.3));
      }
      final a = await first.flatten(maxBytes: _budget);
      final b = await second.flatten(maxBytes: _budget);

      expect(a!.png, b!.png);
      for (final (x, y) in const [(20, 20), (59, 49), (40, 35)]) {
        expect(await _pixel(a, x, y), black);
      }
      expect(await _pixel(a, 80, 35), isNot(const Color(0xFF3366CC)));
      expect(await _pixel(a, 150, 80), const Color(0xFF3366CC));
    });

    test('leaves nothing of a hidden area in a halved picture', () async {
      final first = await create(isNoisy: true);
      final second = await create(secret: green, isNoisy: true);
      final maxBytes = first.image.png.length ~/ 2;

      for (final controller in [first, second]) {
        hide(controller, _secret.topLeft, _secret.bottomRight);
      }
      final a = await first.flatten(maxBytes: maxBytes);
      final b = await second.flatten(maxBytes: maxBytes);

      expect(a!.width, lessThan(200));
      expect(a.png, b!.png);
    });

    test('undoes the marks in order', () async {
      final controller = await create();
      expect(controller.canUndo, isFalse);

      controller
        ..beginAt(const Offset(1, 1))
        ..end()
        ..hideAt(const Offset(100, 50));
      expect(controller.marks, [isA<DrawnLine>(), isA<HiddenArea>()]);

      controller.undo();
      expect(controller.marks, [isA<DrawnLine>()]);
      controller.undo();
      expect(controller.marks, isEmpty);
      expect(controller.canUndo, isFalse);
    });

    test('hides a tenth of the width around a tap, inside', () async {
      final controller = await create();

      controller.hideAt(const Offset(100, 50));
      expect(areaOf(controller), const Rect.fromLTWH(90, 40, 20, 20));

      controller
        ..undo()
        ..hideAt(const Offset(199, 1));
      expect(areaOf(controller), const Rect.fromLTWH(180, 0, 20, 20));
    });

    test('keeps a drag past the edge inside the picture', () async {
      final controller = await create();

      hide(controller, const Offset(150, 50), const Offset(500, -40));

      expect(areaOf(controller), const Rect.fromLTRB(150, 0, 200, 50));
    });

    test('drops an empty area', () async {
      final controller = await create();

      hide(controller, const Offset(10, 10), const Offset(10, 40));

      expect(controller.marks, isEmpty);
    });

    test('moves and resizes an area inside the picture', () async {
      final controller = await create();
      controller
        ..hideAt(const Offset(100, 50))
        ..moveArea(0, const Offset(500, 0));
      expect(areaOf(controller), const Rect.fromLTWH(180, 40, 20, 20));

      controller.resizeArea(0, const Offset(10, -500));
      expect(areaOf(controller), const Rect.fromLTWH(170, 40, 30, 4));
    });

    test('writes one picture at a time', () async {
      final controller = await create();
      controller.hideAt(const Offset(100, 50));

      final saving = controller.flatten(maxBytes: _budget);
      expect(controller.isSaving, isTrue);
      expect(await controller.flatten(maxBytes: _budget), isNull);
      controller.undo();

      expect(await saving, isNotNull);
      expect(controller.marks, hasLength(1));
      expect(controller.isSaving, isFalse);
    });

    test('keeps the marks when the picture cannot be written', () async {
      final controller = await create();
      controller.hideAt(const Offset(100, 50));

      expect(await controller.flatten(maxBytes: 1), isNull);

      expect(controller.hasFailed, isTrue);
      expect(controller.isSaving, isFalse);
      expect(controller.marks, hasLength(1));
    });
  });
}
