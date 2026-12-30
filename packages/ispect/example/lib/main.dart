// ISpect quick start.
//
// Run with the toolkit enabled:
//   flutter run --dart-define=ISPECT_ENABLED=true
//
// Without that flag every entry point is a const no-op and tree-shakes away
// from release builds.
//
// What this file shows:
//   • Guarded startup via ISpect.run (FlutterError + zone error handlers).
//   • Opt-in rolling file history with bounded disk retention.
//   • Every ISpect.logger level (info/good/warning/error/debug/critical/…).
//   • The standalone JSON viewer screen.
//   • The HTTP composer ("mini-Postman") - wired through onPickComposerFile.
//   • Environment metadata in exported logs - wired through metadataProvider.
//   • App tools - controls, display overrides, a storage browser, deep links
//     and pinned network rules.
//   • Why the last launch ended and native logs, with package:ispect_native.
//
// For a deeper tour (custom themes, locales, Dio/HTTP/WS/DB interceptors,
// Riverpod/Bloc observers, stress tests, compact network URLs, jank logging)
// run `lib/complex_example.dart`.

import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect_native/ispect_native.dart';
import 'package:material_ui/material_ui.dart';

// Forward ISpect events to your crash reporter / analytics.
// Wire it into ISpect.run(logger: ISpectFlutter.init(observer: SentryISpectObserver())).
class SentryISpectObserver implements ISpectObserver {
  @override
  void onLog(ISpectLogData data) {/* Sentry.addBreadcrumb(...) */}
  @override
  void onError(ISpectLogData data) {/* Sentry.captureException(...) */}
  @override
  void onException(ISpectLogData data) {/* Sentry.captureException(...) */}
}

// A stand-in for the key-value storage of your app. Ready adapters for
// SharedPreferences, Hive and secure storage are in
// ispectify_db/example/lib/storages/.
final class MemoryStorage extends ISpectStorage {
  MemoryStorage() : super(id: 'memory', name: 'Memory', allowsChanges: true);

  final Map<String, Object> _values = {
    'onboarding_done': true,
    'launch_count': 3,
    'favorite_tags': <String>['flutter', 'dart'],
  };

  @override
  Future<List<String>> keys() async => _values.keys.toList();

  @override
  Future<Object?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, Object value) async => _values[key] = value;

  @override
  Future<void> delete(String key) async => _values.remove(key);
}

final _storage = MemoryStorage();

// Tells why earlier launches ended: an ANR, a native crash, a low-memory kill.
// Android and iOS only; elsewhere it does nothing.
final _native = ISpectNative();

