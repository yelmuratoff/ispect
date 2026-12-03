import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/utils/severity_bar.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/controllers/logs_screen_controller.dart';
import 'package:ispect/src/features/log_viewer/controllers/logs_view_pipeline.dart';
import 'package:material_ui/material_ui.dart';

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
}
