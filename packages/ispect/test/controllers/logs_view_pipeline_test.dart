import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/services/repeated_logs_service.dart';
import 'package:ispect/src/common/utils/severity_bar.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/controllers/logs_screen_controller.dart';
import 'package:ispect/src/features/log_viewer/controllers/logs_view_pipeline.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/http_logs.dart';

void main() {
  late ISpectViewController view;
  late ScrollController scroll;
  late FocusNode focus;
  late LogsScreenController screen;
  late LogsViewPipeline pipeline;

  setUp(() {
    view = ISpectViewController();
    scroll = ScrollController();
    focus = FocusNode();
    screen = LogsScreenController(
      logsViewController: view,
      logsScrollController: scroll,
      searchFocusNode: focus,
      rowOf: (_) => null,
      onStateChanged: () {},
    );
    pipeline = LogsViewPipeline(screen: screen);
  });

  tearDown(() {
    screen.dispose();
    focus.dispose();
    scroll.dispose();
    view.dispose();
  });

  ISpectLogData plain(
    String id, {
    String? message,
    String? key,
    LogLevel level = LogLevel.info,
  }) => ISpectLogData(
    message ?? 'message $id',
    id: id,
    key: key ?? ISpectLogType.info.key,
    logLevel: level,
  );

  List<ISpectLogData> transaction(int index) {
    final additionalData = <String, dynamic>{
      TraceKeys.category: TraceCategoryIds.network,
      TraceKeys.meta: <String, dynamic>{'requestId': 'request-$index'},
    };
    return [
      ISpectLogData(
        'request $index',
        id: 'REQUEST-$index',
        key: ISpectLogType.httpRequest.key,
        additionalData: additionalData,
      ),
      ISpectLogData(
        'response $index',
        id: 'RESPONSE-$index',
        key: ISpectLogType.httpResponse.key,
        additionalData: additionalData,
      ),
    ];
  }

  Iterable<String> ids(Iterable<ISpectLogData> logs) => logs.map((e) => e.id);

  test('flat list maps ids to rows and inverts them when the order flips', () {
    view.toggleGroupHttpLogs();
    final logs = [plain('A'), plain('B'), plain('C')];

    var state = pipeline.compute(logs);

    expect(state.grouped, isNull);
    expect(state.isReversed, isTrue);
    expect(state.idToVisualIndex, {'C': 0, 'B': 1, 'A': 2});

    view.toggleLogOrder();
    state = pipeline.compute(logs);

    expect(state.isReversed, isFalse);
    expect(state.idToVisualIndex, {'A': 0, 'B': 1, 'C': 2});
    expect(pipeline.visualIndexOf('C'), 2);
  });

  test('grouped list maps request and response ids to the same row', () {
    view.toggleLogOrder();
    final logs = [plain('A'), ...transaction(1)];

    final state = pipeline.compute(logs);

    expect(state.grouped, hasLength(2));
    expect(state.idToVisualIndex, {'A': 0, 'REQUEST-1': 1, 'RESPONSE-1': 1});
  });

  test('a type filter keeps HTTP transactions grouped and whole', () {
    final logs = [
      plain('A'),
      ...transaction(1),
      ...transaction(2),
      transaction(3).first,
    ];
    view.setOnlyLogTypeKey(ISpectLogType.httpResponse.key);

    final state = pipeline.compute(logs);

    expect(ids(state.filtered), ['RESPONSE-1', 'RESPONSE-2']);
    final rows = state.grouped!.cast<NetworkTransaction>();
    expect(rows.map((tx) => tx.request.id), ['REQUEST-1', 'REQUEST-2']);
    expect(rows.map((tx) => tx.response?.id), ['RESPONSE-1', 'RESPONSE-2']);
    expect(state.idToVisualIndex, {
      'REQUEST-2': 0,
      'RESPONSE-2': 0,
      'REQUEST-1': 1,
      'RESPONSE-1': 1,
    });
  });

  test('a type filter stays flat while grouping is off', () {
    view
      ..toggleGroupHttpLogs()
      ..setOnlyLogTypeKey(ISpectLogType.httpResponse.key);

    final state = pipeline.compute([plain('A'), ...transaction(1)]);

    expect(state.grouped, isNull);
    expect(ids(state.sorted), ['RESPONSE-1']);
  });

  test('search in filter mode keeps a matched transaction whole', () {
    view
      ..searchMode = SearchMode.filter
      ..searchByCorrelationId('response 2');

    final state = pipeline.compute([...transaction(1), ...transaction(2)]);

    expect(ids(state.filtered), ['RESPONSE-2']);
    final row = state.grouped!.single as NetworkTransaction;
    expect(row.request.id, 'REQUEST-2');
    expect(row.response?.id, 'RESPONSE-2');
  });

  test('an unchanged snapshot reuses the visual index map', () {
    final logs = [plain('A'), plain('B')];

    final first = pipeline.compute(logs);
    final second = pipeline.compute(logs);

    expect(identical(first.idToVisualIndex, second.idToVisualIndex), isTrue);
  });

  test('a filter change rebuilds the visual index map', () {
    final logs = [
      plain('A'),
      plain('B', key: ISpectLogType.warning.key, level: LogLevel.warning),
    ];
    final before = pipeline.compute(logs);

    view.setOnlyLogTypeKey(ISpectLogType.warning.key);
    final after = pipeline.compute(logs);

    expect(identical(before.idToVisualIndex, after.idToVisualIndex), isFalse);
    expect(ids(after.filtered), ['B']);
    expect(after.idToVisualIndex, {'B': 0});
    expect(after.isFiltered, isTrue);
  });

  test('highlight mode keeps every entry and orders matches visually', () {
    view
      ..toggleGroupHttpLogs()
      ..searchByCorrelationId('needle');
    final logs = [
      plain('N1', message: 'needle one'),
      plain('O', message: 'other'),
      plain('N2', message: 'needle two'),
    ];

    final state = pipeline.compute(logs);

    expect(state.isHighlightMode, isTrue);
    expect(state.isFiltered, isFalse);
    expect(ids(state.filtered), ['N1', 'O', 'N2']);
    expect(ids(state.searchMatches!), ['N2', 'N1']);

    final again = pipeline.compute(logs);
    expect(identical(state.searchMatches, again.searchMatches), isTrue);
  });

  test('highlight mode counts a grouped transaction as one match', () {
    view.searchByCorrelationId('request-');
    final logs = [
      plain('N', message: 'request-free note'),
      ...transaction(1),
      plain('O', message: 'other'),
      ...transaction(2),
    ];

    final state = pipeline.compute(logs);

    expect(state.grouped, hasLength(4));
    expect(ids(state.searchMatches!), ['REQUEST-2', 'REQUEST-1', 'N']);

    final again = pipeline.compute(logs);
    expect(identical(state.searchMatches, again.searchMatches), isTrue);
  });

  test('toggling grouping recounts matches for the same snapshot', () {
    view.searchByCorrelationId('request-');
    final logs = [...transaction(1), ...transaction(2)];

    expect(pipeline.compute(logs).searchMatches, hasLength(2));

    view.toggleGroupHttpLogs();
    expect(pipeline.compute(logs).searchMatches, hasLength(4));

    view.toggleGroupHttpLogs();
    expect(pipeline.compute(logs).searchMatches, hasLength(2));
  });

  test('filter mode narrows the list to matches and reports no highlights', () {
    view
      ..toggleGroupHttpLogs()
      ..searchMode = SearchMode.filter
      ..searchByCorrelationId('needle');
    final logs = [
      plain('N1', message: 'needle one'),
      plain('O', message: 'other'),
      plain('N2', message: 'needle two'),
    ];

    final state = pipeline.compute(logs);

    expect(state.isHighlightMode, isFalse);
    expect(state.searchMatches, isNull);
    expect(ids(state.filtered), ['N1', 'N2']);
    expect(state.isFiltered, isTrue);
    expect(state.totalCount, 3);
  });

  group('header counts', () {
    final logs = [
      plain('A'),
      plain('E', key: ISpectLogType.error.key, level: LogLevel.error),
      plain('W', key: ISpectLogType.warning.key, level: LogLevel.warning),
    ];

    test('follow the selected log types while chips keep the raw keys', () {
      view.setOnlyLogTypeKey(ISpectLogType.error.key);

      final state = pipeline.compute(logs);

      expect(state.headerCounts, (total: 1, errors: 1, warnings: 0));
      expect(state.logTypeKeys.counts[ISpectLogType.warning.key], 1);
      expect(ids(state.filtered), ['E']);
    });

    test('drop a type hidden for the session', () {
      view.hideLogTypeKey(ISpectLogType.error.key);

      final state = pipeline.compute(logs);

      expect(state.headerCounts, (total: 2, errors: 0, warnings: 1));
      expect(state.headerCounts.total, state.filtered.length);
    });

    test('ignore a highlight search query', () {
      view.searchByCorrelationId('message W');

      final state = pipeline.compute(logs);

      expect(state.isHighlightMode, isTrue);
      expect(state.headerCounts, (total: 3, errors: 1, warnings: 1));
    });

    test('pick up appended logs after a filter change', () {
      view.hideLogTypeKey(ISpectLogType.warning.key);
      pipeline.compute(logs);
      final appended = [
        ...logs,
        plain('E2', key: ISpectLogType.error.key, level: LogLevel.error),
      ];

      final state = pipeline.compute(appended);

      expect(state.headerCounts, (total: 3, errors: 2, warnings: 0));
    });
  });

  group('severity filter', () {
    final logs = [
      plain('A'),
      plain('E', key: ISpectLogType.error.key, level: LogLevel.error),
      ISpectLogData(
        'failed trace',
        id: 'T',
        key: ISpectLogType.info.key,
        additionalData: const {TraceKeys.success: false},
      ),
      plain('W', key: ISpectLogType.warning.key, level: LogLevel.warning),
    ];

    test('lists exactly the logs the header counts as errors', () {
      view.toggleSeverityFilter(LogSeverity.error);

      final state = pipeline.compute(logs);

      expect(ids(state.filtered), ['E', 'T']);
      expect(state.filtered, hasLength(state.headerCounts.errors));
    });

    test('keeps the header counts while the list is narrowed', () {
      view.toggleSeverityFilter(LogSeverity.warning);

      final state = pipeline.compute(logs);

      expect(ids(state.filtered), ['W']);
      expect(state.headerCounts, (total: 4, errors: 2, warnings: 1));
    });

    test('narrows the list in filter search mode too', () {
      view
        ..searchMode = SearchMode.filter
        ..toggleSeverityFilter(LogSeverity.error);

      final state = pipeline.compute(logs);

      expect(ids(state.filtered), ['E', 'T']);
    });

    test('keeps only errors that also match a filtering search', () {
      view
        ..searchMode = SearchMode.filter
        ..toggleSeverityFilter(LogSeverity.error)
        ..searchByCorrelationId('failed trace');

      final state = pipeline.compute(logs);

      expect(ids(state.filtered), ['T']);
    });

    test('highlights search matches only among the narrowed logs', () {
      view
        ..toggleSeverityFilter(LogSeverity.error)
        ..searchByCorrelationId('message');

      final state = pipeline.compute(logs);

      expect(ids(state.filtered), ['E', 'T']);
      expect(ids(state.searchMatches!), ['E']);
    });

    test('switches to the other severity when it is picked', () {
      view.toggleSeverityFilter(LogSeverity.error);
      pipeline.compute(logs);
      view.toggleSeverityFilter(LogSeverity.warning);

      final state = pipeline.compute(logs);

      expect(view.severityFilter, LogSeverity.warning);
      expect(ids(state.filtered), ['W']);
    });

    test('restores every log when the same severity is picked again', () {
      view.toggleSeverityFilter(LogSeverity.error);
      pipeline.compute(logs);
      view.toggleSeverityFilter(LogSeverity.error);

      final state = pipeline.compute(logs);

      expect(view.severityFilter, isNull);
      expect(ids(state.filtered), ['A', 'E', 'T', 'W']);
    });

    test('combines with a selected log type', () {
      view
        ..setOnlyLogTypeKey(ISpectLogType.info.key)
        ..toggleSeverityFilter(LogSeverity.error);

      final state = pipeline.compute(logs);

      expect(ids(state.filtered), ['T']);
    });

    test('is dropped by clearing search and filters', () {
      view.toggleSeverityFilter(LogSeverity.error);
      expect(view.hasClearableFilters, isTrue);

      view.clearSearchAndFilters();
      final state = pipeline.compute(logs);

      expect(view.severityFilter, isNull);
      expect(view.hasClearableFilters, isFalse);
      expect(ids(state.filtered), ['A', 'E', 'T', 'W']);
    });

    test('applies to logs appended while the list is narrowed', () {
      view.toggleSeverityFilter(LogSeverity.error);
      pipeline.compute(logs);
      view.onDataChanged();

      final state = pipeline.compute([
        ...logs,
        plain('E2', key: ISpectLogType.error.key, level: LogLevel.error),
        plain('B'),
      ]);

      expect(ids(state.filtered), ['E', 'T', 'E2']);
    });
  });

  group('repeated logs', () {
    List<Object> rowsOf(LogsViewState state) => [
      for (final row in state.grouped ?? state.sorted)
        switch (row) {
          final RepeatedLogs repeats => ids(repeats.entries).toList(),
          final ISpectLogData log => log.id,
          final NetworkTransaction tx => tx.request.id,
          _ => row,
        },
    ];

    test('only neighbours fold into one row', () {
      final state = pipeline.compute([
        plain('A', message: 'x'),
        plain('B', message: 'x'),
        plain('C', message: 'y'),
        plain('D', message: 'x'),
      ]);

      expect(rowsOf(state), [
        ['A', 'B'],
        'C',
        'D',
      ]);
      expect(state.idToVisualIndex, {'D': 0, 'C': 1, 'A': 2, 'B': 2});
      expect(state.totalCount, 4);
      expect(state.filtered, hasLength(4));
      expect(state.headerCounts.total, 4);
    });

    test('a different type, level, exception, trace or slow flag breaks the '
        'run', () {
      ISpectLogData log({
        String? id,
        Object? exception,
        StackTrace? stackTrace,
        Map<String, dynamic>? additionalData,
      }) => ISpectLogData(
        'x',
        id: id,
        key: ISpectLogType.info.key,
        logLevel: LogLevel.info,
        exception: exception,
        stackTrace: stackTrace,
        additionalData: additionalData,
      );

      final variants = {
        'level': plain('level', message: 'x', level: LogLevel.warning),
        'type': plain('type', message: 'x', key: ISpectLogType.debug.key),
        'exception': log(exception: const FormatException('bad')),
        'trace': log(stackTrace: StackTrace.fromString('#0 main')),
        'slow': log(additionalData: {TraceKeys.slow: true}),
      };

      expect(pipeline.compute([log(id: 'A'), log(id: 'B')]).rowCount, 1);
      for (final MapEntry(key: name, value: variant) in variants.entries) {
        final state = pipeline.compute([log(), variant]);
        expect(state.rowCount, 2, reason: name);
      }
    });

    int rowsAfter(List<void Function(ISpectLogger logger)> emit) {
      final logger = ISpectLogger(
        options: ISpectLoggerOptions(useConsoleLogs: false),
      );
      for (final log in emit) {
        log(logger);
      }
      expect(logger.history, hasLength(emit.length));
      return pipeline.compute(logger.history).rowCount;
    }

    void Function(ISpectLogger) insert({
      Object? error,
      Duration? duration,
      String? correlationId,
    }) =>
        (logger) => logger.trace(
          category: dbCategory,
          source: 'sqlite',
          operation: 'insert',
          target: 'users',
          duration: duration,
          correlationId: correlationId,
          error: error,
        );

    void Function(ISpectLogger) frame(String text, {int received = 1}) =>
        (logger) => logger.wsReceive(
          source: 'ws',
          operation: 'receive',
          target: 'wss://example.com/chat',
          meta: {
            NetworkJsonKeys.data: text,
            NetworkJsonKeys.metrics: {'received': received},
          },
        );

    test('logs that captured different data keep their own rows', () {
      void Function(ISpectLogger) opened(int item) =>
          (logger) => logger.track(
            'shop',
            event: 'open_product',
            parameters: {'item': item},
          );

      expect(rowsAfter([opened(1), opened(2)]), 2);
      expect(rowsAfter([opened(1), opened(1)]), 1);
      expect(rowsAfter([frame('join'), frame('hi')]), 2);
      expect(
        rowsAfter([
          insert(error: const FormatException('disk is full')),
          insert(error: const FormatException('no such table')),
        ]),
        2,
      );
    });

    test('timings, correlation ids and socket counters do not break a run', () {
      expect(
        rowsAfter([
          insert(
            duration: const Duration(milliseconds: 3),
            correlationId: 'first',
          ),
          insert(
            duration: const Duration(milliseconds: 9),
            correlationId: 'second',
          ),
        ]),
        1,
      );
      expect(rowsAfter([frame('ping'), frame('ping', received: 2)]), 1);
    });

    test('identical HTTP logs keep their own rows', () {
      view.toggleGroupHttpLogs();
      ISpectLogData request(String id) =>
          plain(id, message: 'GET /me', key: ISpectLogType.httpRequest.key);

      final state = pipeline.compute([request('A'), request('B')]);

      expect(state.rowCount, 2);
    });

    test('folding also works while HTTP grouping is off', () {
      view.toggleGroupHttpLogs();

      final state = pipeline.compute([
        plain('A', message: 'x'),
        plain('B', message: 'x'),
      ]);

      expect(rowsOf(state), [
        ['A', 'B'],
      ]);
    });

    test('the toggle, custom rows and a column sort keep logs apart', () {
      final logs = [plain('A', message: 'x'), plain('B', message: 'x')];

      expect(pipeline.compute(logs).rowCount, 1);
      expect(pipeline.compute(logs, hasCustomRows: true).rowCount, 2);

      view.toggleSort(LogSortColumn.message);
      expect(pipeline.compute(logs).rowCount, 2);

      view.toggleSort(LogSortColumn.time);
      expect(pipeline.compute(logs).rowCount, 1);
      view.toggleGroupRepeatedLogs();
      expect(pipeline.compute(logs).rowCount, 2);
    });

    test('a new repeat joins the row already on screen', () {
      final logs = [plain('A', message: 'x'), plain('B', message: 'x')];
      pipeline.compute(logs);

      final state = pipeline.compute([...logs, plain('C', message: 'x')]);

      expect(rowsOf(state), [
        ['A', 'B', 'C'],
      ]);
      expect(state.idToVisualIndex, {'A': 0, 'B': 0, 'C': 0});
    });

    test('search counts a folded row once', () {
      view.searchByCorrelationId('timeout');

      final state = pipeline.compute([
        plain('A', message: 'timeout'),
        plain('B', message: 'timeout'),
        plain('C', message: 'other'),
        plain('D', message: 'timeout'),
      ]);

      expect(state.searchMatches, hasLength(2));
    });
  });

  group('repeated requests', () {
    List<int> runsOf(LogsViewState state) => [
      for (final row in state.grouped!)
        if (row is RepeatedRequests) row.count else 1,
    ];

    test(
      'successful reads in a row share one row with their duration span',
      () {
        final state = pipeline.compute([
          ...httpLogs('A', durationMs: 48),
          ...httpLogs('B', durationMs: 310),
          ...httpLogs('C', durationMs: 90),
        ]);

        final repeats = state.grouped!.single as RepeatedRequests;
        expect(repeats.count, 3);
        expect(repeats.latest.request.id, 'REQUEST-C');
        expect(repeats.durationRange, (
          shortest: const Duration(milliseconds: 48),
          longest: const Duration(milliseconds: 310),
        ));
        expect(state.idToVisualIndex.values.toSet(), {0});
        expect(state.idToVisualIndex, hasLength(6));
      },
    );

    test('a write, a failure, a slow or a different request stands alone', () {
      final variants = {
        'write': (String id) => httpLogs(id, method: 'POST'),
        'client error': (String id) => httpLogs(id, statusCode: 404),
        'at the slow threshold': (String id) => httpLogs(id, durationMs: 1000),
        'marked slow': (String id) => httpLogs(id, slow: true),
        'pending': (String id) => [httpLogs(id).first],
      };
      for (final MapEntry(key: name, value: build) in variants.entries) {
        final state = pipeline.compute([...build('A'), ...build('B')]);
        expect(runsOf(state), [1, 1], reason: name);
      }

      expect(runsOf(pipeline.compute([...httpLogs('A'), ...httpLogs('B')])), [
        2,
      ]);
      expect(
        runsOf(
          pipeline.compute([
            ...httpLogs('A'),
            ...httpLogs('B', url: 'https://api.example.com/v1/profile'),
          ]),
        ),
        [1, 1],
      );
      expect(
        runsOf(
          pipeline.compute([
            ...httpLogs('A'),
            ...httpLogs('B', statusCode: 304),
          ]),
        ),
        [1, 1],
      );
    });

    test('a request that brought a different body stands alone', () {
      final logs = [
        ...httpLogs('A', body: {'state': 'pending'}),
        ...httpLogs('B', body: {'state': 'pending'}),
        ...httpLogs('C', body: {'state': 'paid'}),
      ];

      expect(runsOf(pipeline.compute(logs)), unorderedEquals([2, 1]));
    });

    test('a request joins the run once its response arrives', () {
      final first = httpLogs('A');
      final second = httpLogs('B');

      expect(runsOf(pipeline.compute([...first, second.first])), [1, 1]);
      expect(runsOf(pipeline.compute([...first, ...second])), [2]);
    });

    test('search counts a folded row once', () {
      view.searchByCorrelationId('orders');

      final state = pipeline.compute([
        ...httpLogs('A'),
        ...httpLogs('B'),
        plain('C'),
      ]);

      expect(state.searchMatches, hasLength(1));
    });
  });

  group('time gaps', () {
    final start = DateTime(2026, 1, 1, 12);
    ISpectLogData at(String id, Duration offset, {String? message}) =>
        ISpectLogData(
          message ?? id,
          id: id,
          key: ISpectLogType.info.key,
          time: start.add(offset),
        );

    test('sit on the lower row in both orders', () {
      final logs = [
        at('A', Duration.zero),
        at('B', const Duration(seconds: 9)),
        at('C', const Duration(seconds: 19)),
        at('D', const Duration(minutes: 5)),
      ];

      expect(pipeline.compute(logs).timeGaps, {
        2: const Duration(seconds: 10),
        1: const Duration(minutes: 4, seconds: 41),
      });

      view.toggleLogOrder();
      expect(pipeline.compute(logs).timeGaps, {
        2: const Duration(seconds: 10),
        3: const Duration(minutes: 4, seconds: 41),
      });
    });

    test('count from the end of a folded run and a whole transaction', () {
      final state = pipeline.compute([
        ...httpLogs('A', time: start, durationMs: 20000),
        at('B', const Duration(seconds: 25), message: 'x'),
        at('C', const Duration(seconds: 60), message: 'x'),
        at('D', const Duration(seconds: 65)),
      ]);

      expect(state.rowCount, 3);
      expect(state.timeGaps, isEmpty);
    });

    test('ignore a log recorded out of order', () {
      final state = pipeline.compute([
        at('A', const Duration(seconds: 30)),
        at('B', Duration.zero),
        at('C', const Duration(seconds: 32)),
      ]);

      expect(state.timeGaps, isEmpty);
    });

    test('disappear with a column sort or custom rows', () {
      final logs = [
        at('A', Duration.zero),
        at('B', const Duration(minutes: 1)),
      ];

      expect(pipeline.compute(logs).timeGaps, isNotEmpty);
      expect(pipeline.compute(logs, hasCustomRows: true).timeGaps, isEmpty);
      view.toggleSort(LogSortColumn.message);
      expect(pipeline.compute(logs).timeGaps, isEmpty);
    });
  });

  group('error navigation', () {
    ISpectLogData error(String id) =>
        plain(id, key: ISpectLogType.error.key, level: LogLevel.error);

    test('finds the next and previous error and wraps around', () {
      final state = pipeline.compute([
        plain('A'),
        error('B'),
        plain('C'),
        ...httpLogs('D', statusCode: 500),
        plain('E'),
      ]);

      expect(state.errorRowFrom(-1, forward: true), 1);
      expect(state.errorRowFrom(1, forward: true), 3);
      expect(state.errorRowFrom(3, forward: true), 1);
      expect(state.errorRowFrom(3, forward: false), 1);
      expect(state.errorRowFrom(0, forward: false), 3);
      expect(state.canJumpBetweenErrors, isTrue);
    });

    test('is off without errors and while one severity is shown', () {
      expect(pipeline.compute([plain('A')]).canJumpBetweenErrors, isFalse);
      expect(pipeline.compute(const []).errorRowFrom(-1, forward: true), null);

      final logs = [plain('A'), error('B')];
      expect(pipeline.compute(logs).canJumpBetweenErrors, isTrue);
      view.toggleSeverityFilter(LogSeverity.error);
      expect(pipeline.compute(logs).canJumpBetweenErrors, isFalse);
    });
  });
}
