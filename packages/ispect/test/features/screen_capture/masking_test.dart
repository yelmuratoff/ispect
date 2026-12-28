import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/screen_capture/masking/masking_painting_context.dart';
import 'package:material_ui/material_ui.dart';

final _rootKey = GlobalKey();

late ui.Image _greenImage;
late ui.Image _purpleImage;

RenderRepaintBoundary get _root =>
    _rootKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;

String _name(int secret) => secret == 0 ? '1234567890' : '9876543210';

ui.Image _image(int secret) => secret == 0 ? _greenImage : _purpleImage;

Widget _text(int secret) => SizedBox(width: 200, child: Text(_name(secret)));

Future<ui.Image> _solidImage(Color color) async {
  final recorder = ui.PictureRecorder();
  Canvas(
    recorder,
  ).drawRect(const Rect.fromLTWH(0, 0, 40, 40), Paint()..color = color);
  final picture = recorder.endRecording();
  final image = await picture.toImage(40, 40);
  picture.dispose();
  return image;
}

Future<void> _loadFont(String family, String file) {
  final root = Platform.environment['FLUTTER_ROOT'];
  final bytes = File(
    '$root/bin/cache/artifacts/material_fonts/$file',
  ).readAsBytes().then(ByteData.sublistView);
  return (FontLoader(family)..addFont(bytes)).load();
}

Widget _app(Widget child) => RepaintBoundary(
  key: _rootKey,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      appBar: AppBar(leading: const BackButton(), title: const Text('Title')),
      floatingActionButton: FloatingActionButton(
        onPressed: () {},
        child: const Icon(Icons.add),
      ),
      body: Center(
        child: Card(
          child: Padding(padding: const EdgeInsets.all(20), child: child),
        ),
      ),
    ),
  ),
);

Future<void> _show(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(_app(child));
  await tester.pumpAndSettle();
}

Future<Uint8List> _pixels(WidgetTester tester, {required bool masked}) async =>
    (await tester.runAsync(() async {
      final root = _root;
      final ui.Image image;
      if (masked) {
        final picture = recordMasked(root, pixelRatio: 1);
        image = await picture.toImage(
          root.size.width.ceil(),
          root.size.height.ceil(),
        );
        picture.dispose();
      } else {
        image = await root.toImage();
      }
      final data = await image.toByteData();
      image.dispose();
      return data!.buffer.asUint8List();
    }))!;

int _indexOfColor(Uint8List pixels, Color color) {
  final argb = color.toARGB32();
  for (var i = 0; i < pixels.length; i += 4) {
    if (pixels[i] == (argb >> 16 & 0xFF) &&
        pixels[i + 1] == (argb >> 8 & 0xFF) &&
        pixels[i + 2] == (argb & 0xFF)) {
      return i ~/ 4;
    }
  }
  return -1;
}

Future<void> _expectMasked(
  WidgetTester tester,
  Widget Function(int secret) build, {
  bool differsUnmasked = true,
}) async {
  await _show(tester, build(0));
  final live = await _pixels(tester, masked: false);
  final first = await _pixels(tester, masked: true);
  expect(
    listEquals(live, await _pixels(tester, masked: false)),
    isTrue,
    reason: 'the capture changed the live screen',
  );
  _root.markNeedsPaint();
  await tester.pump();
  expect(tester.takeException(), isNull);
  expect(
    listEquals(live, await _pixels(tester, masked: false)),
    isTrue,
    reason: 'the capture broke a later repaint',
  );

  await _show(tester, build(1));
  final second = await _pixels(tester, masked: true);
  if (differsUnmasked) {
    expect(
      listEquals(live, await _pixels(tester, masked: false)),
      isFalse,
      reason: 'the screens do not differ, so the comparison proves nothing',
    );
  }
  expect(
    _indexOfColor(first, const Color(0xFF9AA0A6)),
    isNot(-1),
    reason: 'no mask drawn',
  );
  expect(listEquals(first, second), isTrue, reason: 'the secret leaked');
}

Path _triangle(Rect rect, int secret) => Path()
  ..moveTo(rect.left, rect.bottom)
  ..lineTo(rect.left + rect.width * (secret == 0 ? .2 : .8), rect.top)
  ..lineTo(rect.right, rect.bottom)
  ..close();

final class _LinesPainter extends CustomPainter {
  _LinesPainter(this.secret);

