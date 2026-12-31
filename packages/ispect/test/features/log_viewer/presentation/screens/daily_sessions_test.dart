import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/daily_sessions.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/day_launches_screen.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/session_logs_screen.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/last_launch_tile.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/fake_launch_end_source.dart';
import '../../../../helpers/pump_ispect.dart';

final class _FakeFileLogHistory implements FileLogHistory {
  _FakeFileLogHistory({
    this.dates = const [],
    this.failDates = false,
    this.failClear = false,
    this.failSize = false,
    this.failLogs = false,
  });

  List<DateTime> dates;
  bool failDates;
  bool gateDates = false;
  final List<Completer<List<DateTime>>> pendingDates = [];
  List<ISpectLogData> dayLogs = const [];
  Map<DateTime, List<ISpectLogData>>? logsByDate;
  bool gateLogs = false;
  final List<Completer<List<ISpectLogData>>> pendingLogs = [];
  final bool failClear;
  final bool failSize;
  bool failLogs;
  final List<ISpectLogData> _entries = [];

  @override
  List<ISpectLogData> get history => List.unmodifiable(_entries);

  @override
  void add(ISpectLogData data) => _entries.add(data);

  @override
  void clear() => _entries.clear();

  @override
  void dispose() => _entries.clear();

  @override
  Future<void> saveToDailyFile() async {}

  @override
  String get sessionDirectory => 'sessions';

  @override
  Future<List<DateTime>> getAvailableLogDates() async {
    if (failDates) throw Exception('dates unavailable');
    if (gateDates) {
      final pending = Completer<List<DateTime>>();
      pendingDates.add(pending);
      return pending.future;
    }
    return dates;
  }

  @override
  Future<int> getDateFileSize(DateTime date) async {
    if (failSize) throw Exception('size unavailable');
    return 2048;
  }

  @override
  Future<void> clearAllFileStorage() async {
    if (failClear) throw Exception('clear failed');
  }

  @override
  Future<List<ISpectLogData>> getLogsByDate(DateTime date) async {
    if (failLogs) throw Exception('session unreadable');
    if (gateLogs) {
      final pending = Completer<List<ISpectLogData>>();
      pendingLogs.add(pending);
      return pending.future;
    }
    return logsByDate?[date] ?? dayLogs;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _launchA = '01JAAAAAAAAAAAAAAAAAAAAAAA';
const _launchB = '01JBBBBBBBBBBBBBBBBBBBBBBB';

ISpectLogData _launchLog(
  String message, {
  required DateTime time,
  String? launchId,
  LogLevel? logLevel,
}) => ISpectLogData(
  message,
  time: time,
  logLevel: logLevel,
  additionalData: launchId == null ? null : {TraceKeys.sessionId: launchId},
);

Future<void> _chooseClearAll(WidgetTester tester) async {
  await tester.tap(find.byTooltip('More options'));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.tap(find.text('Clear all sessions'));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
  final session = DateTime(2024, 3, 2);
  late Directory cacheRoot;

  setUpAll(() {
    cacheRoot = Directory.systemTemp.createTempSync('ispect-sessions-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, (_) async => cacheRoot.path);
  });
  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, null);
    cacheRoot.deleteSync(recursive: true);
  });

