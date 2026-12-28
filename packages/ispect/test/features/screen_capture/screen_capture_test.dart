import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/screen_capture/screen_capture.dart';
import 'package:material_ui/material_ui.dart';

const _red = Color(0xFFFF0000);
const _green = Color(0xFF00FF00);
const _magenta = Color(0xFFFF00FF);
const _maxBytes = 4 * 1024 * 1024;

final _targetKey = GlobalKey();

RenderBox? _target() =>
    _targetKey.currentContext?.findRenderObject() as RenderBox?;

Future<T> _finish<T>(WidgetTester tester, Future<T> pending) async {
  var isDone = false;
  late T result;
  unawaited(
    pending.then((value) {
      result = value;
      isDone = true;
    }),
  );
  await tester.pump();
  for (var attempt = 0; !isDone && attempt < 500; attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(isDone, isTrue, reason: 'the capture did not finish');
  return result;
}

Future<bool> _hasColor(
  WidgetTester tester,
  Future<ui.Image> Function() source,
  Color color,
) async => (await tester.runAsync(() async {
  final image = await source();
  final data = await image.toByteData();
  image.dispose();
  final pixels = data!.buffer.asUint8List();
  final argb = color.toARGB32();
  for (var i = 0; i < pixels.length; i += 4) {
    if (pixels[i] == (argb >> 16 & 0xFF) &&
        pixels[i + 1] == (argb >> 8 & 0xFF) &&
        pixels[i + 2] == (argb & 0xFF)) {
      return true;
    }
  }
  return false;
}))!;

Future<ui.Image> _decode(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final frame = await codec.getNextFrame();
  codec.dispose();
  return frame.image;
}

ui.Image _noise(double scale) {
  final random = math.Random(1);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(scale);
  for (var x = 0.0; x < 200; x += 2) {
    for (var y = 0.0; y < 200; y += 2) {
      canvas.drawRect(
        Rect.fromLTWH(x, y, 2, 2),
        Paint()..color = Color(0xFF000000 | random.nextInt(0x1000000)),
      );
    }
  }
  final picture = recorder.endRecording();
  final side = (200 * scale).floor();
  final image = picture.toImageSync(side, side);
  picture.dispose();
  return image;
}

final class _FailingPainter extends CustomPainter {
  _FailingPainter(this.shouldFail);

  final ValueGetter<bool> shouldFail;

  @override
  void paint(Canvas canvas, Size size) {
    if (shouldFail()) throw StateError('synthetic paint failure');
  }

  @override
  bool shouldRepaint(_FailingPainter oldDelegate) => false;
}

Widget _colorBox(Color color) =>
    SizedBox(width: 100, height: 100, child: ColoredBox(color: color));

void main() {
  group('screen capture', skip: !kISpectEnabled, () {
    testWidgets('takes a picture at the asked ratio', (tester) async {
      await tester.pumpWidget(SizedBox.expand(key: _targetKey));

      final captured = await _finish(
        tester,
        ScreenCapture(root: _target).take(pixelRatio: 0.5, maxBytes: _maxBytes),
      );

      expect(captured!.image.width, 400);
      expect(captured.image.height, 300);
      expect(captured.recordTime, greaterThanOrEqualTo(Duration.zero));
    });

    testWidgets('lowers the ratio to keep the size limits', (tester) async {
      await tester.pumpWidget(
        OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: 0,
          minHeight: 0,
          maxWidth: 5000,
          maxHeight: 100,
          child: SizedBox(key: _targetKey, width: 5000, height: 100),
        ),
      );

      final captured = await _finish(
        tester,
        ScreenCapture(root: _target).take(pixelRatio: 1, maxBytes: _maxBytes),
      );

      expect(captured!.image.width, ISpectReportImage.maxDimension);
      expect(captured.image.height, 81);
    });

    testWidgets('halves a picture that is too large', (tester) async {
      final full = await _finish(
        tester,
        ScreenCapture.encode(_noise, maxBytes: _maxBytes),
      );
      expect(full!.width, 200);

      final halved = await _finish(
        tester,
        ScreenCapture.encode(_noise, maxBytes: full.png.length - 1),
      );
      expect(halved!.width, 100);

      final scales = <double>[];
      final none = await _finish(
        tester,
        ScreenCapture.encode((scale) {
          scales.add(scale);
          return _noise(scale);
        }, maxBytes: 10),
      );
      expect(none, isNull);
      expect(scales, [1, 0.5, 0.25, 0.125]);
    });

    testWidgets('gives nothing without a render object', (tester) async {
      await tester.pumpWidget(const SizedBox());

      final captured = await _finish(
        tester,
        ScreenCapture(
          root: () => null,
        ).take(pixelRatio: 1, maxBytes: _maxBytes),
      );

      expect(captured, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('gives nothing for a zero size', (tester) async {
      await tester.pumpWidget(Center(child: SizedBox.shrink(key: _targetKey)));

      final captured = await _finish(
        tester,
        ScreenCapture(root: _target).take(pixelRatio: 1, maxBytes: _maxBytes),
      );

      expect(captured, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('gives nothing when painting throws', (tester) async {
      var shouldFail = false;
      await tester.pumpWidget(
        CustomPaint(
          key: _targetKey,
          painter: _FailingPainter(() => shouldFail),
          size: const Size(100, 100),
        ),
      );
      shouldFail = true;

      final captured = await _finish(
        tester,
        ScreenCapture(root: _target).take(pixelRatio: 1, maxBytes: _maxBytes),
      );

      expect(captured, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('gives up when no frame arrives in time', (tester) async {
      await tester.pumpWidget(SizedBox.expand(key: _targetKey));
      var rootReads = 0;
      var isDone = false;
      CapturedScreen? captured;
      unawaited(
        ScreenCapture(
          root: () {
            rootReads++;
            return _target();
          },
        ).take(pixelRatio: 1, maxBytes: _maxBytes).then((value) {
          captured = value;
          isDone = true;
        }),
      );

      await tester.pump(const Duration(seconds: 2));
      await tester.pump();

      expect(isDone, isTrue);
      expect(captured, isNull);
      expect(rootReads, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('pictures the host and its dialogs, not ISpect', (
      tester,
    ) async {
      addTearDown(ISpect.dispose);
      final screenKey = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: screenKey,
          child: MaterialApp(
            localizationsDelegates: ISpectLocalization.localizationDelegates,
            supportedLocales: ISpectLocalization.supportedLocales,
            builder: (_, child) => ISpectBuilder.wrap(
              options: ISpectOptions(
                panelBuilder: (_, data) => Stack(
                  textDirection: TextDirection.ltr,
                  children: [
                    Positioned.fill(child: data.child!),
                    Positioned(right: 0, top: 0, child: _colorBox(_magenta)),
                  ],
                ),
              ),
              child: child!,
            ),
            home: const Scaffold(body: Text('host')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      unawaited(
        showDialog<void>(
          context: tester.element(find.text('host')),
          builder: (_) => Center(child: _colorBox(_red)),
        ),
      );
      unawaited(
        tester
            .stateList<NavigatorState>(find.byType(Navigator))
            .last
            .push(
              PageRouteBuilder<void>(
                opaque: false,
                pageBuilder: (_, __, ___) => Align(
                  alignment: Alignment.bottomLeft,
                  child: _colorBox(_green),
                ),
              ),
            ),
      );
      await tester.pumpAndSettle();
      final host = find.byWidgetPredicate(
        (widget) =>
            widget is RepaintBoundary &&
            widget.key is GlobalKey &&
            widget.key.toString().contains('ISpect host'),
      );

      final captured = await _finish(
        tester,
        ScreenCapture(
          root: () => tester.renderObject<RenderBox>(host),
        ).take(pixelRatio: 1, maxBytes: _maxBytes),
      );

      Future<ui.Image> live() =>
          (screenKey.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage();
      Future<ui.Image> picture() => _decode(captured!.image.png);
      expect(await _hasColor(tester, live, _green), isTrue);
      expect(await _hasColor(tester, live, _magenta), isTrue);
      expect(await _hasColor(tester, picture, _red), isTrue);
      expect(await _hasColor(tester, picture, _green), isFalse);
      expect(await _hasColor(tester, picture, _magenta), isFalse);
    });

    testWidgets('changing the options does not remount the host', (
      tester,
    ) async {
      addTearDown(ISpect.dispose);
      Widget app({required bool recordUserActions}) => MaterialApp(
        localizationsDelegates: ISpectLocalization.localizationDelegates,
        supportedLocales: ISpectLocalization.supportedLocales,
        builder: (_, child) => ISpectBuilder.wrap(
          options: ISpectOptions(recordUserActions: recordUserActions),
          child: child!,
        ),
        home: const Scaffold(body: TextField()),
      );

      await tester.pumpWidget(app(recordUserActions: false));
      await tester.pumpAndSettle();
      final state = tester.state(find.byType(TextField));
      await tester.pumpWidget(app(recordUserActions: true));
      await tester.pumpAndSettle();

      expect(tester.state(find.byType(TextField)), same(state));
    });
  });
}
