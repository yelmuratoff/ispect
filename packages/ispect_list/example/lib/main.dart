import 'dart:async';

import 'package:ispect_list/ispect_list.dart';
import 'package:material_ui/material_ui.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) =>
      const MaterialApp(title: 'ispect_list', home: LongListPage());
}

class LongListPage extends StatefulWidget {
  const LongListPage({super.key});

  @override
  State<LongListPage> createState() => _LongListPageState();
}

class _LongListPageState extends State<LongListPage> {
  final _scrollController = ScrollController();
  final _listController = ListController();
  int _itemCount = 100000;
  bool _followEnd = false;

  @override
  void dispose() {
    _listController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _jumpToMiddle() {
    setState(() => _followEnd = false);
    unawaited(_listController.jumpToIndex(_itemCount ~/ 2));
  }

  void _scrollToStart() {
    setState(() => _followEnd = false);
    unawaited(
      _listController.scrollToIndex(
        0,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOut,
      ),
    );
  }

  Future<void> _toggleFollowEnd() async {
    if (!_followEnd) {
      await _listController.jumpToIndex(_itemCount - 1);
      if (!mounted) return;
    }
    setState(() => _followEnd = !_followEnd);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text('$_itemCount items'),
      actions: [
        IconButton(
          tooltip: 'Scroll to the start',
          onPressed: _scrollToStart,
          icon: const Icon(Icons.vertical_align_top),
        ),
        IconButton(
          tooltip: 'Jump to the middle',
          onPressed: _jumpToMiddle,
          icon: const Icon(Icons.vertical_align_center),
        ),
        IconButton(
          tooltip: 'Follow the end',
          isSelected: _followEnd,
          onPressed: _toggleFollowEnd,
          icon: const Icon(Icons.vertical_align_bottom),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton(
      tooltip: 'Add an item',
      onPressed: () => setState(() => _itemCount++),
      child: const Icon(Icons.add),
    ),
    body: StickToTarget(
      scrollController: _scrollController,
      listController: _listController,
      target: _followEnd ? const StickTarget.bottom() : null,
      child: SuperListView.builder(
        controller: _scrollController,
        listController: _listController,
        itemCount: _itemCount,
        itemBuilder: (context, index) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text('Item $index${'\nmore text' * (index % 5)}'),
        ),
      ),
    ),
  );
}