  group('DailySessionsScreen day launches', () {
    late _FakeFileLogHistory history;

    setUp(() {
      ISpect.initialize(
        ISpectLogger.testing(
          options: ISpectLoggerOptions(useConsoleLogs: false),
        ),
      );
      history = _FakeFileLogHistory(dates: [session]);
    });
    tearDown(ISpect.dispose);

    List<ISpectLogData> twoLaunches() => [
      _launchLog('morning', time: DateTime(2024, 3, 2, 9), launchId: _launchA),
      _launchLog(
        'afternoon',
        time: DateTime(2024, 3, 2, 14),
        launchId: _launchB,
      ),
      _launchLog(
        'afternoon failed',
        time: DateTime(2024, 3, 2, 14, 5),
        launchId: _launchB,
        logLevel: LogLevel.error,
      ),
    ];

    Future<void> openDay(WidgetTester tester, {Locale? locale}) async {
      await tester.pumpWidget(
        appShell(DailySessionsScreen(history: history), locale: locale),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('02.03.2024'));
      await tester.pumpAndSettle();
    }

    testWidgets('lists the launches of a day newest first', (tester) async {
      history.dayLogs = twoLaunches();
      await openDay(tester);

      expect(find.byType(DayLaunchesScreen), findsOneWidget);
      expect(find.text('All launches'), findsOneWidget);
      expect(find.text('3 logs'), findsOneWidget);
      final afternoon = find.byKey(const ValueKey('ispect-launch-$_launchB'));
      final morning = find.byKey(const ValueKey('ispect-launch-$_launchA'));
      expect(
        tester.getTopLeft(afternoon).dy,
        lessThan(tester.getTopLeft(morning).dy),
      );
      expect(
        find.descendant(of: afternoon, matching: find.text('1 error')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('ispect-launch-all')),
          matching: find.text('1 error'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: morning, matching: find.textContaining('error')),
        findsNothing,
      );
    });

    testWidgets('opens only the logs of the chosen launch', (tester) async {
      history.dayLogs = twoLaunches();
      await openDay(tester);

      await tester.tap(find.byKey(const ValueKey('ispect-launch-$_launchA')));
      await tester.pumpAndSettle();

      final screen = tester.widget<SessionLogsScreen>(
        find.byType(SessionLogsScreen),
      );
      expect(screen.logs?.map((log) => log.message), ['morning']);
    });

    testWidgets('opens the whole day from all launches', (tester) async {
      history.dayLogs = twoLaunches();
      await openDay(tester);

      await tester.tap(find.byKey(const ValueKey('ispect-launch-all')));
      await tester.pumpAndSettle();

      final screen = tester.widget<SessionLogsScreen>(
        find.byType(SessionLogsScreen),
      );
      expect(screen.logs, hasLength(3));
    });

    testWidgets('opens the logs directly when the day has one launch', (
      tester,
    ) async {
      history.dayLogs = [
        _launchLog('only', time: DateTime(2024, 3, 2, 9), launchId: _launchA),
      ];
      await openDay(tester);

      expect(find.byType(DayLaunchesScreen), findsNothing);
      final screen = tester.widget<SessionLogsScreen>(
        find.byType(SessionLogsScreen),
      );
      expect(screen.logs?.map((log) => log.message), ['only']);
    });

    testWidgets('labels logs recorded without a launch ID', (tester) async {
      history.dayLogs = [
        _launchLog(
          'tracked',
          time: DateTime(2024, 3, 2, 9),
          launchId: _launchA,
        ),
        _launchLog('legacy', time: DateTime(2024, 3, 2, 8)),
      ];
      await openDay(tester);

      expect(
        find.descendant(
          of: find.byKey(const ValueKey('ispect-launch-unknown')),
          matching: find.text('Unknown launch'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('opens an empty log list for a day without logs', (
      tester,
    ) async {
      await openDay(tester);

      expect(find.byType(DayLaunchesScreen), findsNothing);
      final screen = tester.widget<SessionLogsScreen>(
        find.byType(SessionLogsScreen),
      );
      expect(screen.logs, isEmpty);
    });

    testWidgets('names launches in the active locale', (tester) async {
      history.dayLogs = [
        ...twoLaunches(),
        _launchLog('legacy', time: DateTime(2024, 3, 2, 8)),
      ];
      await openDay(tester, locale: const Locale('ru'));

      expect(find.text('Все запуски'), findsOneWidget);
      expect(find.text('Неизвестный запуск'), findsOneWidget);
    });

    testWidgets('stays on the day list and reports an unreadable day', (
      tester,
    ) async {
      history = _FakeFileLogHistory(dates: [session], failLogs: true);
      await openDay(tester);

      expect(find.byType(SessionLogsScreen), findsNothing);
      expect(find.byType(DayLaunchesScreen), findsNothing);
      expect(find.text('Failed to load session logs'), findsOneWidget);
    });

    testWidgets('lets the day be opened again after a failed read', (
      tester,
    ) async {
      history.failLogs = true;
      await openDay(tester);
      expect(
        find.descendant(
          of: find.byType(ListTile),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsNothing,
      );

      history.failLogs = false;
      await tester.tap(find.text('02.03.2024'));
      await tester.pumpAndSettle();

      expect(find.byType(SessionLogsScreen), findsOneWidget);
    });

    testWidgets('opens nothing when the list closes while a day loads', (
      tester,
    ) async {
      history.gateLogs = true;
      await tester.pumpWidget(appShell(DailySessionsScreen(history: history)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('02.03.2024'));
      await tester.pump();

      await tester.pumpWidget(appShell(const SizedBox.shrink()));
      history.pendingLogs.single.complete(twoLaunches());
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(SessionLogsScreen), findsNothing);
      expect(find.byType(DayLaunchesScreen), findsNothing);
    });

    testWidgets('ignores clear all while a day loads', (tester) async {
      history.gateLogs = true;
      await tester.pumpWidget(appShell(DailySessionsScreen(history: history)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('02.03.2024'));
      await tester.pump();

      await _chooseClearAll(tester);

      expect(find.byType(AlertDialog), findsNothing);
      history.pendingLogs.single.complete(const []);
      await tester.pumpAndSettle();
    });

    testWidgets('reads the day once when tapped again while it loads', (
      tester,
    ) async {
      history.gateLogs = true;
      await tester.pumpWidget(appShell(DailySessionsScreen(history: history)));
      await tester.pumpAndSettle();

      final day = find.text('02.03.2024');
      await tester.tap(day);
      await tester.pump();
      await tester.tap(day);
      await tester.pump();

      expect(history.pendingLogs, hasLength(1));
      expect(
        find.descendant(
          of: find.byType(ListTile),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );

      history.pendingLogs.single.complete(const []);
      await tester.pumpAndSettle();

      expect(find.byType(SessionLogsScreen), findsOneWidget);
    });
  });

  group('DailySessionsScreen', () {
    testWidgets('shows an error with retry when listing sessions fails', (
      tester,
    ) async {
      final history = _FakeFileLogHistory(failDates: true);
      await tester.pumpWidget(appShell(DailySessionsScreen(history: history)));
      await tester.pumpAndSettle();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Failed to load sessions'), findsOneWidget);

      history
        ..failDates = false
        ..dates = [session];
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Failed to load sessions'), findsNothing);
      expect(find.textContaining('2.0 KB'), findsOneWidget);
    });

    testWidgets('retry shows loading and starts a single reload', (
      tester,
    ) async {
      final history = _FakeFileLogHistory(failDates: true);
      await tester.pumpWidget(appShell(DailySessionsScreen(history: history)));
      await tester.pumpAndSettle();

      history
        ..failDates = false
        ..gateDates = true;
      await tester.tap(find.text('Retry'));
      await tester.pump();

      expect(find.text('Failed to load sessions'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(history.pendingDates, hasLength(1));

      history.pendingDates.single.complete([session]);
      await tester.pumpAndSettle();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.textContaining('2.0 KB'), findsOneWidget);
    });

    testWidgets('drops a refresh result that a newer refresh superseded', (
      tester,
    ) async {
      final history = _FakeFileLogHistory();
      await tester.pumpWidget(appShell(DailySessionsScreen(history: history)));
      await tester.pumpAndSettle();

      history.gateDates = true;
      await tester.tap(find.byIcon(Icons.refresh_rounded));
      await tester.tap(find.byIcon(Icons.refresh_rounded));
      await tester.pump();
      expect(history.pendingDates, hasLength(2));

      history.pendingDates[1].complete([session]);
      await tester.pump();
      history.pendingDates[0].complete([
        DateTime(2024, 3, 3),
        DateTime(2024, 2, 29),
      ]);
      await tester.pumpAndSettle();

      expect(find.textContaining('2.0 KB'), findsOneWidget);
    });

    testWidgets('keeps the sessions listed when clearing them fails', (
      tester,
    ) async {
      final history = _FakeFileLogHistory(dates: [session], failClear: true);
      await tester.pumpWidget(appShell(DailySessionsScreen(history: history)));
      await tester.pumpAndSettle();

      await _chooseClearAll(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Clear all sessions'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Failed to clear sessions'), findsOneWidget);
      expect(find.textContaining('2.0 KB'), findsOneWidget);
    });

    testWidgets('explains a listing failure in the active locale', (
      tester,
    ) async {
      final history = _FakeFileLogHistory(failDates: true);
      await tester.pumpWidget(
        appShell(
          DailySessionsScreen(history: history),
          locale: const Locale('ru'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Не удалось загрузить сессии'), findsOneWidget);
      expect(find.text('Повторить'), findsOneWidget);
    });

    testWidgets('names the failed clear in the error toast', (tester) async {
      final history = _FakeFileLogHistory(dates: [session], failClear: true);
      await tester.pumpWidget(appShell(DailySessionsScreen(history: history)));
      await tester.pumpAndSettle();

      await _chooseClearAll(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Clear all sessions'));
      await tester.pumpAndSettle();

      expect(find.text('Failed to clear sessions'), findsOneWidget);
    });

    testWidgets('stops showing loading when a file size cannot be read', (
      tester,
    ) async {
      final history = _FakeFileLogHistory(dates: [session], failSize: true);
      await tester.pumpWidget(appShell(DailySessionsScreen(history: history)));
      await tester.pumpAndSettle();

      expect(find.textContaining('Loading'), findsNothing);
    });
  });

  group('DailySessionsScreen last launch', skip: !kISpectEnabled, () {
    final dayBefore = DateTime(2024, 3);
    late ISpectLogger logger;
    late _FakeFileLogHistory history;
    late FakeLaunchEndSource source;

    final end = LaunchEnd(
      kind: LaunchEndKind.nativeCrash,
      startedAt: DateTime(2024, 3, 1, 23, 50),
      endedAt: DateTime(2024, 3, 2, 0, 10),
      launchId: _launchA,
      detail: 'SIGSEGV',
    );

    setUp(() {
      logger = ISpectLogger(
        options: ISpectLoggerOptions(useConsoleLogs: false),
      );
      ISpect.initialize(logger);
      history = _FakeFileLogHistory(dates: [dayBefore, session])
        ..logsByDate = {
          dayBefore: [
            _launchLog(
              'before midnight',
              time: DateTime(2024, 3, 1, 23, 55),
              launchId: _launchA,
            ),
          ],
          session: [
            _launchLog(
              'after midnight',
              time: DateTime(2024, 3, 2, 0, 5),
              launchId: _launchA,
            ),
            _launchLog(
              'next launch',
              time: DateTime(2024, 3, 2, 9),
              launchId: _launchB,
            ),
          ],
        };
      source = FakeLaunchEndSource(ends: [end], last: end);
    });
    tearDown(ISpect.dispose);

    Future<void> pumpSessions(
      WidgetTester tester, {
      ISpectOptions? options,
      ISpectTheme? theme,
    }) async {
      await tester.pumpWidget(
        appShell(
          DailySessionsScreen(history: history),
          options: options ?? ISpectOptions(launchEnds: source),
          theme: theme,
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows the reason, the detail and the local time', (
      tester,
    ) async {
      await pumpSessions(tester);

      for (final text in [
        'Last launch',
        'Crashed in native code',
        'SIGSEGV',
        '02.03.2024 00:10:00',
      ]) {
        expect(
          find.descendant(
            of: find.byType(LastLaunchTile),
            matching: find.text(text),
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('opens the logs of that launch across midnight', (
      tester,
    ) async {
      await pumpSessions(tester);

      await tester.tap(find.byType(LastLaunchTile));
      await tester.pumpAndSettle();

      final screen = tester.widget<SessionLogsScreen>(
        find.byType(SessionLogsScreen),
      );
      expect(screen.logs?.map((log) => log.message), [
        'before midnight',
        'after midnight',
      ]);
    });

    testWidgets('says when the logs are no longer stored', (tester) async {
      history.logsByDate = const {};
      await pumpSessions(tester);

      await tester.tap(find.byType(LastLaunchTile));
      await tester.pumpAndSettle();

      expect(find.byType(SessionLogsScreen), findsNothing);
      expect(
        find.text('The logs of this launch are no longer stored'),
        findsOneWidget,
      );
    });

    testWidgets('does not open an end without a launch ID', (tester) async {
      source.last = LaunchEnd(
        kind: LaunchEndKind.lowMemory,
        endedAt: DateTime(2024, 3, 2, 1),
      );
      await pumpSessions(tester);

      expect(find.text('Killed: low memory'), findsOneWidget);
      final tile = tester.widget<ListTile>(
        find.descendant(
          of: find.byType(LastLaunchTile),
          matching: find.byType(ListTile),
        ),
      );
      expect(tile.onTap, isNull);
    });

    testWidgets('shows no tile when the last launch ended well', (
      tester,
    ) async {
      source.last = null;
      await pumpSessions(tester);

      expect(find.byType(LastLaunchTile), findsNothing);
    });

    testWidgets('shows no tile without a source', (tester) async {
      await pumpSessions(tester, options: const ISpectOptions());

      expect(find.byType(LastLaunchTile), findsNothing);
    });

    testWidgets('shows the tile when no days are stored', (tester) async {
      history.dates = const [];
      await pumpSessions(tester);

      expect(find.byType(LastLaunchTile), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('marks the launch in the list of a day', (tester) async {
      await pumpSessions(tester);

      await tester.tap(find.text('02.03.2024'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const ValueKey('ispect-launch-$_launchA')),
          matching: find.text('Crashed in native code'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('ispect-launch-$_launchB')),
          matching: find.byType(LaunchEndReason),
        ),
        findsNothing,
      );
    });

    testWidgets('lists the only launch of a day when it ended badly', (
      tester,
    ) async {
      await pumpSessions(tester);

      await tester.tap(find.text('01.03.2024'));
      await tester.pumpAndSettle();

      expect(find.byType(DayLaunchesScreen), findsOneWidget);
      expect(find.byType(SessionLogsScreen), findsNothing);
    });

    testWidgets('works as before when the source throws', (tester) async {
      source.fails = true;
      await pumpSessions(tester);

      expect(find.byType(LastLaunchTile), findsNothing);
      expect(find.text('02.03.2024'), findsOneWidget);
      expect(
        logger.history.map((log) => log.message),
        contains('Failed to load how earlier launches ended'),
      );
    });

    testWidgets('forgets the reasons with all sessions', (tester) async {
      await pumpSessions(tester);

      await _chooseClearAll(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Clear all sessions'));
      await tester.pumpAndSettle();

      expect(source.clearCalls, 1);
      expect(find.byType(LastLaunchTile), findsNothing);
    });

    testWidgets('ignores an answer that arrives after it closed', (
      tester,
    ) async {
      final gate = Completer<void>();
      source.gate = gate;
      await pumpSessions(tester);

      await tester.pumpWidget(appShell(const SizedBox.shrink()));
      gate.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(LastLaunchTile), findsNothing);
    });

    for (final width in [360.0, 1200.0]) {
      for (final mode in [ISpectThemeMode.light, ISpectThemeMode.dark]) {
        testWidgets('fits $width px at 200% text in ${mode.name}', (
          tester,
        ) async {
          tester.view
            ..devicePixelRatio = 1
            ..physicalSize = Size(width, 800);
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

          await pumpSessions(tester, theme: ISpectTheme(themeMode: mode));

          expect(tester.takeException(), isNull);
          expect(find.byType(LastLaunchTile), findsOneWidget);
        });
      }
    }
  });

  group('SessionLogsScreen', () {
    tearDown(ISpect.dispose);

    testWidgets('reports a session that cannot be read', (tester) async {
      await ISpect.dispose();
      ISpect.initialize(
        ISpectLogger.testing(
          options: ISpectLoggerOptions(useConsoleLogs: false),
          history: _FakeFileLogHistory(failLogs: true),
        ),
      );

      await tester.pumpWidget(
        appShell(SessionLogsScreen(sessionDate: session)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Error'), findsOneWidget);
      expect(find.text('Failed to load session logs'), findsOneWidget);
    });

    testWidgets('reports an unreadable session in the active locale', (
      tester,
    ) async {
      await ISpect.dispose();
      ISpect.initialize(
        ISpectLogger.testing(
          options: ISpectLoggerOptions(useConsoleLogs: false),
          history: _FakeFileLogHistory(failLogs: true),
        ),
      );

      await tester.pumpWidget(
        appShell(
          SessionLogsScreen(sessionDate: session),
          locale: const Locale('ru'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Не удалось загрузить логи сессии'), findsOneWidget);
    });
  });

  group('DailySessionsScreen more menu', () {
    testWidgets('offers the sessions folder actions', (tester) async {
      await tester.pumpWidget(
        appShell(
          DailySessionsScreen(history: _FakeFileLogHistory()),
          options: ISpectOptions(onOpenFile: (_) async {}),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('More options'));
      await tester.pumpAndSettle();

      expect(find.text('Copy path'), findsOneWidget);
      expect(find.text('Open path'), findsOneWidget);
    });

    testWidgets('logs a failing host folder opener instead of throwing', (
      tester,
    ) async {
      final logger = ISpectLogger(
        options: ISpectLoggerOptions(useConsoleLogs: false),
      );
      ISpect.initialize(logger);
      addTearDown(ISpect.dispose);
      await tester.pumpWidget(
        appShell(
          DailySessionsScreen(history: _FakeFileLogHistory()),
          options: ISpectOptions(
            onOpenFile: (_) async => throw StateError('opener failed'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('More options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open path'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        logger.history.map((e) => e.message),
        contains('Failed to open the sessions folder'),
      );
    });

    testWidgets('is hidden without a file history', (tester) async {
      await tester.pumpWidget(
        appShell(const DailySessionsScreen(history: null)),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('More options'), findsNothing);
    });
  });
}