void main() {
  // ISpect.run wraps the app in a guarded Zone and installs error handlers
  // (FlutterError, PlatformDispatcher, runZonedGuarded).
  ISpect.run(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      // Not awaited, so that it never delays the start of the app.
      unawaited(_native.start(ISpect.logger));
      // Pinned network rules are restored before the first request. In a real
      // app pass a persistent storage, so that pins survive a restart.
      await ISpectNetworkRules.shared.restorePinned(_storage);
      runApp(const MyApp());
    },
    logger: ISpectFlutter.init(
      options: ISpectLoggerOptions(maxHistoryItems: 10000),
      fileHistory: const FileLogHistoryOptions(
        maxSessionDays: 7,
        maxFileSize: 5 * 1024 * 1024,
        maxTotalSize: 50 * 1024 * 1024,
      ),
      // observer: SentryISpectObserver(),
    ),
    //
    // Lifecycle hooks fire before/after the zoned callback.
    // onInit: () {},
    // onInitialized: () {},
    //
    // Filter out noisy log messages by substring match.
    // filters: ['Heartbeat', 'metrics.tick'],
    //
    // Forward uncaught zone errors to Sentry, Crashlytics, etc.
    // onZonedError: (e, st) => Sentry.captureException(e, stackTrace: st),
    //
    // Granular hooks (all optional): onFlutterError, onPlatformDispatcherError,
    // onPresentError, onUncaughtError, the isPrintLoggingEnabled /
    // isFlutterPrintEnabled / isZoneErrorHandlingEnabled toggles, and
    // options: ISpectErrorHandlerOptions(...).
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  // Keep the observer in State so it survives rebuilds - it captures route
  // history for the ISpect panel and must not be re-created per build.
  final _ispectObserver = ISpectNavigatorObserver();

  // The values the controls below change. Your app owns them.
  bool _newCheckout = false;
  String _environment = 'staging';
  num _clockOffset = 0;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ISpect Quick Start',
      navigatorObservers: ISpectNavigatorObserver.observers(
        observer: _ispectObserver,
        additional: [
          // Your custom NavigatorObservers (analytics, deep links, etc.)
        ],
      ),
      localizationsDelegates: [
        // Your app delegates (e.g. GlobalMaterialLocalizations.delegate)
        ...ISpectLocalizations.delegate(),
      ],
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
      ),
      builder: (_, child) => ISpectBuilder.wrap(
        child: child!,
        // Compile-time gating already happens via kISpectEnabled.
        // Start with the panel hidden; toggleISpect() can still show it.
        // To leave ISpect out for some users, return child! without wrap.
        // isISpectEnabled: currentUser.isAdmin,
        //
        // Custom theme for the ISpect UI (colors, log icons, page title,
        // custom log types, panel theme).
        // theme: const ISpectTheme(
        //   pageTitle: 'My Diagnostics',
        //   primary: ISpectDynamicColor(
        //     light: Color(0xFF1565C0),
        //     dark: Color(0xFF64B5F6),
        //   ),
        //   // logColors: {'http-request': Colors.blue},
        //   // logIcons: {'http-request': Icons.cloud_upload},
        //   // customLogTypes: [...],
        // ),
        options: ISpectOptions(
          observer: _ispectObserver,
          // The log viewer shows how the last launch ended and opens its logs.
          launchEnds: _native,
          // A tester turns on "Native logs" in Tools.
          nativeLogs: _native,
          // Default locale of the ISpect UI.
          locale: const Locale('en'),
          // Toggle individual tools off if you don't need them.
          isLogPageEnabled: true,
          isPerformanceEnabled: true,
          isInspectorEnabled: true,
          isColorPickerEnabled: true,
          // Route severe-jank frames into the log viewer. Off by default to
          // avoid spam; severeJankFactor (default 2.0) sets the threshold.
          enableJankLogging: false,
          // severeJankFactor: 2.0,
          // Record taps for the Steps view and bug reports. A tap keeps the
          // widget type, a string ValueKey or Semantics.identifier and the
          // route, never a label or entered text. Off by default.
          recordUserActions: true,
          // Keep a short masked replay of the screen in memory for bug
          // reports. Off by default.
          recordScreen: true,
          // Let a tester change text size, theme, direction, bold text and
          // reduced motion of the app. Off by default.
          displayOverrides: true,
          // Flags, values and actions on the Tools screen. ISpect asks the app
          // for the value and keeps no copy.
          controls: [
            ISpectToggleControl(
              id: 'new_checkout',
              label: 'New checkout',
              read: () => _newCheckout,
              write: (value) => _newCheckout = value,
            ),
            ISpectChoiceControl<String>(
              id: 'environment',
              label: 'Server environment',
              choices: const ['dev', 'staging', 'production'],
              read: () => _environment,
              write: (value) => _environment = value,
            ),
            ISpectNumberControl(
              id: 'clock_offset',
              label: 'Clock offset',
              unit: 'h',
              min: -24,
              max: 24,
              read: () => _clockOffset,
              write: (value) => _clockOffset = value,
            ),
            ISpectActionControl(
              id: 'clear_cache',
              label: 'Clear cache',
              run: () => ISpect.logger.info('Cache cleared'),
            ),
          ],
          // Storages a tester can browse from the Tools screen.
          storages: [_storage],
          // Open deep links with your router.
          onOpenLink: (link) => ISpect.logger.info('Open ${link.path}'),
          // Environment metadata shown in the header of exported/shared logs.
          // Supply values you already own (package_info_plus / device_info_plus
          // / --dart-define); ISpect never collects them. Resolution may be
          // async; keep tokens and PII out.
          metadataProvider: () => const ISpectMetadata(
            appName: 'ISpect Quick Start',
            appVersion: '1.0.0',
            buildNumber: '1',
            environment: 'dev',
          ),
          // Omitting this callback hides the composer's attach-file control.
          onPickComposerFile: () async => ComposerPickedFile(
            filename: 'sample.txt',
            bytes: 'Hello from the ISpect HTTP composer'.codeUnits,
            contentType: 'text/plain',
          ),
          onOpenFile: (path) async {
            // Open exported log files (e.g. via package:open_filex).
          },
          onShare: (request) async {
            // Send sessions/logs out (e.g. via package:share_plus).
            // request.text / request.subject / request.filePaths
          },
          onLoadLogContent: (context) async {
            // Return raw text from a file/clipboard when importing a session.
            // Returning null cancels without an error.
            return null;
          },
          onSettingsChanged: (settings) {},
          initialSettings: null,
          // Add custom buttons to the action sheet (logs export, share, etc.).
          actionItems: [
            ISpectActionItem(
              title: 'Reset cache',
              icon: Icons.refresh,
              description: 'Clears local cache and reloads',
              onTap: (context) => ISpect.logger.info('Cache reset requested'),
            ),
          ],
          // Extra buttons on the bottom of the draggable panel.
          panelButtons: const [
            // PanelActionButton(icon: Icons.bug_report, label: 'Bug', onPressed: ...),
          ],
          // Icon-only items on the draggable panel.
          panelItems: const [
            // PanelAction(icon: Icons.cookie, onPressed: ...),
          ],
          // Replace the whole draggable panel (see ISpectPanelData / panelBuilder).
          //
          // Plug in custom inspector pages (see InspectorPlugin).
          plugins: const [],
          // Replace the default log card rendering completely.
          // logBuilder: (context, log) => MyCustomLogCard(log: log),
        ),
      ),
      home: const _HomePage(),
    );
  }
}

class _HomePage extends StatelessWidget {
  const _HomePage();

