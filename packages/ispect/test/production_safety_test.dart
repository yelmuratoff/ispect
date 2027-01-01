import 'dart:developer' show ServiceExtensionResponse, registerExtension;
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/observers/transition.dart';
import 'package:ispect/src/features/bug_report/controllers/unsent_reports.dart';
import 'package:ispect/src/features/display/display_overrides_controller.dart';
import 'package:ispect/src/features/display/display_overrides_host.dart';
import 'package:ispect/src/features/log_viewer/presentation/launch_ends_controller.dart';
import 'package:ispect/src/features/native_logs/native_logs_controller.dart';
import 'package:ispect/src/features/replay/screen_recorder.dart';
import 'package:ispect/src/features/screen_capture/ispect_mask.dart';
import 'package:ispect/src/features/screen_capture/screen_capture.dart';
import 'package:ispect/src/features/tools/controllers/app_tools.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/fake_launch_end_source.dart';
import 'helpers/memory_report_store.dart';

final class _ProductionSafetyPlugin extends InspectorPlugin {
  int initCalls = 0;

  @override
  String get id => 'production-safety';

  @override
  String get title => 'Production safety';

  @override
  IconData get icon => Icons.security;

  @override
  Widget buildScreen(BuildContext context) => const SizedBox.shrink();

  @override
  void onInit() {
    initCalls++;
  }
}

final class _ProductionSafetySender implements NetworkRequestSender {
  @override
  String get id => 'production-safety';

  @override
  String get label => 'Production safety';

  @override
  Future<NetworkReplayResult> send(NetworkReplayRequest request) async =>
      const NetworkReplayResult(statusCode: 200);
}

final class _TrackingBaseLogger extends ISpectBaseLogger {
  int copyCalls = 0;

  @override
  ISpectBaseLogger copyWith({
    ConsoleSettings? settings,
    ILoggerFormatter? formatter,
    ILoggerFilter? filter,
    LoggerOutput? output,
  }) {
    copyCalls++;
    return super.copyWith(
      settings: settings,
      formatter: formatter,
      filter: filter,
      output: output,
    );
  }
}

final class _ProductionSafetyStorage extends ISpectStorage {
  _ProductionSafetyStorage()
    : super(id: 'prefs', name: 'Preferences', allowsChanges: true);

  int calls = 0;

  @override
  Future<List<String>> keys() async {
    calls++;
    return const [];
  }

  @override
  Future<Object?> read(String key) async {
    calls++;
    return null;
  }

  @override
  Future<void> write(String key, Object value) async => calls++;

  @override
  Future<void> delete(String key) async => calls++;
}

final class _ProductionSafetyNativeLogs implements NativeLogSource {
  int calls = 0;

  @override
  bool get isCapturingLogs {
    calls++;
    return true;
  }

  @override
  Stream<bool> get logCaptureChanges {
    calls++;
    return const Stream.empty();
  }

  @override
  Future<void> setLogCapture({required bool enabled}) async => calls++;

  @override
  bool get canReadSystemLog {
    calls++;
    return true;
  }

