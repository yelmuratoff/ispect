import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_scroll_indicators.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/logs_viewer_body.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/pump_ispect.dart';

const _phone = Size(400, 800);
const _desktop = Size(1200, 800);
const _pinnedHeadersExtent = 106;

final _start = DateTime(2026, 12, 31, 10);

ISpectLogData _log(int index) {
  final isError = index % 40 == 0;
  return ISpectLogData(
    'entry $index ${'lorem ipsum ' * (index * 7 % 23)}',
    id: 'LOG-$index',
    key: isError ? ISpectLogType.error.key : ISpectLogType.info.key,
    logLevel: isError ? LogLevel.error : LogLevel.info,
    time: _start.add(Duration(seconds: index)),
  );
}

List<ISpectLogData> _logs(int count, {int from = 0}) => [
  for (var index = from; index < count; index++) _log(index),
];

Iterable<ISpectLogData> _requests(int count) sync* {
  for (var index = 0; index < count; index++) {
    final data = <String, dynamic>{
      TraceKeys.category: TraceCategoryIds.network,
      TraceKeys.operation: 'GET',
      TraceKeys.target: 'https://api.example.com/items/$index',
      TraceKeys.meta: <String, dynamic>{'requestId': 'request-$index'},
    };
    for (final (part, type) in [
      ('REQUEST', ISpectLogType.httpRequest),
      ('RESPONSE', ISpectLogType.httpResponse),
    ]) {
      yield ISpectLogData(
        '$part $index',
        id: '$part-$index',
        key: type.key,
        time: _start.add(Duration(seconds: index)),
        additionalData: data,
      );
    }
  }
}

Finder _row(String logId) => find.byKey(ValueKey<String>(logId));

double _top(WidgetTester tester, String logId) =>
    tester.getTopLeft(_row(logId)).dy;

/// The topmost of [logIds] that starts below the pinned headers.
String _firstVisible(WidgetTester tester, Iterable<String> logIds) {
  final visible = [
    for (final id in logIds)
      if (_row(id).evaluate().isNotEmpty &&
          _top(tester, id) > _pinnedHeadersExtent)
        id,
  ];
  return visible.reduce((a, b) => _top(tester, a) < _top(tester, b) ? a : b);
}