  @override
  Widget build(BuildContext context) {
    // All log methods are static on ISpect.logger. They all become no-ops
    // when kISpectEnabled is false, so feel free to scatter them in code.
    final logger = ISpect.logger;

    // Adapter packages (add the one(s) you need to pubspec.yaml):
    //   ispectify_dio    - Dio interceptor
    //   ispectify_http   - package:http interceptor
    //   ispectify_ws     - WebSocket logger
    //   ispectify_bloc   - Bloc.observer = ISpectBlocObserver()
    //   ispectify_riverpod - ProviderObserver = ISpectRiverpodObserver()
    //   ispectify_db     - Database tracing (Hive, SharedPreferences, …)

    return Scaffold(
      appBar: AppBar(title: const Text('ISpect Quick Start')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          const _SectionTitle('Log levels'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                key: const ValueKey('log_info_button'),
                onPressed: () => logger.info('Hello from ISpect!'),
                child: const Text('info'),
              ),
              FilledButton.tonal(
                onPressed: () => logger.good('Order placed successfully'),
                child: const Text('good'),
              ),
              FilledButton.tonal(
                onPressed: () => logger.warning('Cache nearly full'),
                child: const Text('warning'),
              ),
              FilledButton.tonal(
                onPressed: () => logger.debug('Reached checkout step 2'),
                child: const Text('debug'),
              ),
              FilledButton.tonal(
                key: const ValueKey('log_error_button'),
                onPressed: () => logger.error(
                  'Something went wrong',
                  exception: StateError('Demo error'),
                  stackTrace: StackTrace.current,
                ),
                child: const Text('error'),
              ),
              FilledButton.tonal(
                onPressed: () => logger.critical('Payment gateway unreachable'),
                child: const Text('critical'),
              ),
              FilledButton.tonal(
                onPressed: () => logger.route('/home → /details'),
                child: const Text('route'),
              ),
              FilledButton.tonal(
                onPressed: () => logger.track(
                  'sign_in_tapped',
                  event: 'ui',
                  analytics: 'amplitude',
                  parameters: const {'screen': 'home'},
                ),
                child: const Text('track'),
              ),
              FilledButton.tonal(
                onPressed: () => _demoHandledException(logger),
                child: const Text('handle'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const _SectionTitle('Tools'),
          OutlinedButton.icon(
            key: const ValueKey('open_json_viewer_button'),
            onPressed: () => _openJsonViewer(context),
            icon: const Icon(Icons.data_object),
            label: const Text('Open JSON viewer'),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('Drive the panel from code'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => ISpect.read(context).toggleISpect(),
                icon: const Icon(Icons.visibility),
                label: const Text('Toggle panel'),
              ),
              OutlinedButton.icon(
                onPressed: () =>
                    ISpect.read(context).togglePerformanceTracking(),
                icon: const Icon(Icons.speed),
                label: const Text('Toggle FPS overlay'),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  final scope = ISpect.read(context);
                  final next = scope.options.locale.languageCode == 'en'
                      ? const Locale('ru')
                      : const Locale('en');
                  scope.options = scope.options.copyWith(locale: next);
                },
                icon: const Icon(Icons.translate),
                label: const Text('Switch ISpect locale'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const _SectionTitle('Inside the panel'),
          // Screenshots and replays cover text. This help is static, so it may
          // be shown in them.
          const ISpectMask(
            masked: false,
            child: Text(
              'Tap the floating ISpect button to open the panel:\n'
              '• Logs - filter, search, steps, export, import, share.\n'
              '• Report a bug - a session file with your description, sent '
              'through onShare.\n'
              '• Tools - flags, display settings, storage, links and network '
              'rules.\n'
              '• HTTP composer (api icon) - replay or craft a request; the '
              '"attach file" control appears because onPickComposerFile is '
              'set.\n'
              '• Performance, widget inspector, color picker.',
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('Hidden from screenshots'),
          // The whole region is one box in screenshots and replays.
          const ISpectMask(
            child: Card(
              child: ListTile(
                leading: Icon(Icons.account_balance_wallet),
                title: Text('Demo balance'),
                subtitle: Text('1,234.56'),
              ),
            ),
          ),
          // Other logger methods: verbose / provider / print / log / logData.
        ],
      ),
    );
  }

  void _demoHandledException(ISpectLogger logger) {
    try {
      throw const FormatException('Malformed payload');
    } catch (e, st) {
      logger.handle(exception: e, stackTrace: st, message: 'Parse failed');
    }
  }

  void _openJsonViewer(BuildContext context) {
    const sample = <String, dynamic>{
      'user': {
        'id': 42,
        'name': 'Ada Lovelace',
        'roles': ['admin', 'editor'],
        'active': true,
      },
      'orders': [
        {'id': 'A-1', 'total': 19.99},
        {'id': 'A-2', 'total': 4.50},
      ],
      'meta': {
        'version': '5.2.0',
        'nested': {
          'deep': {'value': null}
        }
      },
    };
    JsonScreen(data: sample).push(context);
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleMedium,
      ),
    );
  }
}