  final int secret;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset.zero, Offset(size.width, size.height), paint);
    for (var i = 1; i < 9; i++) {
      canvas.drawLine(
        Offset(i * 5, secret == 0 ? 3 : 20),
        Offset(i * 7, 30),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_LinesPainter oldDelegate) => true;
}

final class _PathPainter extends CustomPainter {
  _PathPainter(this.secret);

  final int secret;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    _triangle(Offset.zero & size, secret),
    Paint()..color = Colors.red,
  );

  @override
  bool shouldRepaint(_PathPainter oldDelegate) => true;
}

final class _PathClipPainter extends CustomPainter {
  _PathClipPainter(this.secret);

  final int secret;

  @override
  void paint(Canvas canvas, Size size) => canvas
    ..save()
    ..clipPath(_triangle(Offset.zero & size, secret))
    ..drawRect(Offset.zero & size, Paint()..color = Colors.red)
    ..restore();

  @override
  bool shouldRepaint(_PathClipPainter oldDelegate) => true;
}

final class _ThreeClipsPainter extends CustomPainter {
  _ThreeClipsPainter(this.secret);

  final int secret;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    for (var i = 1; i <= 3; i++) {
      canvas.clipRect(
        Rect.fromLTWH(0, 0, size.width - i * (secret == 0 ? 2 : 12), 40),
      );
    }
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = Colors.red)
      ..restore();
  }

  @override
  bool shouldRepaint(_ThreeClipsPainter oldDelegate) => true;
}

final class _DifferenceClipPainter extends CustomPainter {
  _DifferenceClipPainter(this.secret);

  final int secret;

  @override
  void paint(Canvas canvas, Size size) => canvas
    ..save()
    ..clipRect(
      Rect.fromLTWH(secret == 0 ? 10 : 50, 10, 20, 20),
      clipOp: ui.ClipOp.difference,
    )
    ..drawRect(Offset.zero & size, Paint()..color = Colors.red)
    ..restore();

  @override
  bool shouldRepaint(_DifferenceClipPainter oldDelegate) => true;
}

final class _ShaderPainter extends CustomPainter {
  _ShaderPainter(this.image);

  final ui.Image image;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(
    Offset.zero & size,
    Paint()
      ..shader = ImageShader(
        image,
        TileMode.clamp,
        TileMode.clamp,
        Matrix4.identity().storage,
      ),
  );

  @override
  bool shouldRepaint(_ShaderPainter oldDelegate) => true;
}

final class _Bars extends LeafRenderObjectWidget {
  const _Bars(this.secret);

  final int secret;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderBars(secret);
}

final class _RenderBars extends RenderBox {
  _RenderBars(this.secret);

  final int secret;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(const Size(80, 40));

  @override
  void paint(PaintingContext context, Offset offset) {
    context.canvas.drawRect(offset & size, Paint()..color = Colors.red);
    for (var i = 0; i < 5; i++) {
      context.canvas.drawRect(
        (offset + Offset(i * 10, 0)) & Size(5, (secret == 0 ? i : 5 - i) * 6),
        Paint(),
      );
    }
  }
}

final class _Vector extends LeafRenderObjectWidget {
  const _Vector(this.secret);

  final int secret;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderVector(secret);
}

final class _RenderVector extends RenderBox {
  _RenderVector(this.secret);

  final int secret;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(const Size(40, 40));

  @override
  void paint(PaintingContext context, Offset offset) {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      Rect.fromLTWH(0, 0, secret == 0 ? 10 : 30, 40),
      Paint()..color = Colors.red,
    );
    final picture = recorder.endRecording();
    context.canvas
      ..save()
      ..translate(offset.dx, offset.dy)
      ..drawPicture(picture)
      ..restore();
    picture.dispose();
  }
}

final class _ClippedBars extends SingleChildRenderObjectWidget {
  const _ClippedBars(this.secret)
    : super(
        child: const ColoredBox(
          color: Colors.red,
          child: SizedBox(width: 90, height: 40),
        ),
      );

  final int secret;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderClippedBars(secret);
}

final class _RenderClippedBars extends RenderProxyBox {
  _RenderClippedBars(this.secret);

  final int secret;

  @override
  void paint(PaintingContext context, Offset offset) {
    for (var i = 0; i < 5; i++) {
      context.pushClipRect(
        needsCompositing,
        offset,
        Rect.fromLTWH(i * 10, 0, 5, (secret == 0 ? i + 1 : 5 - i) * 6),
        super.paint,
      );
    }
  }
}

final class _SecretTogglePainter extends ToggleablePainter {
  _SecretTogglePainter(this.secret);

