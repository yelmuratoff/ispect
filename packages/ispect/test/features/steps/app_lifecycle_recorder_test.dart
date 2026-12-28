import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late ISpectLogger logger;

  setUp(() {
    logger = ISpectFlutter.init(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
    ISpect.initialize(logger, force: true);
  });

  tearDown(() async {
    ISpectNavigatorObserver.resetCurrent();
    await ISpect.dispose();
  });

  Future<void> pumpApp(WidgetTester tester, {bool record = true}) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: ISpectLocalizations.delegate(),
        builder: (_, child) => ISpectBuilder.wrap(
          options: ISpectOptions(recordUserActions: record),
          child: child!,
        ),
        home: const Scaffold(),
      ),
    );
    await tester.pumpAndSettle();
  }

  void go(WidgetTester tester, List<AppLifecycleState> states) =>
      states.forEach(tester.binding.handleAppLifecycleStateChanged);

  List<String?> entries() => logger.history
      .where((log) => log.key == ISpectLogType.appLifecycle.key)
      .map((log) => log.message)
      .toList();

  const background = 'App went to background';
  const foreground = 'App returned to foreground';
  const mobileRoundTrip = [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ];

  testWidgets('records one background and one foreground on mobile', (
    tester,
  ) async {
    await pumpApp(tester);

    go(tester, mobileRoundTrip);

    expect(entries(), [background, foreground]);
  });

  testWidgets('records nothing for inactive alone', (tester) async {
    await pumpApp(tester);

    go(tester, [AppLifecycleState.inactive, AppLifecycleState.resumed]);

    expect(entries(), isEmpty);
  });

  testWidgets('records a web sequence that never pauses', (tester) async {
    await pumpApp(tester);

    go(tester, [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);

    expect(entries(), [background, foreground]);
  });

  testWidgets('records memory pressure once', (tester) async {
    await pumpApp(tester);

    tester.binding.handleMemoryPressure();

    expect(entries(), ['Memory pressure']);
  });

  testWidgets('records nothing while the option is off', (tester) async {
    await pumpApp(tester, record: false);

    go(tester, mobileRoundTrip);
    tester.binding.handleMemoryPressure();

    expect(entries(), isEmpty);
  });

  testWidgets('follows the option when it changes', (tester) async {
    await pumpApp(tester, record: false);
    await pumpApp(tester);
    go(tester, mobileRoundTrip);
    expect(entries(), [background, foreground]);

    await pumpApp(tester, record: false);
    go(tester, mobileRoundTrip);
    tester.binding.handleMemoryPressure();

    expect(entries(), [background, foreground]);
  });

  testWidgets('records nothing after dispose', (tester) async {
    await pumpApp(tester);
    await tester.pumpWidget(const SizedBox.shrink());

    go(tester, mobileRoundTrip);
    tester.binding.handleMemoryPressure();

    expect(entries(), isEmpty);
  });
}
