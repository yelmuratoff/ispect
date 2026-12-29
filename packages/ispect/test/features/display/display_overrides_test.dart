import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoColors, CupertinoDynamicColor, CupertinoTheme;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/display/display_overrides_host.dart';
import 'package:ispect/src/features/display/display_overrides_screen.dart';
import 'package:ispect/src/features/tools/controllers/app_tools.dart';
import 'package:ispect/src/features/tools/presentation/screens/tools_screen.dart';
import 'package:material_ui/material_ui.dart';

typedef _Overrides = ({
  double? textScale,
  Brightness? brightness,
  TextDirection? direction,
  bool? bold,
  bool? reduceMotion,
});

_Overrides _only({
  double? textScale,
  Brightness? brightness,
  TextDirection? direction,
  bool? bold,
  bool? reduceMotion,
}) => (
  textScale: textScale,
  brightness: brightness,
  direction: direction,
  bold: bold,
  reduceMotion: reduceMotion,
);

void main() {
  final l10n = ISpectGeneratedLocalizationEn();
  late int inits;
  late int disposals;

  setUp(() {
    inits = 0;
    disposals = 0;
    ISpect.initialize(
      ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false)),
    );
  });
  tearDown(ISpect.dispose);

  Widget probeWidget() =>
      _Probe(onInit: () => inits++, onDispose: () => disposals++);

  Widget wrap(Widget? child, {ISpectOptions? options}) => ISpectBuilder.wrap(
    options: options ?? const ISpectOptions(displayOverrides: true),
    child: child!,
  );

  Widget app({
    bool withDark = true,
    ThemeMode mode = ThemeMode.light,
    TransitionBuilder? builder,
  }) => MaterialApp(
    localizationsDelegates: ISpectLocalization.localizationDelegates,
    themeMode: mode,
    theme: ThemeData(extensions: const [_Brand('light')]),
    darkTheme: withDark
        ? ThemeData(
            brightness: Brightness.dark,
            extensions: const [_Brand('dark')],
          )
        : null,
    builder: builder ?? (_, child) => wrap(child),
    home: probeWidget(),
  );

  _ProbeState probe(WidgetTester tester) =>
      tester.state<_ProbeState>(find.byType(_Probe, skipOffstage: false));

  AppTools tools(WidgetTester tester) =>
      ISpect.read(probe(tester).context).tools;

  void apply(WidgetTester tester, _Overrides next) {
    tools(tester).display
      ..textScale = next.textScale
      ..brightness = next.brightness
      ..direction = next.direction
      ..boldText = next.bold
      ..reduceMotion = next.reduceMotion;
  }

  Widget hostChild(WidgetTester tester) {
    late Widget child;
    tester
        .element(find.byType(DisplayOverridesHost))
        .visitChildren(
          (element) => element.visitChildren((inner) => child = inner.widget),
        );
    return child;
  }

  List<String> changeLog() => [
    for (final log in ISpect.logger.history)
      if (log.key == ISpectLogType.appChange.key) log.message!,
  ];

  Finder identified(String identifier) => find.byWidgetPredicate(
    (widget) =>
        widget is Semantics && widget.properties.identifier == identifier,
  );

  testWidgets('MediaQuery alone leaves the Material theme light', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        mode: ThemeMode.system,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(platformBrightness: Brightness.dark),
          child: child!,
        ),
      ),
    );

    expect(probe(tester).platform, Brightness.dark);
    expect(probe(tester).theme, Brightness.light);
  });

  testWidgets('theme from MaterialApp turns dark with extensions', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    final before = probe(tester).cupertinoLabel;

    apply(tester, _only(brightness: Brightness.dark));
    await tester.pumpAndSettle();
    expect(probe(tester).theme, Brightness.dark);
    expect(probe(tester).brand, 'dark');
    expect(probe(tester).cupertinoLabel.toARGB32(), isNot(before.toARGB32()));

    apply(tester, _only());
    await tester.pumpAndSettle();
    expect(probe(tester).theme, Brightness.light);
    expect(probe(tester).brand, 'light');
    expect(probe(tester).cupertinoLabel.toARGB32(), before.toARGB32());
  });

  testWidgets('without a dark theme the Material theme stays light', (
    tester,
  ) async {
    await tester.pumpWidget(app(withDark: false));

    apply(tester, _only(brightness: Brightness.dark));
    await tester.pumpAndSettle();

    expect(probe(tester).theme, Brightness.light);
  });

  testWidgets('every override applies and state survives each switch', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.enterText(find.byKey(const ValueKey('field')), 'typed');
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    final state = probe(tester)..animation.forward();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    double offset() => tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          ),
        )
        .position
        .pixels;
    final scrolled = offset();
    expect(scrolled, greaterThan(0));

    var progress = state.animation.value;
    for (final next in <_Overrides>[
      _only(textScale: 2),
      _only(textScale: 2, brightness: Brightness.dark),
      _only(brightness: Brightness.dark, direction: TextDirection.rtl),
      _only(bold: true, reduceMotion: true),
      _only(),
    ]) {
      apply(tester, next);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final current = probe(tester);
      expect(identical(current, state), isTrue, reason: '$next');
      expect(current.scale, next.textScale ?? 1);
      expect(current.direction, next.direction ?? TextDirection.ltr);
      expect(current.bold, next.bold ?? false);
      expect(current.reduce, next.reduceMotion ?? false);
      expect(find.text('typed'), findsOneWidget);
      final field = tester.state<EditableTextState>(find.byType(EditableText));
      expect(field.widget.focusNode.hasFocus, isTrue, reason: '$next');
      expect(offset(), scrolled, reason: '$next');
      expect(current.animation.value, greaterThan(progress));
      progress = current.animation.value;
      expect(tester.takeException(), isNull);
    }
    expect(inits, 1);
    expect(disposals, 0);
  });

  testWidgets('an open dialog survives and a new one follows', (tester) async {
    await tester.pumpWidget(app());
    final context = probe(tester).context;
    late Brightness dialogTheme;
    late double dialogScale;
    Future<void> open(String text) async {
      unawaited(
        showDialog<void>(
          context: context,
          builder: (_) => Builder(
            builder: (context) {
              dialogTheme = Theme.of(context).brightness;
              dialogScale = MediaQuery.textScalerOf(context).scale(1);
              return AlertDialog(content: Text(text));
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await open('first');
    apply(tester, _only(brightness: Brightness.dark, textScale: 1.5));
    await tester.pumpAndSettle();
    expect(find.text('first'), findsOneWidget);
    Navigator.of(context, rootNavigator: true).pop();
    await tester.pumpAndSettle();

    await open('second');
    expect(dialogTheme, Brightness.dark);
    expect(dialogScale, 1.5);
    apply(tester, _only());
    await tester.pumpAndSettle();
    expect(find.text('second'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a pushed route can still pop after a switch', (tester) async {
    await tester.pumpWidget(app());
    final navigator = Navigator.of(probe(tester).context);
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('detail')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    apply(tester, _only(direction: TextDirection.rtl));
    await tester.pumpAndSettle();
    expect(find.text('detail'), findsOneWidget);
    navigator.pop();
    await tester.pumpAndSettle();

    expect(find.text('row 0'), findsOneWidget);
    expect(inits, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keyboard insets still reach the host', (tester) async {
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app());

    apply(tester, _only(textScale: 2));
    await tester.pump();
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    await tester.pump();

    expect(probe(tester).keyboard, greaterThan(0));
  });

  testWidgets('the ISpect panel keeps its own theme and scale', (tester) async {
    late Brightness panelTheme;
    late double panelScale;
    await tester.pumpWidget(
      app(
        builder: (_, child) => wrap(
          child,
          options: ISpectOptions(
            displayOverrides: true,
            panelBuilder: (context, data) {
              panelTheme = Theme.of(context).brightness;
              panelScale = MediaQuery.textScalerOf(context).scale(1);
              return data.child!;
            },
          ),
        ),
      ),
    );

    apply(tester, _only(brightness: Brightness.dark, textScale: 3));
    await tester.pumpAndSettle();

    expect(probe(tester).theme, Brightness.dark);
    expect(panelTheme, Brightness.light);
    expect(panelScale, 1);
  });

  testWidgets('reduced motion does not shorten an AnimationController', (
    tester,
  ) async {
    await tester.pumpWidget(app());

    apply(tester, _only(reduceMotion: true));
    await tester.pump();
    probe(tester).animation.forward();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(probe(tester).animation.value, lessThan(1));
  });

  testWidgets('MaterialApp.router keeps its page', (tester) async {
    await tester.pumpWidget(
      MaterialApp.router(
        localizationsDelegates: ISpectLocalization.localizationDelegates,
        darkTheme: ThemeData(brightness: Brightness.dark),
        themeMode: ThemeMode.light,
        routerDelegate: _Delegate(probeWidget()),
        builder: (_, child) => wrap(child),
      ),
    );
    await tester.pumpAndSettle();

    apply(tester, _only(brightness: Brightness.dark));
    await tester.pumpAndSettle();

    expect(probe(tester).theme, Brightness.dark);
    expect(inits, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('adds no wrapper with nothing overridden', (tester) async {
    await tester.pumpWidget(app());
    expect(hostChild(tester), isA<RepaintBoundary>());

    apply(tester, _only(textScale: 2));
    await tester.pump();
    expect(hostChild(tester), isA<MediaQuery>());

    apply(tester, _only());
    await tester.pump();
    expect(hostChild(tester), isA<RepaintBoundary>());
    expect(inits, 1);
  });

  testWidgets('adds no wrapper with the option off', (tester) async {
    await tester.pumpWidget(
      app(builder: (_, child) => wrap(child, options: const ISpectOptions())),
    );

    expect(hostChild(tester), isA<RepaintBoundary>());
    expect(tools(tester).isConfigured, isFalse);
  });

  testWidgets('turning the option off drops every override', (tester) async {
    final enabled = ValueNotifier(true);
    addTearDown(enabled.dispose);
    await tester.pumpWidget(
      app(
        builder: (_, child) => ValueListenableBuilder(
          valueListenable: enabled,
          builder: (_, value, __) =>
              wrap(child, options: ISpectOptions(displayOverrides: value)),
        ),
      ),
    );
    apply(tester, _only(textScale: 2, bold: true));
    await tester.pump();

    enabled.value = false;
    await tester.pumpAndSettle();

    expect(tools(tester).display.isEmpty, isTrue);
    expect(probe(tester).scale, 1);
    expect(probe(tester).bold, isFalse);
    expect(hostChild(tester), isA<RepaintBoundary>());
    expect(inits, 1);
  });

  testWidgets('the screenshot boundary stays on the host', (tester) async {
    await tester.pumpWidget(app());

    apply(tester, _only(textScale: 2));
    await tester.pump();

    final host = find.byWidgetPredicate(
      (widget) =>
          widget is RepaintBoundary &&
          widget.key.toString().contains('ISpect host'),
    );
    expect(host, findsOneWidget);
    expect(
      find.ancestor(of: find.byType(_Probe), matching: host),
      findsOneWidget,
    );
    expect(tester.renderObject(host), isA<RenderRepaintBoundary>());
  });

  testWidgets('lists, logs and resets the changes', (tester) async {
    await tester.pumpWidget(app());

    apply(tester, _only(textScale: 2, brightness: Brightness.dark));
    apply(tester, _only(textScale: 2, brightness: Brightness.dark));
    await tester.pumpAndSettle();

    expect(tools(tester).activeChanges.map((change) => change.label(l10n)), [
      '${l10n.displayTextSize}: 200%',
      '${l10n.displayTheme}: ${l10n.displayDark}',
    ]);
    expect(changeLog(), [
      'ISpect display text size: 200%',
      'ISpect display theme: dark',
    ]);

    expect(await tools(tester).resetAll(), isTrue);
    await tester.pumpAndSettle();

    expect(tools(tester).activeChanges, isEmpty);
    expect(probe(tester).scale, 1);
    expect(probe(tester).theme, Brightness.light);
    expect(changeLog().skip(2), [
      'ISpect display text size: default',
      'ISpect display theme: default',
    ]);
  });

  for (final width in [360.0, 1200.0]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'the screen fits $width px at 200% text in ${brightness.name}',
        (tester) async {
          tester.view
            ..physicalSize = Size(width, 2400)
            ..devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          tester.platformDispatcher
            ..textScaleFactorTestValue = 2
            ..platformBrightnessTestValue = brightness;
          addTearDown(tester.platformDispatcher.clearAllTestValues);
          final subject = AppTools(
            options: const ISpectOptions(displayOverrides: true),
            rules: ISpectNetworkRules(),
          );
          addTearDown(subject.dispose);

          await tester.pumpWidget(
            ISpectScopeController(
              model: ISpectScopeModel(isISpectEnabled: true),
              child: MaterialApp(
                localizationsDelegates:
                    ISpectLocalization.localizationDelegates,
                home: ToolsScreen(tools: subject),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text(l10n.displayOverrides));
          await tester.pumpAndSettle();

          expect(find.byType(DisplayOverridesScreen), findsOneWidget);
          expect(find.text(l10n.displayAppBehind), findsOneWidget);
          expect(find.text(l10n.displayNoDarkTheme), findsOneWidget);
          expect(find.text(l10n.displayReducedMotionHint), findsOneWidget);

          await tester.tap(identified('ispect-tools-display-text-size-200'));
          await tester.tap(identified('ispect-tools-display-theme-dark'));
          await tester.tap(identified('ispect-tools-display-bold-text'));
          await tester.pumpAndSettle();

          expect(subject.display.textScale, 2);
          expect(subject.display.brightness, Brightness.dark);
          expect(subject.display.boldText, isTrue);
          expect(tester.takeException(), isNull);

          await tester.tap(find.text(l10n.resetAll));
          await tester.pumpAndSettle();

          expect(subject.display.isEmpty, isTrue);
        },
      );
    }
  }
}

class _Brand extends ThemeExtension<_Brand> {
  const _Brand(this.name);

  final String name;

  @override
  _Brand copyWith() => this;

  @override
  _Brand lerp(_Brand? other, double t) => t < 0.5 ? this : other ?? this;
}

class _Probe extends StatefulWidget {
  const _Probe({required this.onInit, required this.onDispose});

  final VoidCallback onInit;
  final VoidCallback onDispose;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> with SingleTickerProviderStateMixin {
  late final AnimationController animation = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 10),
  );
  late Brightness theme;
  late Brightness platform;
  late double scale;
  late TextDirection direction;
  late bool bold;
  late bool reduce;
  late String? brand;
  late Color cupertinoLabel;
  late double keyboard;

  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  void dispose() {
    widget.onDispose();
    animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    theme = Theme.of(context).brightness;
    brand = Theme.of(context).extension<_Brand>()?.name;
    platform = MediaQuery.platformBrightnessOf(context);
    scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    direction = Directionality.of(context);
    bold = MediaQuery.boldTextOf(context);
    reduce = MediaQuery.disableAnimationsOf(context);
    keyboard = MediaQuery.viewInsetsOf(context).bottom;
    CupertinoTheme.of(context);
    cupertinoLabel = CupertinoDynamicColor.resolve(
      CupertinoColors.label,
      context,
    );
    return Scaffold(
      body: Column(
        children: [
          const TextField(key: ValueKey('field')),
          Expanded(
            child: ListView.builder(
              itemCount: 200,
              itemExtent: 40,
              itemBuilder: (_, i) => Text('row $i'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Delegate extends RouterDelegate<Object>
    with ChangeNotifier, PopNavigatorRouterDelegateMixin<Object> {
  _Delegate(this.page);

  final Widget page;

  @override
  final navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) => Navigator(
    key: navigatorKey,
    pages: [MaterialPage<void>(child: page)],
    onDidRemovePage: (_) {},
  );

  @override
  Future<void> setNewRoutePath(Object configuration) async {}
}