  final int secret;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 5; i++) {
      canvas.drawRect(
        Rect.fromLTWH(i * 10, 0, 5, (secret == 0 ? i + 1 : 5 - i) * 6),
        Paint()..color = Colors.red,
      );
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => true;
}

typedef _InkPaint = void Function(Canvas canvas, Rect rect, int secret);

void _inkRects(Canvas canvas, Rect rect, int secret) {
  for (var i = 0; i < 5; i++) {
    canvas.drawRect(
      (rect.topLeft + Offset(i * 10, 0)) &
          Size(5, (secret == 0 ? i + 1 : 5 - i) * 6),
      Paint()..color = Colors.red,
    );
  }
}

void _inkRoundedRects(Canvas canvas, Rect rect, int secret) {
  for (var i = 0; i < 5; i++) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (rect.topLeft + Offset(i * 10, 0)) &
            Size(5, (secret == 0 ? i + 1 : 5 - i) * 6),
        const Radius.circular(2),
      ),
      Paint()..color = Colors.red,
    );
  }
}

void _inkCircles(Canvas canvas, Rect rect, int secret) {
  for (var i = 0; i < 5; i++) {
    canvas.drawCircle(
      rect.topLeft + Offset(i * 10 + 3, (secret == 0 ? i : 4 - i) * 6 + 3),
      3,
      Paint()..color = Colors.red,
    );
  }
}

void _inkClips(Canvas canvas, Rect rect, int secret) {
  canvas.save();
  for (var i = 1; i <= 3; i++) {
    canvas.clipRect(
      Rect.fromLTWH(
        rect.left,
        rect.top,
        rect.width - i * (secret == 0 ? 2 : 12),
        rect.height,
      ),
    );
  }
  canvas
    ..drawRect(rect, Paint()..color = Colors.red)
    ..restore();
}

final class _SecretDecoration extends Decoration {
  const _SecretDecoration(this.secret, this.paint);

  final int secret;
  final _InkPaint paint;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _SecretBoxPainter(this);
}

final class _SecretBoxPainter extends BoxPainter {
  _SecretBoxPainter(this.decoration);

  final _SecretDecoration decoration;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) =>
      decoration.paint(canvas, offset & configuration.size!, decoration.secret);
}

Widget _ink(int secret, _InkPaint paint) => Ink(
  decoration: _SecretDecoration(secret, paint),
  child: const SizedBox(width: 90, height: 40),
);

final class _SecretShape extends ShapeBorder {
  const _SecretShape(this.secret);

  final int secret;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _triangle(rect, secret);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      _triangle(rect, secret);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => this;
}

final class _SecretBoxBorder extends Border {
  const _SecretBoxBorder(this.secret);

  final int secret;

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    TextDirection? textDirection,
    BoxShape shape = BoxShape.rectangle,
    BorderRadius? borderRadius,
  }) => canvas.drawPath(_triangle(rect, secret), Paint()..color = Colors.red);
}

final class _SecretClipper extends CustomClipper<Path> {
  const _SecretClipper(this.secret);

  final int secret;

  @override
  Path getClip(Size size) => _triangle(Offset.zero & size, secret);

  @override
  bool shouldReclip(_SecretClipper oldClipper) => true;
}

final class _MemoryImage extends ImageProvider<_MemoryImage> {
  _MemoryImage(this.image);

  final ui.Image image;

  @override
  Future<_MemoryImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _MemoryImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(
    SynchronousFuture(ImageInfo(image: image.clone())),
  );
}

final class _FakePlatformViewController extends PlatformViewController {
  _FakePlatformViewController(this.viewId);

  @override
  final int viewId;

  @override
  Future<void> clearFocus() async {}

  @override
  Future<void> dispatchPointerEvent(PointerEvent event) async {}

  @override
  Future<void> dispose() async {}
}

Widget _platformView(int secret) => SizedBox(
  width: 40,
  height: 40,
  child: PlatformViewSurface(
    controller: _FakePlatformViewController(secret),
    hitTestBehavior: PlatformViewHitTestBehavior.opaque,
    gestureRecognizers: const {},
  ),
);

Widget _texture(int secret) =>
    SizedBox(width: 40, height: 40, child: Texture(textureId: secret));

Widget _field(int secret, {bool obscured = false}) => SizedBox(
  width: 200,
  child: TextField(
    obscureText: obscured,
    controller: TextEditingController(
      text: secret == 0 ? 'secret' : 'hidden-longer',
    ),
    decoration: const InputDecoration(
      border: OutlineInputBorder(),
      labelText: 'L',
    ),
  ),
);

