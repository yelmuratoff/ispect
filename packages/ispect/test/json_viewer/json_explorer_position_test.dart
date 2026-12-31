import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/src/common/utils/json_input_preflight.dart';
import 'package:ispect/src/features/json_viewer/models/node_view_model.dart';
import 'package:ispect/src/features/json_viewer/widgets/controller/store.dart';
import 'package:ispect/src/features/json_viewer/widgets/explorer.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_ispect.dart';

void main() {
  late JsonExplorerStore store;
  late ScrollController scroll;

  setUp(() {
    store = JsonExplorerStore();
    scroll = ScrollController();
  });
  tearDown(() {
    store.dispose();
    scroll.dispose();
  });

  final json = JsonInputPreflight.snapshotForViewer(<String, Object?>{
    for (var index = 0; index < 120; index++)
      'group$index': {
        for (var field = 0; field < 5; field++) 'field$field': 'value $field',
      },
  });

  Future<void> pumpExplorer(WidgetTester tester) async {
    await store.buildNodes(json);
    store.collapseAll();
    await tester.pumpWidget(
      appShell(
        AnimatedBuilder(
          animation: store,
          builder: (context, _) => JsonExplorer(
            store: store,
            nodes: store.displayNodes,
            scrollController: scroll,
            onNodeTap: store.selectNode,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder row(NodeViewModelState node) => find.byKey(ObjectKey(node)).first;

  NodeViewModelState nodeOf(String key) =>
      store.displayNodes.firstWhere((node) => node.key == key);

  testWidgets('expanding everything leaves the row being read in place', (
    tester,
  ) async {
    await pumpExplorer(tester);
    scroll.jumpTo(1000);
    await tester.pumpAndSettle();
    final node = store.displayNodes.firstWhere(
      (node) =>
          find.byKey(ObjectKey(node)).evaluate().isNotEmpty &&
          tester.getTopLeft(row(node)).dy >= 0,
    );
    final top = tester.getTopLeft(row(node)).dy;

    store.expandAll();
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(row(node)).dy,
      moreOrLessEquals(top, epsilon: 0.01),
    );
  });

  test('rowOf follows every change to the visible rows', () async {
    await store.buildNodes(json);

    void expectRowsMatch() {
      for (final (index, node) in store.displayNodes.indexed) {
        expect(store.rowOf(node), index);
      }
    }

    expectRowsMatch();
    store.collapseAll();
    expectRowsMatch();
    final group = nodeOf('group3');
    store.expandNode(group);
    expectRowsMatch();
    final field = store.displayNodes[store.rowOf(group)! + 1];
    store.collapseNode(group);
    expectRowsMatch();
    expect(store.rowOf(field), isNull);
    store.expandAll();
    expectRowsMatch();
  });
}
