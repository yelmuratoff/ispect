import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect_layout/src/widgets/color_picker/color_picker_snackbar.dart';
import 'package:ispect_layout/src/widgets/components/property_widgets.dart';
import 'package:material_ui/material_ui.dart';

Widget _withoutMessenger(Widget child) => WidgetsApp(
  color: const Color(0xFF000000),
  builder: (context, _) => Center(child: child),
);

List<String?> _recordClipboard() {
  final copied = <String?>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      copied.add((call.arguments as Map?)?['text'] as String?);
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return copied;
}

void main() {
  group('ColorHexChip', () {
    testWidgets('shows and copies the same hex the color picker reports', (
      tester,
    ) async {
      final copied = _recordClipboard();
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Center(child: ColorHexChip(Color(0xFFAABBCC)))),
        ),
      );

      expect(find.text('#AABBCC'), findsOneWidget);

      await tester.tap(find.byType(ColorHexChip));
      await tester.pump();

      expect(copied, ['#AABBCC']);
    });

    for (final (platform, height) in [
      (TargetPlatform.android, 48.0),
      (TargetPlatform.macOS, 32.0),
    ]) {
      testWidgets('is $height high on ${platform.name}', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: const Scaffold(
              body: Center(child: ColorHexChip(Color(0xFFAABBCC))),
            ),
          ),
        );

        expect(tester.getSize(find.byType(ColorHexChip)).height, height);
      });
    }

    testWidgets('copies without a ScaffoldMessenger in the tree', (
      tester,
    ) async {
      final copied = _recordClipboard();
      await tester.pumpWidget(
        _withoutMessenger(const ColorHexChip(Color(0x80AABBCC))),
      );

      await tester.tap(find.byType(ColorHexChip));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(copied, ['#80AABBCC']);
    });
  });

  group('PropSection with a color', () {
    const colorChip = ColorHexChip(Color(0xFFAABBCC));

    Future<void> pumpSection(WidgetTester tester, Widget value) =>
        tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: Scaffold(
              body: PropSection(
                props: [
                  (icon: Icons.palette, subtitle: 'color', child: value),
                  (
                    icon: Icons.format_size,
                    subtitle: 'size',
                    child: const Text('14'),
                  ),
                ],
              ),
            ),
          ),
        );

    Finder chip(String subtitle) =>
        find.ancestor(of: find.text(subtitle), matching: find.byType(PropChip));

    for (final (name, value) in [
      ('color', colorChip),
      (
        'border side',
        const BorderSideValue(color: Color(0xFFAABBCC), width: '2'),
      ),
    ]) {
      testWidgets('keeps a $name chip level with its neighbour', (
        tester,
      ) async {
        await pumpSection(tester, value);

        expect(
          tester.getSize(chip('color')).height,
          tester.getSize(chip('size')).height,
        );
        expect(
          tester.getTopLeft(find.text('color')).dy,
          tester.getTopLeft(find.text('size')).dy,
        );
      });

      testWidgets('copies the $name from its caption and icon', (tester) async {
        final copied = _recordClipboard();
        await pumpSection(tester, value);

        await tester.tap(find.text('color'));
        await tester.tap(find.byIcon(Icons.palette));

        expect(copied, ['#AABBCC', '#AABBCC']);
      });
    }

    testWidgets('exposes the whole chip as a named copy button', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpSection(tester, colorChip);

      final button = find.semantics.byLabel('Copy #AABBCC');
      expect(
        button,
        isSemantics(isButton: true, hasTapAction: true, value: 'color'),
      );
      expect(button.evaluate().single.rect.height, greaterThanOrEqualTo(48));
      semantics.dispose();
    });
  });

  group('showColorPickerResultSnackbar', () {
    testWidgets('is a no-op without a ScaffoldMessenger in the tree', (
      tester,
    ) async {
      const anchorKey = ValueKey('anchor');
      await tester.pumpWidget(
        _withoutMessenger(const SizedBox(key: anchorKey)),
      );

      showColorPickerResultSnackbar(
        context: tester.element(find.byKey(anchorKey)),
        color: const Color(0xFFAABBCC),
        hostScheme: const ColorScheme.light(),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.byType(SnackBar), findsNothing);
    });
  });
}
