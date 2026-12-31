import 'package:flutter_test/flutter_test.dart';
import 'package:ispect_layout/ispect_layout.dart';
import 'package:material_ui/material_ui.dart';

const _russian = InspectorLabels(
  cancel: 'Отмена',
  selectColor: 'Выбрать',
  chooseColorHint: 'Выберите цвет на экране',
  selectFirst: 'Сначала выберите виджет',
  whiteText: 'Белый текст',
  themeColor: 'Цвет темы',
  copy: 'Скопировать',
);

Widget _app({
  InspectorLabels? labels,
  InspectorTheme? theme,
  ColorScheme hostScheme = const ColorScheme.light(),
  double textScale = 1,
}) => MaterialApp(
  theme: ThemeData(colorScheme: hostScheme),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: Inspector(labels: labels, theme: theme, child: child!),
  ),
  home: const Scaffold(body: SizedBox.expand()),
);

InspectorController _controller(WidgetTester tester) =>
    tester.state<InspectorState>(find.byType(Inspector)).controller;

Future<void> _pick(WidgetTester tester, Color color) async {
  final controller = _controller(tester)..setMode(InspectorMode.colorPicker);
  await tester.pump();
  controller.selectedColorStateNotifier.value = color;
  await tester.pump();
}

void main() {
  testWidgets('shows English texts when no labels are given', (tester) async {
    await tester.pumpWidget(_app());
    _controller(tester).setMode(InspectorMode.colorPicker);
    await tester.pump();

    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Choose a color on the screen'), findsOneWidget);
  });

  testWidgets('changes the texts of a mounted inspector', (tester) async {
    await tester.pumpWidget(_app());
    final controller = _controller(tester)..setMode(InspectorMode.colorPicker);
    await tester.pump();

    await tester.pumpWidget(_app(labels: _russian));
    await tester.pump();

    expect(_controller(tester), same(controller));
    expect(find.text('Отмена'), findsOneWidget);
    expect(find.text('Выберите цвет на экране'), findsOneWidget);
    expect(find.text('Cancel'), findsNothing);
  });

  testWidgets('shows messages in the inspector colors, not the host ones', (
    tester,
  ) async {
    const surface = Color(0xFF102030);
    await tester.pumpWidget(
      _app(
        labels: _russian,
        theme: const InspectorTheme(chromeSurfaceColor: surface),
      ),
    );
    _controller(tester).enterCompareMode();
    await tester.pump();

    expect(find.text('Сначала выберите виджет'), findsOneWidget);
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
      surface,
    );
  });

  testWidgets('names the host theme roles that hold the picked color', (
    tester,
  ) async {
    const brand = Color(0xFF123456);
    await tester.pumpWidget(
      _app(
        labels: _russian,
        hostScheme: const ColorScheme.light(primary: brand),
      ),
    );
    await _pick(tester, brand);
    await tester.tap(find.text('Выбрать'));
    await tester.pump();

    expect(find.textContaining('Цвет темы: primary'), findsOneWidget);
    expect(find.textContaining('Белый текст 12.'), findsOneWidget);
    expect(find.text('Скопировать'), findsOneWidget);
  });

  testWidgets('keeps the picker controls on a narrow screen with large text', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(labels: _russian, textScale: 2));

    _controller(tester).setMode(InspectorMode.colorPicker);
    await tester.pump();
    expect(tester.takeException(), isNull);

    await _pick(tester, const Color(0xFFF8F1FA));
    expect(tester.takeException(), isNull);

    const screen = Rect.fromLTWH(0, 0, 320, 640);
    for (final text in ['Отмена', 'Выбрать']) {
      final rect = tester.getRect(find.text(text));
      expect(screen.expandToInclude(rect), screen, reason: text);
    }
  });
}