void main() {
  Future<_ViewerState> pumpViewer(
    WidgetTester tester, {
    required List<ISpectLogData> logs,
    Size size = _phone,
    bool newestFirst = true,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(appShell(const _Viewer()));
    final viewer = tester.state<_ViewerState>(find.byType(_Viewer));
    if (!newestFirst) viewer.controller.toggleLogOrder();
    viewer.show(logs);
    await tester.pumpAndSettle();
    return viewer;
  }

  Iterable<String> ids(int count) => _logs(count).map((log) => log.id);

  bool isIndicatorShown(WidgetTester tester) {
    final rect = tester.getRect(find.byType(NewLogsIndicator));
    return rect.top >= 0 &&
        rect.bottom <= tester.view.physicalSize.height &&
        find.byType(NewLogsIndicator).hitTestable().evaluate().isNotEmpty;
  }

  for (final (name, size) in [('phone', _phone), ('desktop', _desktop)]) {
    testWidgets('new logs at the top leave the row being read in place on '
        '$name', (tester) async {
      final viewer = await pumpViewer(tester, logs: _logs(600), size: size);
      viewer.scroll.jumpTo(6000);
      await tester.pumpAndSettle();
      final id = _firstVisible(tester, ids(600));
      final top = _top(tester, id);

      for (final count in [601, 602, 640]) {
        viewer.show(_logs(count));
        await tester.pump();
        expect(_top(tester, id), moreOrLessEquals(top, epsilon: 0.01));
      }
      await tester.pumpAndSettle();

      expect(_top(tester, id), moreOrLessEquals(top, epsilon: 0.01));
    });

    testWidgets('new logs are announced and one tap away on $name', (
      tester,
    ) async {
      final viewer = await pumpViewer(tester, logs: _logs(600), size: size);
      expect(isIndicatorShown(tester), isFalse);
      viewer.scroll.jumpTo(6000);
      await tester.pumpAndSettle();

      viewer.show(_logs(601));
      await tester.pumpAndSettle();
      expect(isIndicatorShown(tester), isTrue);

      await tester.tap(find.byType(NewLogsIndicator));
      await tester.pumpAndSettle();
      expect(viewer.scroll.offset, 0);
      expect(_row('LOG-600').hitTestable(), findsWidgets);
      expect(isIndicatorShown(tester), isFalse);
    });

    testWidgets('the end of the list follows new logs on $name', (
      tester,
    ) async {
      final viewer = await pumpViewer(
        tester,
        logs: _logs(200),
        size: size,
        newestFirst: false,
      );
      viewer.scroll.jumpTo(viewer.scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();

      for (final count in [201, 202, 210]) {
        viewer.show(_logs(count));
        await tester.pumpAndSettle();
        expect(viewer.scroll.position.extentAfter, 0);
      }
      expect(isIndicatorShown(tester), isFalse);
    });
  }

  testWidgets('a log hidden by the filter is not announced', (tester) async {
    final viewer = await pumpViewer(tester, logs: _logs(600));
    viewer.controller.setOnlyLogTypeKey(ISpectLogType.info.key);
    await tester.pumpAndSettle();
    viewer.scroll.jumpTo(6000);
    await tester.pumpAndSettle();

    viewer.show(_logs(601));
    await tester.pumpAndSettle();
    expect(isIndicatorShown(tester), isFalse);

    viewer.show(_logs(602));
    await tester.pumpAndSettle();
    expect(isIndicatorShown(tester), isTrue);
  });

  testWidgets('a new log does not take over a drag at the newest edge', (
    tester,
  ) async {
    final viewer = await pumpViewer(tester, logs: _logs(600));
    final gesture = await tester.startGesture(const Offset(200, 600));
    await gesture.moveBy(const Offset(0, -20));
    await gesture.moveBy(const Offset(0, -20));
    await tester.pump();

    viewer.show(_logs(601));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.moveBy(const Offset(0, -300));
    await tester.pump();

    expect(viewer.scroll.offset, greaterThan(300));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(viewer.scroll.offset, greaterThan(300));
  });

  testWidgets('the row being read stays when the filter is cleared', (
    tester,
  ) async {
    final viewer = await pumpViewer(tester, logs: _logs(2000));
    viewer.controller.setOnlyLogTypeKey(ISpectLogType.error.key);
    await tester.pumpAndSettle();
    viewer.scroll.jumpTo(800);
    await tester.pumpAndSettle();
    final id = _firstVisible(tester, ids(2000));
    final top = _top(tester, id);

    viewer.controller.clearAllFilters();
    await tester.pumpAndSettle();

    expect(_top(tester, id), moreOrLessEquals(top, epsilon: 40));
  });

  testWidgets('each view returns to the row it was left at', (tester) async {
    final requests = _requests(200).toList();
    final viewer = await pumpViewer(tester, logs: requests);
    Iterable<String> requestIds() => [
      for (var index = 0; index < 200; index++) 'REQUEST-$index',
    ];
    viewer.scroll.jumpTo(5000);
    await tester.pumpAndSettle();
    final listRow = _firstVisible(tester, requestIds());
    final listTop = _top(tester, listRow);

    viewer.controller.setViewMode(LogsViewMode.timeline);
    await tester.pumpAndSettle();
    expect(viewer.scroll.offset, 0);
    viewer.scroll.jumpTo(3000);
    await tester.pumpAndSettle();
    final timelineRow = _firstVisible(tester, requestIds());
    final timelineTop = _top(tester, timelineRow);

    viewer.controller.setViewMode(LogsViewMode.list);
    await tester.pump();
    expect(_top(tester, listRow), moreOrLessEquals(listTop, epsilon: 0.01));
    await tester.pumpAndSettle();
    expect(_top(tester, listRow), moreOrLessEquals(listTop, epsilon: 0.01));

    viewer.controller.setViewMode(LogsViewMode.timeline);
    await tester.pumpAndSettle();
    expect(
      _top(tester, timelineRow),
      moreOrLessEquals(timelineTop, epsilon: 0.01),
    );
  });

  testWidgets('a window resize does not go back to a remembered row', (
    tester,
  ) async {
    final viewer = await pumpViewer(tester, logs: _logs(600));
    viewer.scroll.jumpTo(6000);
    await tester.pumpAndSettle();
    viewer.controller.setViewMode(LogsViewMode.steps);
    await tester.pumpAndSettle();
    viewer.controller.setViewMode(LogsViewMode.list);
    await tester.pumpAndSettle();
    viewer.scroll.jumpTo(0);
    await tester.pumpAndSettle();

    tester.view.physicalSize = _desktop;
    await tester.pumpAndSettle();

    expect(viewer.scroll.offset, 0);
    expect(_row('LOG-599').hitTestable(), findsWidgets);
  });

  testWidgets('a jump to an error lands on it while logs arrive', (
    tester,
  ) async {
    final viewer = await pumpViewer(tester, logs: _logs(600));
    viewer.scroll.jumpTo(6000);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsIdentifier('ispect-next-error'));
    await tester.pump(const Duration(milliseconds: 60));
    for (final count in [601, 603, 607]) {
      viewer.show(_logs(count));
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.pumpAndSettle();

    final errors = [
      for (var index = 0; index < 600; index += 40) 'LOG-$index',
    ].where((id) => _row(id).evaluate().isNotEmpty);
    expect(
      errors.map((id) => _top(tester, id)),
      contains(inInclusiveRange(150, 450)),
    );
  });
}

final class _Viewer extends StatefulWidget {
  const _Viewer();

  @override
  State<_Viewer> createState() => _ViewerState();
}

final class _ViewerState extends State<_Viewer> {
  final _searchFocusNode = FocusNode();
  final scroll = ScrollController();
  final controller = ISpectViewController();
  List<ISpectLogData> _shown = const [];

  void show(List<ISpectLogData> logs) => setState(() => _shown = logs);

  @override
  void dispose() {
    _searchFocusNode.dispose();
    scroll.dispose();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ISpectThemeScope(
    child: Builder(
      builder: (context) => LogsViewerBody(
        logsData: _shown,
        controller: controller,
        iSpectTheme: ISpect.read(context),
        searchFocusNode: _searchFocusNode,
        logsScrollController: scroll,
      ),
    ),
  );
}