Widget _painted(CustomPainter painter) =>
    CustomPaint(size: const Size(90, 40), painter: painter);

Widget _box(Decoration decoration) => DecoratedBox(
  decoration: decoration,
  child: const SizedBox(width: 90, height: 40),
);

final Map<String, Widget Function(int secret)> _cases = {
  'text': _text,
  'rich text': (secret) => SizedBox(
    width: 200,
    child: Text.rich(
      TextSpan(
        text: _name(secret),
        children: [
          const WidgetSpan(child: Icon(Icons.abc)),
          TextSpan(text: _name(secret)),
        ],
      ),
    ),
  ),
  'text field': _field,
  'obscured text field': (secret) => _field(secret, obscured: true),
  'image': (secret) => RawImage(image: _image(secret), width: 40, height: 40),
  'decoration image': (secret) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      image: DecorationImage(image: _MemoryImage(_image(secret))),
    ),
  ),
  'circle avatar': (secret) =>
      CircleAvatar(backgroundImage: _MemoryImage(_image(secret))),
  'image shader': (secret) => _painted(_ShaderPainter(_image(secret))),
  'custom painter': (secret) => _painted(_LinesPainter(secret)),
  'custom painter path': (secret) => _painted(_PathPainter(secret)),
  'foreground painter': (secret) => CustomPaint(
    foregroundPainter: _PathPainter(secret),
    child: const SizedBox(width: 90, height: 40),
  ),
  'custom render object': _Bars.new,
  'vector picture': _Vector.new,
  'opacity, transform and clip': (secret) => Opacity(
    opacity: .5,
    child: Transform.rotate(
      angle: .3,
      child: ClipOval(child: RepaintBoundary(child: _text(secret))),
    ),
  ),
  'shader mask': (secret) => ShaderMask(
    shaderCallback: (rect) => const LinearGradient(
      colors: [Colors.red, Colors.blue],
    ).createShader(rect),
    child: _text(secret),
  ),
  'list': (secret) => SizedBox(
    height: 200,
    width: 300,
    child: ListView(
      children: [
        for (var i = 0; i < 9; i++)
          ListTile(
            leading: const Icon(Icons.person),
            title: SizedBox(
              width: double.infinity,
              child: Text(secret == 0 ? 'Alice $i' : 'Bobby $i'),
            ),
            trailing: Switch(value: true, onChanged: (_) {}),
          ),
      ],
    ),
  ),
  'painter clipping to a path': (secret) => _painted(_PathClipPainter(secret)),
  'painter with a third clip': (secret) => _painted(_ThreeClipsPainter(secret)),
  'painter with a difference clip': (secret) =>
      _painted(_DifferenceClipPainter(secret)),
  'custom shape decoration': (secret) =>
      _box(ShapeDecoration(color: Colors.red, shape: _SecretShape(secret))),
  'custom box border': (secret) =>
      _box(BoxDecoration(border: _SecretBoxBorder(secret))),
  'ink with a custom shape': (secret) => Ink(
    decoration: ShapeDecoration(color: Colors.red, shape: _SecretShape(secret)),
    child: const SizedBox(width: 90, height: 40),
  ),
  'ink with a custom box border': (secret) => Ink(
    decoration: BoxDecoration(border: _SecretBoxBorder(secret)),
    child: const SizedBox(width: 90, height: 40),
  ),
  'ink drawing several rects': (secret) => _ink(secret, _inkRects),
  'ink drawing several rounded rects': (secret) =>
      _ink(secret, _inkRoundedRects),
  'ink drawing several circles': (secret) => _ink(secret, _inkCircles),
  'ink clipping many times': (secret) => _ink(secret, _inkClips),
  'render object clipping its child many times': _ClippedBars.new,
  'toggle painter subclass': (secret) => _painted(_SecretTogglePainter(secret)),
  'physical shape with a custom border': (secret) => PhysicalShape(
    clipper: ShapeBorderClipper(shape: _SecretShape(secret)),
    color: Colors.red,
    child: const SizedBox(width: 90, height: 40),
  ),
  'custom path clipper': (secret) => ClipPath(
    clipper: _SecretClipper(secret),
    child: const ColoredBox(
      color: Colors.red,
      child: SizedBox(width: 90, height: 40),
    ),
  ),
  'shape border clipper with a custom border': (secret) => ClipPath(
    clipper: ShapeBorderClipper(shape: _SecretShape(secret)),
    child: const ColoredBox(
      color: Colors.red,
      child: SizedBox(width: 90, height: 40),
    ),
  ),
  'text field inside a shown region': (secret) =>
      ISpectMask(masked: false, child: _field(secret)),
  'mask inside a shown region': (secret) => ISpectMask(
    masked: false,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('static'),
        ISpectMask(child: _text(secret)),
      ],
    ),
  ),
  'shown region inside a mask': (secret) =>
      ISpectMask(child: ISpectMask(masked: false, child: _text(secret))),
};

