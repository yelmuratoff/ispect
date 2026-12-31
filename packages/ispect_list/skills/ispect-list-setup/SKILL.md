---
name: ispect-list-setup
description: >-
  Add or troubleshoot ispect_list in a Flutter app: long lists with variable item heights, jump or scroll to an index, sticking to the end of a chat or log, and migration from scrollable_positioned_list or super_sliver_list.
---

# Long list setup

Add `ispect_list` and import `package:ispect_list/ispect_list.dart`. The package
is standalone and is not gated by `ISPECT_ENABLED`, so it works in production
screens. It has no Material dependency.

Keep `ListView` with `itemExtent` when every item has the same height.

## Integration

- Replace `ListView` with `SuperListView` and `SliverList` with
  `SuperSliverList`. Constructors take the same arguments.
- Own the `ListController` in a `State`, attach it to one list, and dispose it.
- Use `jumpToIndex` and `scrollToIndex`. They need no `ScrollController` and
  require an attached list, so call them after the first layout. For the first
  position use `initialIndex` or
  `initialScrollPosition: InitialScrollPosition.end`.
- `scrollToIndex` returns an `AnimationHandle`, which is a `Future`. Await it,
  or wrap it in `unawaited`.
- `animateToItem` takes a getter: `index: () => 500`.

```dart
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:ispect_list/ispect_list.dart';

class MessageList extends StatefulWidget {
  const MessageList({required this.messages, super.key});

  final List<String> messages;

  @override
  State<MessageList> createState() => MessageListState();
}

class MessageListState extends State<MessageList> {
  final _scrollController = ScrollController();
  final _listController = ListController();

  void showMessage(int index) =>
      unawaited(_listController.jumpToIndex(index, alignment: 0.2));

  @override
  void dispose() {
    _listController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SuperListView.builder(
    controller: _scrollController,
    listController: _listController,
    itemCount: widget.messages.length,
    itemBuilder: (context, index) => Text(widget.messages[index]),
  );
}
```

## Stick to the end

Wrap the list in `StickToTarget` with the same two controllers and
`target: const StickTarget.bottom()`. The target takes hold only when the list is
already at the end: open it with `InitialScrollPosition.end`, or await
`jumpToIndex` with the last index before setting the target. Scrolling away
releases the list, and scrolling back near the end attaches it again. Set
`target` to `null` to turn it off, and do so before a jump elsewhere.

## Keep the visible item in place

Set `keepVisibleItem: true` when items are inserted above the visible ones,
filtered or sorted. It needs a unique key on every item and a
`findChildIndexCallback` that returns the new index of a key, or null when the
item is gone. Make that lookup cheap, for example with a map from id to index:
it runs for every built item on each rebuild. A list at its start stays there
and shows the new items.

## Migration

- From `scrollable_positioned_list`: import
  `package:ispect_list/positioned_list.dart`. The class names stay. A distant
  `scrollTo` does not cross-fade, and `PageStorage` needs
  `restorePosition: true`.
- From `super_sliver_list`: change the import. The class names stay, so remove
  the old import from the file. Pass a getter to `animateToItem`, wrap its
  result in `unawaited` or await it, and read `first` and `last` of the
  `ItemRange` that `visibleRange` and `unobstructedVisibleRange` return.

## Troubleshooting

- The scrollbar shifts while scrolling: items without a measured height count as
  100 pixels. Pass `extentEstimation`. It is called with a null index first;
  return 0 there to be asked for each item.
- Estimates are stale after a font size change: change `estimationKey`. A new
  callback alone does not refresh them.
- The last item does not reach the top: set
  `overscrollToTarget: OverscrollToTarget.always`.
- State or heights end up on the wrong item after a reorder: give items stable
  keys and pass `findChildIndexCallback`.
- New items at the top push the content down: set `keepVisibleItem: true`.
- A jump is ignored with a logged warning: the sliver is before the `center` of
  its `CustomScrollView`, which index jumps do not support.

Verify a jump to a distant index and, when the list sticks to the end, that new
items appear while it is at the end and that scrolling up releases it.
