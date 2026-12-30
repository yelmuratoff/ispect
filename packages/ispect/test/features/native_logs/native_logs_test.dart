import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/tools/controllers/app_tools.dart';
import 'package:ispect/src/features/tools/presentation/screens/tools_screen.dart';
import 'package:material_ui/material_ui.dart';

final class _FakeNativeLogSource implements NativeLogSource {
  _FakeNativeLogSource({this.canReadSystemLog = true});

  final _changes = StreamController<bool>.broadcast();
  bool fails = false;
  int added = 0;
  Completer<void>? gate;
  int readCalls = 0;

  @override
  bool isCapturingLogs = false;

  @override
  final bool canReadSystemLog;

  @override
  Stream<bool> get logCaptureChanges => _changes.stream;

  @override
  Future<void> setLogCapture({required bool enabled}) async {
    if (fails) throw StateError('synthetic failure');
    change(isCapturing: enabled);
  }

  @override
  Future<int> readSystemLog() async {
    readCalls++;
    await gate?.future;
    if (fails) throw StateError('synthetic failure');
    return added;
  }

  void change({required bool isCapturing}) {
    isCapturingLogs = isCapturing;
    _changes.add(isCapturing);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = ISpectGeneratedLocalizationEn();

  setUp(() {
    ISpect.initialize(
      ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false)),
    );
  });

  tearDown(() async {
    await ISpect.dispose();
  });

  Widget app(Widget home, {double textScale = 1}) => ISpectScopeController(
    model: ISpectScopeModel(isISpectEnabled: true),
    child: MaterialApp(
      localizationsDelegates: ISpectLocalization.localizationDelegates,
      supportedLocales: ISpectLocalization.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: home,
    ),
  );

  Future<void> show(
    WidgetTester tester,
    NativeLogSource? source, {
    double textScale = 1,
    Size size = const Size(800, 2000),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final tools = AppTools(options: ISpectOptions(nativeLogs: source));
    addTearDown(tools.dispose);
    await tester.pumpWidget(
      app(ToolsScreen(tools: tools), textScale: textScale),
    );
    await tester.pumpAndSettle();
  }

  bool isOn(WidgetTester tester) => tester
      .widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, l10n.nativeLogs),
      )
      .value;

  test('options keep the source', () {
    final source = _FakeNativeLogSource();
    final options = ISpectOptions(nativeLogs: source);

    expect(const ISpectOptions().nativeLogs, isNull);
    expect(options.copyWith().nativeLogs, same(source));
    expect(const ISpectOptions().copyWith(nativeLogs: source), options);
    expect(options, isNot(const ISpectOptions()));
    expect(options.hashCode, ISpectOptions(nativeLogs: source).hashCode);
  });

  test('a source alone makes the tools configured', () {
    final without = AppTools();
    addTearDown(without.dispose);
    final tools = AppTools(
      options: ISpectOptions(nativeLogs: _FakeNativeLogSource()),
    );
    addTearDown(tools.dispose);

    expect(without.isConfigured, isFalse);
    expect(tools.isConfigured, isTrue);
  }, skip: !kISpectEnabled);

  testWidgets('shows nothing without a source', (tester) async {
    await show(tester, null);

    expect(find.text(l10n.nativeLogs), findsNothing);
    expect(find.text(l10n.readSystemLog), findsNothing);
  });

  testWidgets('turns capture on and off', (tester) async {
    final source = _FakeNativeLogSource();
    await show(tester, source);
    expect(isOn(tester), isFalse);

    await tester.tap(find.text(l10n.nativeLogs));
    await tester.pumpAndSettle();
    expect(source.isCapturingLogs, isTrue);
    expect(isOn(tester), isTrue);

    await tester.tap(find.text(l10n.nativeLogs));
    await tester.pumpAndSettle();
    expect(source.isCapturingLogs, isFalse);
    expect(isOn(tester), isFalse);
  });

  testWidgets('turns the switch off when capture ends by itself', (
    tester,
  ) async {
    final source = _FakeNativeLogSource()..isCapturingLogs = true;
    await show(tester, source);
    expect(isOn(tester), isTrue);

    source.change(isCapturing: false);
    await tester.pumpAndSettle();

    expect(isOn(tester), isFalse);
  });

  testWidgets('says when capture could not be turned on', (tester) async {
    final source = _FakeNativeLogSource()..fails = true;
    await show(tester, source);

    await tester.tap(find.text(l10n.nativeLogs));
    await tester.pumpAndSettle();

    expect(find.text(l10n.nativeLogsStartFailed), findsOneWidget);
    expect(isOn(tester), isFalse);
    expect(
      ISpect.logger.history.last.textMessage,
      isNot(contains('synthetic failure')),
    );
  });

  testWidgets('offers no read without a system log', (tester) async {
    await show(tester, _FakeNativeLogSource(canReadSystemLog: false));

    expect(find.text(l10n.nativeLogs), findsOneWidget);
    expect(find.text(l10n.readSystemLog), findsNothing);
  });

  testWidgets('shows progress and ignores taps while reading', (tester) async {
    final source = _FakeNativeLogSource()..gate = Completer<void>();
    await show(tester, source);

    await tester.tap(find.text(l10n.readSystemLog));
    await tester.pump();
    await tester.tap(find.text(l10n.readSystemLog));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(source.readCalls, 1);

    source.gate!.complete();
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  for (final count in [0, 1, 5]) {
    testWidgets('says that a read added $count entries', (tester) async {
      await show(tester, _FakeNativeLogSource()..added = count);

      await tester.tap(find.text(l10n.readSystemLog));
      await tester.pumpAndSettle();

      expect(find.text(l10n.systemLogAdded(count)), findsOneWidget);
    });
  }

  testWidgets('says when a read failed', (tester) async {
    await show(tester, _FakeNativeLogSource()..fails = true);

    await tester.tap(find.text(l10n.readSystemLog));
    await tester.pumpAndSettle();

    expect(find.text(l10n.systemLogReadFailed), findsOneWidget);
  });

  testWidgets('can be left during a read', (tester) async {
    final source = _FakeNativeLogSource()..gate = Completer<void>();
    await show(tester, source);
    await tester.tap(find.text(l10n.readSystemLog));
    await tester.pump();

    await tester.pumpWidget(const SizedBox.shrink());
    source.gate!.complete();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('fits large text on a narrow screen', (tester) async {
    final source = _FakeNativeLogSource()
      ..fails = true
      ..added = 5;
    await show(tester, source, textScale: 2, size: const Size(360, 3000));

    await tester.tap(find.text(l10n.nativeLogs));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.readSystemLog));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
