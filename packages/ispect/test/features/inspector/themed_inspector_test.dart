import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect_layout/ispect_layout.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUp(() {
    ISpect.initialize(
      ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false)),
      force: true,
    );
  });
  tearDown(ISpect.dispose);

  Widget app({
    ISpectThemeMode mode = ISpectThemeMode.dark,
    Locale locale = const Locale('en'),
    bool useHostColors = false,
    ISpectDynamicColor? primary,
    ISpectDynamicColor? card,
  }) => MaterialApp(
    locale: locale,
    theme: ThemeData(
      colorScheme: const ColorScheme.light(primary: Color(0xFF0A7D33)),
    ),
    localizationsDelegates: ISpectLocalization.localizationDelegates,
    supportedLocales: ISpectLocalization.supportedLocales,
    builder: (context, child) => ISpectBuilder.wrap(
      options: ISpectOptions(locale: locale),
      theme: ISpectTheme(
        themeMode: mode,
        useHostColors: useHostColors,
        primary: primary,
        card: card,
      ),
      child: child!,
    ),
    home: const Scaffold(body: SizedBox.expand()),
  );

  InspectorController controllerOf(WidgetTester tester) =>
      tester.state<InspectorState>(find.byType(Inspector)).controller;

  Brightness surfaceBrightness(WidgetTester tester) =>
      ThemeData.estimateBrightnessForColor(
        controllerOf(tester).theme.chromeSurfaceColor,
      );

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('follows the ISpect theme mode', (tester) async {
    await tester.pumpWidget(app());
    await tester.pump();
    expect(surfaceBrightness(tester), Brightness.dark);
    final controller = controllerOf(tester);

    await tester.pumpWidget(app(mode: ISpectThemeMode.light));
    await tester.pump();
    expect(surfaceBrightness(tester), Brightness.light);
    expect(controllerOf(tester), same(controller));

    await unmount(tester);
  });

  testWidgets('takes the host colors when ISpect does', (tester) async {
    await tester.pumpWidget(
      app(mode: ISpectThemeMode.light, useHostColors: true),
    );
    await tester.pump();

    expect(
      controllerOf(tester).theme.chromeAccentColor,
      const Color(0xFF0A7D33),
    );

    await unmount(tester);
  });

  for (final useHostColors in [false, true]) {
    testWidgets('takes the ISpectTheme colors, host colors: $useHostColors', (
      tester,
    ) async {
      const accent = Color(0xFFFFD54F);
      const surface = Color(0xFF203040);
      await tester.pumpWidget(
        app(
          useHostColors: useHostColors,
          primary: const ISpectDynamicColor(dark: accent, light: accent),
          card: const ISpectDynamicColor(dark: surface, light: surface),
        ),
      );
      await tester.pump();

      final theme = controllerOf(tester).theme;
      expect(theme.chromeAccentColor, accent);
      expect(theme.chromeOnAccentColor, Colors.black);
      expect(theme.chromeSurfaceColor, surface);

      await unmount(tester);
    });
  }

  testWidgets('speaks the language of ISpect', (tester) async {
    await tester.pumpWidget(app(locale: const Locale('ru')));
    await tester.pump();

    final labels = controllerOf(tester).labels;
    expect(labels.selectColor, 'Выбрать');
    expect(
      labels.selectFirst,
      'Сначала выберите виджет, затем нажмите «Сравнить».',
    );

    await unmount(tester);
  });
}
