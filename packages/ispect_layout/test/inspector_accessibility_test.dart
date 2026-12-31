import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect_layout/ispect_layout.dart';
import 'package:ispect_layout/src/widgets/zoomable_color_picker/zoomable_color_picker.dart';
import 'package:material_ui/material_ui.dart';

const _color = Color(0xFF123456);

Widget _app({
  TextDirection textDirection = TextDirection.ltr,
  double textScale = 1,
}) => MaterialApp(
  builder: (context, child) => Directionality(
    textDirection: textDirection,
    child: MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: Inspector(child: child!),
    ),
  ),
  home: const Scaffold(
    body: Center(
      child: Padding(
        padding: EdgeInsets.fromLTRB(11, 12, 13, 14),
        child: Text('Info'),
      ),
    ),
  ),
);

InspectorController _controller(WidgetTester tester) =>
    tester.state<InspectorState>(find.byType(Inspector)).controller;

Future<void> _inspect(WidgetTester tester) async {
  _controller(tester).setMode(InspectorMode.inspector);
  await tester.pump();
  await tester.tapAt(tester.getCenter(find.text('Info')));
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _expandDetails(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _pick(WidgetTester tester) async {
  final controller = _controller(tester)..setMode(InspectorMode.colorPicker);
  await tester.pump();
  controller.selectedColorStateNotifier.value = _color;
  await tester.pump();
}

String _sizeOfInfo(WidgetTester tester) {
  final size = tester.getSize(find.text('Info').first);
  return '${size.width.toStringAsFixed(2)} × '
      '${size.height.toStringAsFixed(2)}';
}

TextDirection _directionOf(WidgetTester tester, Finder finder) =>
    tester.renderObject<RenderParagraph>(finder).textDirection;

Finder _pathChip(String name) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) =>
        widget is SingleChildScrollView &&
        widget.scrollDirection == Axis.horizontal,
  ),
  matching: find.text(name),
);

void main() {
  group('screen reader', () {
    testWidgets('does not announce the size label drawn on the canvas', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_app());
      await _inspect(tester);

      expect(find.semantics.byLabel(_sizeOfInfo(tester)), findsNothing);
      semantics.dispose();
    });

    testWidgets('does not announce the hex drawn next to the loupe', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final image = (await tester.runAsync(
        () => createTestImage(width: 8, height: 8),
      ))!;
      addTearDown(image.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: ZoomableColorPickerOverlay(
              image: image,
              imageOffset: Offset.zero,
              overlaySize: 128,
              zoomScale: 4,
              pixelRatio: 1,
              color: _color,
            ),
          ),
        ),
      );

      expect(find.text('#123456'), findsOneWidget);
      expect(find.semantics.byLabel(RegExp('#123456|4×')), findsNothing);
      await tester.pumpAndSettle(const Duration(seconds: 2));
      semantics.dispose();
    });

    testWidgets('gives the loupe scale a node of its own', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_app());
      _controller(tester).setMode(InspectorMode.zoom);
      await tester.pump();

      final node = tester.getSemantics(find.text('4×'));

      expect(node.label, '4×');
      expect(node.rect.width, lessThan(100));
      semantics.dispose();
    });

    testWidgets('names path chips as buttons and marks the selected one', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_app());
      await _inspect(tester);

      expect(
        tester.getSemantics(_pathChip('Paragraph')),
        isSemantics(label: 'Paragraph', isButton: true, isSelected: true),
      );
      expect(
        tester.getSemantics(_pathChip('Padding')),
        isSemantics(
          label: 'Padding',
          isButton: true,
          isSelected: false,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('reads a property value together with its caption', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_app());
      await _inspect(tester);
      await _expandDetails(tester);

      expect(
        tester.getSemantics(find.text('size')).label,
        '${_sizeOfInfo(tester)}\nsize',
      );
      expect(tester.getSemantics(find.text('text')).label, '"Info"\ntext');
      semantics.dispose();
    });
  });

  group('Esc', () {
    for (final (mode, next) in [
      (InspectorMode.inspector, InspectorMode.none),
      (InspectorMode.compareSelect, InspectorMode.inspector),
      (InspectorMode.colorPicker, InspectorMode.none),
      (InspectorMode.zoom, InspectorMode.none),
    ]) {
      testWidgets('leaves ${mode.name} for ${next.name}', (tester) async {
        await tester.pumpWidget(_app());
        await _inspect(tester);
        final controller = _controller(tester)..setMode(mode);
        await tester.pump();

        final handled = await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();

        expect(handled, isTrue);
        expect(controller.modeNotifier.value, next);
      });
    }

    testWidgets('stays with the app when no mode is active', (tester) async {
      var presses = 0;
      await tester.pumpWidget(
        CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () => presses++,
          },
          child: _app(),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);

      expect(presses, 1);
    });
  });

  group('right-to-left app', () {
    testWidgets('keeps sizes and padding sides left-to-right', (tester) async {
      await tester.pumpWidget(_app(textDirection: TextDirection.rtl));
      await _inspect(tester);
      await _expandDetails(tester);

      final sizes = find.text(_sizeOfInfo(tester));
      expect(sizes, findsNWidgets(3));
      for (var i = 0; i < 3; i++) {
        expect(_directionOf(tester, sizes.at(i)), TextDirection.ltr);
      }
      expect(
        _directionOf(tester, find.textContaining(RegExp(r'^#[0-9a-f]+$'))),
        TextDirection.ltr,
      );
      expect(
        tester.getTopLeft(find.text('L')).dx,
        lessThan(tester.getTopLeft(find.text('R')).dx),
      );
    });

    testWidgets('keeps the picked hex and loupe scale left-to-right', (
      tester,
    ) async {
      await tester.pumpWidget(_app(textDirection: TextDirection.rtl));
      await _pick(tester);

      expect(_directionOf(tester, find.text('#123456')), TextDirection.ltr);
      expect(_directionOf(tester, find.text('4×')), TextDirection.ltr);

      await tester.tap(find.bySemanticsIdentifier('ispect-inspector-select'));
      await tester.pumpAndSettle();
      expect(
        _directionOf(
          tester,
          find.descendant(
            of: find.byType(SnackBar),
            matching: find.text('#123456'),
          ),
        ),
        TextDirection.ltr,
      );
    });

    testWidgets('isolates the hex inside the copied message', (tester) async {
      await tester.pumpWidget(_app(textDirection: TextDirection.rtl));
      await _pick(tester);

      await tester.tap(
        find.bySemanticsIdentifier('ispect-inspector-copy-color'),
      );
      await tester.pumpAndSettle();

      expect(find.text('Copied: \u2066#123456\u2069'), findsOneWidget);
    });
  });

  for (final (screen, textScale) in [
    (const Size(400, 800), 1.0),
    (const Size(320, 640), 2.0),
  ]) {
    testWidgets('shows the copied message above the bar at $screen', (
      tester,
    ) async {
      tester.view
        ..physicalSize = screen
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(textScale: textScale));
      await _pick(tester);

      await tester.tap(
        find.bySemanticsIdentifier('ispect-inspector-copy-color'),
      );
      await tester.pumpAndSettle();

      final message = tester.getRect(
        find
            .descendant(
              of: find.byType(SnackBar),
              matching: find.byType(Material),
            )
            .first,
      );
      final topControl = tester.getRect(
        find.bySemanticsIdentifier('ispect-inspector-zoom-out'),
      );
      expect(message.bottom, lessThanOrEqualTo(topControl.top - 8));
    });
  }
}
