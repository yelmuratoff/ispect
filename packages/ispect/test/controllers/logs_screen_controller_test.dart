import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/controllers/logs_screen_controller.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('LogsScreenController', () {
    late ISpectViewController view;
    late ScrollController scroll;
    late FocusNode focus;
    late LogsScreenController screen;
    var rows = <String, int>{};

    setUp(() {
      view = ISpectViewController();
      scroll = ScrollController();
      focus = FocusNode();
      screen = LogsScreenController(
        logsViewController: view,
        logsScrollController: scroll,
        searchFocusNode: focus,
        rowOf: (logId) => rows[logId],
        onStateChanged: () {},
      );
    });

    tearDown(() {
      screen.dispose();
      focus.dispose();
      scroll.dispose();
      view.dispose();
    });

    ISpectLogData log(String id, ISpectLogType type) =>
        ISpectLogData('message $id', id: id, key: type.key);

    Iterable<String> visibleIds(List<ISpectLogData> logs) {
      view.onDataChanged();
      return view.applyCurrentFilters(logs).map((log) => log.id);
    }

    test('a type that appears after hiding another stays visible', () {
      final before = [
        log('I', ISpectLogType.info),
        log('W', ISpectLogType.warning),
      ];
      screen.handleTypeFilter(ISpectLogType.info.key, LogTypeFilterAction.hide);

      final after = [...before, log('E', ISpectLogType.error)];

      expect(visibleIds(after), ['W', 'E']);
    });

    test('hiding the only present type hides its entries', () {
      final logs = [
        log('I1', ISpectLogType.info),
        log('I2', ISpectLogType.info),
      ];

      screen.handleTypeFilter(ISpectLogType.info.key, LogTypeFilterAction.hide);

      expect(visibleIds(logs), isEmpty);
    });

    test('show only narrows the list to that type', () {
      final logs = [
        log('I', ISpectLogType.info),
        log('W', ISpectLogType.warning),
      ];

      screen.handleTypeFilter(
        ISpectLogType.warning.key,
        LogTypeFilterAction.showOnly,
      );

      expect(visibleIds(logs), ['W']);
    });

    test('selecting a hidden type again shows it', () {
      final logs = [
        log('I', ISpectLogType.info),
        log('W', ISpectLogType.warning),
      ];
      screen.handleTypeFilter(ISpectLogType.info.key, LogTypeFilterAction.hide);

      view.handleLogTypeKeyFilterToggle(
        ISpectLogType.info.key,
        isSelected: true,
      );

      expect(visibleIds(logs), ['I', 'W']);
      expect(view.filter.logTypeKeys, isEmpty);
    });

    test('clearing all filters shows a hidden type again', () {
      final logs = [
        log('I', ISpectLogType.info),
        log('W', ISpectLogType.warning),
      ];
      screen.handleTypeFilter(ISpectLogType.info.key, LogTypeFilterAction.hide);

      view.clearAllFilters();

      expect(visibleIds(logs), ['I', 'W']);
    });

    test('column sorting follows a different input list', () {
      view.toggleSort(LogSortColumn.type);
      final first = [
        log('W', ISpectLogType.warning),
        log('I', ISpectLogType.info),
      ];
      final second = [
        log('E', ISpectLogType.error),
        log('D', ISpectLogType.debug),
      ];

      screen.applySortingIfNeeded(first);

      expect(screen.applySortingIfNeeded(second).map((e) => e.id), ['D', 'E']);
    });

    test('new logs are reported only when a row shows them', () {
      final first = log('1', ISpectLogType.info);
      final hidden = log('2', ISpectLogType.debug);
      final shown = log('3', ISpectLogType.info);
      rows = {'1': 0};
      screen
        ..checkForNewLogs([first], onMount: () {})
        ..checkForNewLogs([first, hidden], onMount: () {});
      expect(screen.hasNewLogs.value, isFalse);

      rows = {'1': 1, '3': 0};
      screen.checkForNewLogs([first, hidden, shown], onMount: () {});

      expect(screen.hasNewLogs.value, isTrue);
    });
  });
}