final Map<String, Widget Function(int secret)> _undrawableCases = {
  'texture': _texture,
  'platform view': _platformView,
  'texture inside a shown region': (secret) =>
      ISpectMask(masked: false, child: _texture(secret)),
  'platform view inside a shown region': (secret) =>
      ISpectMask(masked: false, child: _platformView(secret)),
};

Future<void> _expectBlocked(
  WidgetTester tester,
  Widget child,
  Finder target,
) async {
  await _show(tester, child);
  final rect = tester.getRect(target).deflate(1);
  final width = _root.size.width.ceil();
  final pixels = await _pixels(tester, masked: true);
  final gray = const Color(0xFF9AA0A6).toARGB32();
  final colors = <int>{
    for (var y = rect.top.ceil(); y < rect.bottom.floor(); y++)
      for (var x = rect.left.ceil(); x < rect.right.floor(); x++)
        ByteData.sublistView(pixels).getUint32((y * width + x) * 4),
  };

  expect(colors, {(gray << 8 | gray >>> 24) & 0xFFFFFFFF});
}

void main() {
  group('masked capture', skip: !kISpectEnabled, () {
    setUpAll(() async {
      _greenImage = await _solidImage(Colors.green);
      _purpleImage = await _solidImage(Colors.purple);
      await _loadFont('MaterialIcons', 'MaterialIcons-Regular.otf');
      await _loadFont('Roboto', 'Roboto-Regular.ttf');
    });

    tearDownAll(() {
      _greenImage.dispose();
      _purpleImage.dispose();
    });

    for (final MapEntry(key: label, value: build) in _cases.entries) {
      testWidgets('hides the secret: $label', (tester) async {
        await _expectMasked(tester, build);
      });
    }

    for (final MapEntry(key: label, value: build) in _undrawableCases.entries) {
      testWidgets('blocks: $label', (tester) async {
        await _expectMasked(tester, build, differsUnmasked: false);
      });
    }

    for (final MapEntry(key: label, value: build) in _undrawableCases.entries) {
      testWidgets('covers the whole area: $label', (tester) async {
        await _expectBlocked(
          tester,
          build(0),
          find.byType(
            label.startsWith('texture') ? Texture : PlatformViewSurface,
          ),
        );
      });
    }

    testWidgets('covers the whole area of a masked region', (tester) async {
      await _expectBlocked(
        tester,
        ISpectMask(child: _text(0)),
        find.byType(ISpectMask),
      );
    });

    testWidgets('shows static text inside a shown region', (tester) async {
      await _show(tester, ISpectMask(masked: false, child: _text(0)));
      final first = await _pixels(tester, masked: true);
      await _show(tester, ISpectMask(masked: false, child: _text(1)));
      final second = await _pixels(tester, masked: true);

      expect(listEquals(first, second), isFalse);
    });

    testWidgets('puts a follower where the live one is', (tester) async {
      const red = Color(0xFFFF0000);
      const blue = Color(0xFF0000FF);
      final link = LayerLink();
      final controller = OverlayPortalController();
      await _show(
        tester,
        CompositedTransformTarget(
          link: link,
          child: OverlayPortal(
            controller: controller,
            overlayChildBuilder: (_) => CompositedTransformFollower(
              link: link,
              offset: const Offset(0, 40),
              child: Align(
                alignment: Alignment.topLeft,
                child: Container(width: 60, height: 30, color: red),
              ),
            ),
            child: Container(width: 60, height: 30, color: blue),
          ),
        ),
      );
      controller.show();
      await tester.pumpAndSettle();

      final live = await _pixels(tester, masked: false);
      final masked = await _pixels(tester, masked: true);

      expect(_indexOfColor(live, red), isNot(-1));
      expect(_indexOfColor(masked, red), _indexOfColor(live, red));
      expect(_indexOfColor(masked, blue), _indexOfColor(live, blue));
    });
  });
}