  @override
  Future<int> readSystemLog() async => calls++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'direct Flutter initialization and builder stay inert without the flag',
    (tester) async {
      expect(kISpectEnabled, isFalse);
      addTearDown(ISpect.dispose);

      final baseLogger = _TrackingBaseLogger();
      final directLogger = ISpectFlutter.init(
        logger: baseLogger,
        options: ISpectLoggerOptions(useConsoleLogs: false),
        fileHistory: const FileLogHistoryOptions(),
      );
      addTearDown(directLogger.dispose);
      directLogger.info('synthetic direct Flutter diagnostic');

      final plugin = _ProductionSafetyPlugin();
      final originalErrorBuilder = ErrorWidget.builder;
      await tester.pumpWidget(
        MaterialApp(
          home: ISpectBuilder.wrap(
            options: ISpectOptions(
              plugins: [plugin],
              initialSettings: const ISpectSettingsState(
                enabled: true,
                useConsoleLogs: false,
                useHistory: true,
              ),
            ),
            child: const SizedBox.shrink(),
          ),
        ),
      );

      ISpect.logger.info('synthetic builder diagnostic');
      ISpect.registerSender(_ProductionSafetySender());
      var routeCallbackCount = 0;
      final routeObserver =
          ISpectNavigatorObserver(
            isLogGestures: true,
            onPush: (_, __) => routeCallbackCount++,
            onReplace: ({newRoute, oldRoute}) => routeCallbackCount++,
            onPop: (_, __) => routeCallbackCount++,
            onRemove: (_, __) => routeCallbackCount++,
            onStartUserGesture: (_, __) => routeCallbackCount++,
            onStopUserGesture: () => routeCallbackCount++,
          )..addTransition(
            RouteTransition(
              id: 'synthetic-transition',
              from: null,
              to: null,
              type: TransitionType.push,
              timestamp: DateTime(2026),
              arguments: const {'token': 'synthetic-route-secret'},
            ),
          );
      final route = MaterialPageRoute<void>(
        settings: const RouteSettings(
          name: '/production-safety',
          arguments: {'token': 'synthetic-route-secret'},
        ),
        builder: (_) => const SizedBox.shrink(),
      );
      routeObserver
        ..didPush(route, null)
        ..didReplace(newRoute: route)
        ..didPop(route, null)
        ..didRemove(route, null)
        ..didStartUserGesture(route, null)
        ..didStopUserGesture();

      expect(directLogger.options.enabled, isFalse);
      expect(directLogger.history, isEmpty);
      expect(directLogger.fileLogHistory, isNull);
      expect(baseLogger.copyCalls, 0);
      expect(plugin.initCalls, 0);
      expect(ErrorWidget.builder, same(originalErrorBuilder));
      expect(ISpect.logger.options.enabled, isFalse);
      expect(ISpect.logger.history, isEmpty);
      expect(ISpect.senders, isEmpty);
      expect(routeCallbackCount, 0);
      expect(routeObserver.transitions, isEmpty);
      expect(
        ISpectNavigatorObserver.observers(observer: routeObserver),
        isEmpty,
      );
      expect(ISpectNavigatorObserver.current, isNull);
    },
    skip: kISpectEnabled,
  );

  test('nested() and recordTab do nothing without ISPECT_ENABLED', () {
    addTearDown(ISpect.dispose);
    final extra = NavigatorObserver();
    final observer = ISpectNavigatorObserver()
      ..recordTab(name: 'Profile', previous: 'Home');

    expect(
      ISpectNavigatorObserver.nested(parent: observer, additional: [extra]),
      [same(extra)],
    );
    expect(ISpectNavigatorObserver.nested(), isEmpty);
    expect(observer.transitions, isEmpty);
    expect(ISpect.logger.history, isEmpty);
  }, skip: kISpectEnabled);

  testWidgets('recording user actions records nothing without the flag', (
    tester,
  ) async {
    addTearDown(ISpect.dispose);
    var taps = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: ISpectBuilder.wrap(
          options: const ISpectOptions(recordUserActions: true),
          child: Scaffold(
            body: FilledButton(
              onPressed: () => taps++,
              child: const Text('target'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('target'));
    [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    tester.binding.handleMemoryPressure();

    expect(taps, 1);
    expect(ISpect.logger.history, isEmpty);
  }, skip: kISpectEnabled);

  testWidgets('a mask adds nothing to the tree without the flag', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ISpectMask(child: SizedBox(width: 10, height: 10)),
    );

    expect(tester.allRenderObjects.whereType<RenderISpectMask>(), isEmpty);
  }, skip: kISpectEnabled);

  testWidgets('no screen picture is taken or read without the flag', (
    tester,
  ) async {
    var rootReads = 0;
    final capture = ScreenCapture(
      root: () {
        rootReads++;
        return null;
      },
    );
    final header = Uint8List(33)
      ..setAll(0, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
      ..setAll(8, [0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52])
      ..setAll(16, [0, 0, 0, 1, 0, 0, 0, 1]);

    expect(await capture.take(pixelRatio: 1, maxBytes: 1024), isNull);
    expect(ISpectReportImage.tryParse(header), isNull);
    expect(rootReads, 0);
  }, skip: kISpectEnabled);

  testWidgets('the screen is not recorded without the flag', (tester) async {
    var rootReads = 0;
    final recorder = ScreenRecorder(
      capture: ScreenCapture(
        root: () {
          rootReads++;
          return null;
        },
      ),
      isHostVisible: () => true,
      maxBytes: 1024,
    )..start();

    await tester.pump(const Duration(seconds: 5));

    expect(recorder.isStarted, isFalse);
    expect(recorder.framesBetween(null, DateTime(2100)), isEmpty);
    expect(rootReads, 0);
  }, skip: kISpectEnabled);

  testWidgets('the display is not overridden without the flag', (tester) async {
    const child = SizedBox.shrink();
    final controller = DisplayOverridesController();
    addTearDown(controller.dispose);

    final wrapped = ISpectBuilder.wrap(
      options: const ISpectOptions(displayOverrides: true),
      child: child,
    );
    controller
      ..textScale = 2
      ..brightness = Brightness.dark
      ..direction = TextDirection.rtl
      ..boldText = true
      ..reduceMotion = true;
    await tester.pumpWidget(
      DisplayOverridesHost(controller: controller, child: wrapped),
    );

    expect(wrapped, same(child));
    expect(controller.isEmpty, isTrue);
    expect(controller.activeChanges, isEmpty);
    expect(find.byType(Directionality), findsNothing);
  }, skip: kISpectEnabled);

  test('no control callback is called without the flag', () async {
    var calls = 0;
    final tools = AppTools(
      options: ISpectOptions(
        controls: [
          ISpectToggleControl(
            id: 'flag',
            label: 'Flag',
            read: () {
              calls++;
              return false;
            },
            write: (_) => calls++,
          ),
          ISpectActionControl(id: 'run', label: 'Run', run: () => calls++),
        ],
      ),
    );
    addTearDown(tools.dispose);

    tools.controls.open();
    await tools.controls.write('flag', true);
    await tools.controls.run('run');
    await tools.resetAll();

    expect(calls, 0);
    expect(tools.controls.controls, isEmpty);
    expect(tools.isConfigured, isFalse);
  }, skip: kISpectEnabled);

  test('no storage method is called without the flag', () async {
    final storage = _ProductionSafetyStorage();
    final tools = AppTools(options: ISpectOptions(storages: [storage]));
    addTearDown(tools.dispose);

    await tools.storage.keys('prefs');
    await tools.storage.read('prefs', 'key');
    await tools.storage.write('prefs', 'key', 'value');
    await tools.storage.delete('prefs', 'key');
    await tools.resetAll();

    expect(storage.calls, 0);
    expect(tools.storage.storages, isEmpty);
    expect(tools.isConfigured, isFalse);
  }, skip: kISpectEnabled);

  test('no link is opened without the flag', () async {
    var calls = 0;
    final tools = AppTools(options: ISpectOptions(onOpenLink: (_) => calls++));
    addTearDown(tools.dispose);

    await tools.links.open(Uri.parse('myapp://home'));

    expect(calls, 0);
    expect(tools.links.recent, isEmpty);
    expect(tools.isConfigured, isFalse);
  }, skip: kISpectEnabled);

  test('no launch end source is called without the flag', () async {
    final source = FakeLaunchEndSource();
    final controller = LaunchEndsController(
      ISpectOptions(launchEnds: source).launchEnds,
    );
    addTearDown(controller.dispose);

    await controller.load();
    await controller.clear();

    expect(source.loadCalls, 0);
    expect(source.lastLaunchCalls, 0);
    expect(source.clearCalls, 0);
  }, skip: kISpectEnabled);

  testWidgets('no native log source is called without the flag', (
    tester,
  ) async {
    final source = _ProductionSafetyNativeLogs();
    final tools = AppTools(options: ISpectOptions(nativeLogs: source));
    addTearDown(tools.dispose);
    final controller = NativeLogsController(source);
    addTearDown(controller.dispose);

    await controller.setCapture(enabled: true);
    await controller.readSystemLog();

    expect(controller.isCapturing, isFalse);
    expect(controller.canReadSystemLog, isFalse);
    expect(tools.isConfigured, isFalse);
    expect(source.calls, 0);
  }, skip: kISpectEnabled);

  test('a bug report is neither written nor read without the flag', () async {
    const service = LogsJsonService();
    final report = ISpectBugReport(
      whatHappened: 'synthetic report',
      expected: '',
      createdAt: DateTime(2026),
      activeChanges: const ['synthetic change'],
    );

    final exported = await service.exportToJson(const [], report: report);

    expect(exported, isNot(contains('synthetic report')));
    expect(exported, isNot(contains('synthetic change')));
    expect(
      service.getReportFromJson(
        '{"logs":[],"report":{"version":1,'
        '"createdAt":"2026-01-01T00:00:00.000","from":null,'
        '"whatHappened":"a","expected":"b","steps":[]}}',
      ),
      isNull,
    );
  }, skip: kISpectEnabled);

  test('no report store is called without the flag', () async {
    final store = MemoryReportStore();
    final unsent = UnsentReports(
      clock: DateTime.now,
      sendTimeout: Duration.zero,
    );

    await unsent.useStore(store);
    unsent.storeDraft(() => null);
    await unsent.flushDraft();
    unsent.dispose();

    expect(store.calls, 0);
    expect(unsent.isAvailable, isFalse);
  }, skip: kISpectEnabled);

  testWidgets('no bug report form opens without the flag', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => ISpectBuilder.wrap(child: child!),
        home: const SizedBox.shrink(),
      ),
    );

    expect(ISpect.openBugReport(), isFalse);
    expect(ISpect.markMoment(), isFalse);
  }, skip: kISpectEnabled);

  testWidgets('a session screen shows nothing without the flag', (
    tester,
  ) async {
    const content = '{"logs":[],"metadata":{"platform":"ispect"}}';

    await tester.pumpWidget(const ISpectSessionScreen(content: content));
    await tester.pump();

    expect(find.byType(Text), findsNothing);
    expect(
      isISpectSession({'logs': <Object?>[], 'report': <String, Object?>{}}),
      isFalse,
    );
    expect(tester.takeException(), isNull);
  }, skip: kISpectEnabled);

  test(
    'disabled initialization creates no native share-cleanup state',
    () async {
      final cache = await Directory.systemTemp.createTemp(
        'ispect_disabled_cleanup_',
      );
      addTearDown(() async {
        await ISpect.dispose();
        if (await cache.exists()) await cache.delete(recursive: true);
      });
      var pathProviderCalls = 0;
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async {
            pathProviderCalls++;
            return cache.path;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      final lazyLogger = ISpect.logger;
      expect(ISpect.initialize(lazyLogger), isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 100));

      final shareRoot = Directory(
        '${cache.path}${Platform.pathSeparator}ispect_share',
      );
      expect(pathProviderCalls, 0);
      expect(
        await FileSystemEntity.type(shareRoot.path, followLinks: false),
        FileSystemEntityType.notFound,
      );
    },
    skip: kISpectEnabled,
  );

  test('disabled run leaves the host redaction policy untouched', () {
    final hostService = RedactionService(
      sensitiveKeys: const {'host_field'},
      placeholder: '<host>',
    );
    final ignoredService = RedactionService(
      sensitiveKeys: const {'ignored_field'},
      placeholder: '<ignored>',
    );
    ISpectRedaction.configure(enabled: true, service: hostService);
    addTearDown(ISpectRedaction.reset);
    var callbackCalls = 0;

    ISpect.run(
      () => callbackCalls++,
      redactionEnabled: false,
      redactionService: ignoredService,
    );

    expect(callbackCalls, 1);
    expect(ISpectRedaction.enabled, isTrue);
    expect(ISpectRedaction.service, same(hostService));
  }, skip: kISpectEnabled);

  test('initialize registers no VM service extensions when compiled out', () {
    ISpect.initialize(ISpectLogger());

    expect(
      () => registerExtension(
        ISpectServiceExtensions.getSummary,
        (_, __) async => ServiceExtensionResponse.result('{}'),
      ),
      returnsNormally,
    );
  }, skip: kISpectEnabled);
}
