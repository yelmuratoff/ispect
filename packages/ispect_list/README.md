<!--
  GENERATED FILE - do not edit by hand.
  Source:     docs/readme/ispect_list.md
  Regenerate: dart run tool/bin/ispect_tool.dart readme
-->

<div align="center">
  <img src="https://raw.githubusercontent.com/yelmuratoff/ispect/main/assets/brand/logo-plate.png" width="380" alt="ISpect, diagnostics for Flutter">

  <p>
    <a href="https://pub.dev/packages/ispect_list">
      <img src="https://img.shields.io/pub/v/ispect_list?include_prereleases&style=flat-square&labelColor=1b1b1f&color=2f6fe0" alt="pub version">
    </a>
    <a href="https://github.com/yelmuratoff/ispect/actions/workflows/test.yml">
      <img src="https://img.shields.io/github/actions/workflow/status/yelmuratoff/ispect/test.yml?branch=main&style=flat-square&labelColor=1b1b1f&label=Test%20%26%20Analyze" alt="Test and Analyze workflow">
    </a>
    <a href="https://github.com/yelmuratoff/ispect/actions/workflows/production_safety.yml">
      <img src="https://img.shields.io/github/actions/workflow/status/yelmuratoff/ispect/production_safety.yml?branch=main&style=flat-square&labelColor=1b1b1f&label=Production%20Safety" alt="Production Safety workflow">
    </a>
    <a href="https://github.com/yelmuratoff/ispect/blob/main/LICENSE">
      <img src="https://img.shields.io/badge/license-MIT-2f6fe0?style=flat-square&labelColor=1b1b1f" alt="MIT license">
    </a>
  </p>
</div>

`ispect_list` is a `ListView` and `SliverList` replacement for long lists whose items have different heights. It jumps to any index and builds only the items around the target.

A standalone package. It works on its own, without the rest of the [ISpect toolkit](#the-ispect-toolkit), and it is not gated by `ISPECT_ENABLED`, so you can use it in production screens.

## What it adds to `ListView`

- Jump or animate to an index, including items that were never built.
- Open at a given index or at the end of the list on the first frame.
- Keep the visible item in place when items above it change height or the width changes.
- Keep the visible item in place when items are inserted, removed or filtered, with `keepVisibleItem`.
- Stay at the end while content arrives, as in a chat or a log.
- Report which items are visible and where.
- Replace `scrollable_positioned_list` with a list that has a real `ScrollController`.

If every item has the same height, use `ListView` with `itemExtent` instead. It already jumps to an offset without building the items in between.

## Install

```yaml
dependencies:
  ispect_list: ^8.0.0
```

The package has no Material dependency.

## Quick start

`SuperListView` takes the same arguments as `ListView`:

```dart
SuperListView.builder(
  itemCount: messages.length,
  itemBuilder: (context, index) => MessageTile(messages[index]),
)
```

`SuperSliverList` goes where `SliverList` would:

```dart
CustomScrollView(
  slivers: [
    const SliverToBoxAdapter(child: Header()),
    SuperSliverList.builder(
      itemCount: messages.length,
      itemBuilder: (context, index) => MessageTile(messages[index]),
    ),
  ],
)
```

## Jump and scroll to an index

Create a `ListController`, pass it as `listController`, and dispose it with the widget's state. One controller serves one list.

```dart
// Takes effect before the next paint.
await listController.jumpToIndex(12000, alignment: 0.2);

// Await the handle or cancel it. A drag cancels it too.
final handle = listController.scrollToIndex(
  40000,
  duration: const Duration(milliseconds: 400),
  curve: Curves.easeOut,
);
await handle;
```

`alignment` is where the leading edge of the item goes: 0 is the start of the viewport, 0.5 the middle. A distant `scrollToIndex` jumps to about one viewport before the item and animates the rest.

A target is clamped to the scroll range, so the last item normally cannot move to the top of the viewport. Set `overscrollToTarget: OverscrollToTarget.always` to add blank space where needed.

`jumpToItem` and `animateToItem` from `super_sliver_list` are here as well. In `animateToItem`, `index` is a getter (`index: () => 500`), so the target can move while the animation runs.

Jumps by index need a list that grows forward from the viewport's center, which is the usual case. For a sliver placed before the `center` of a `CustomScrollView`, the jump is ignored and a warning is logged.

## Choose the first position

```dart
SuperListView.builder(
  initialIndex: 120,
  itemCount: chapters.length,
  itemBuilder: (context, index) => ChapterTile(chapters[index]),
)
```

To open at the end, pass `initialScrollPosition: InitialScrollPosition.end`.

## Stay at the end

```dart
StickToTarget(
  scrollController: scrollController,
  listController: listController,
  target: const StickTarget.bottom(),
  child: SuperListView.builder(
    controller: scrollController,
    listController: listController,
    itemCount: messages.length,
    itemBuilder: (context, index) => MessageTile(messages[index]),
  ),
)
```

The list has to be at the end when you set the target, so open it there with `initialScrollPosition: InitialScrollPosition.end` or await `jumpToIndex` with the last index first. Scrolling away releases the list, and scrolling back near the end attaches it again. `StickTarget(index: ..., alignment: ...)` holds a specific item instead.

## Keep the visible item in place

A list that gets new items at the top normally pushes what the user is reading down. Set `keepVisibleItem` to hold it still:

```dart
SuperListView.builder(
  keepVisibleItem: true,
  itemCount: messages.length,
  findChildIndexCallback: (key) =>
      indexOfMessage((key as ValueKey<String>).value),
  itemBuilder: (context, index) => MessageTile(
    messages[index],
    key: ValueKey(messages[index].id),
  ),
)
```

Items are matched by key, so give each one a unique key and return its new index from `findChildIndexCallback`, or null if it is gone. It also works for sorting and filtering: the first visible item that is still in the list stays where it was. A drag or a fling goes on during the change. A list that is at its start stays there and shows the new items.

## Read the visible items

`listController.itemPositions` is a `ValueListenable<List<ItemPosition>>`. Each position has the item's index and its leading and trailing edges as fractions of the viewport.

`listController.anchor` is the first visible item and how far the viewport edge is inside it. `jumpToIndex(anchor.index, offset: -anchor.offsetInItem)` restores it.

## Improve the scrollbar

Items that were not laid out yet count as 100 pixels, so the scrollbar can shift as real heights replace the estimates. Jumps by index are not affected. If you can guess the heights, pass `extentEstimation`:

```dart
SuperListView.builder(
  itemCount: paragraphs.length,
  // Called with a null index first. Return 0 to be asked for each item.
  extentEstimation: (index, width) =>
      index == null ? 0 : paragraphs[index].length * 900 / width,
  itemBuilder: (context, index) => Text(paragraphs[index]),
)
```

- Change `estimationKey` when something global changes the estimates, such as the font size. A new callback alone does not refresh them.
- Call `listController.updateEstimatedExtents({12: 160, 13: 240})` when only a few items change.
- Pass `findChildIndexCallback` and stable keys when items can move, so their state and measured heights move with them.

Memory grows with the number of items, because the list stores a height for each one. A full refresh of the estimates also takes time in proportion to that number.

## Replace `scrollable_positioned_list`

Change the import. `ScrollablePositionedList`, `ItemScrollController`, `ItemPositionsListener`, `ScrollOffsetController` and `ScrollOffsetListener` keep their names:

```dart
import 'package:ispect_list/positioned_list.dart';
```

What behaves differently:

- A distant `scrollTo` does not cross-fade. `opacityAnimationWeights` is ignored.
- The position is saved to `PageStorage` only with `restorePosition: true`.
- `ScrollOffsetListener` reports scroll movements, not layout corrections.

You can also pass your own `scrollController`, for example to share it with a `Scrollbar`.

## Replace `super_sliver_list`

Change the import to `package:ispect_list/ispect_list.dart`. `SuperListView`, `SuperSliverList` and `ListController` keep their names, so do not import both packages in one file.

What to change in your code:

- `animateToItem` takes `index` as a getter: `index: () => 500`.
- `animateToItem` returns an `AnimationHandle`, which is a `Future`. Wrap it in `unawaited(...)` if the `unawaited_futures` lint is on.
- `visibleRange` and `unobstructedVisibleRange` return an `ItemRange` with `first` and `last` instead of a record.

## Example

[`example/lib/main.dart`](https://github.com/yelmuratoff/ispect/blob/main/packages/ispect_list/example/lib/main.dart) shows 100,000 items with a jump to the middle, a scroll to the start and a switch that follows the end.

## Attribution

Forked from [`positioned_sliver_list`](https://pub.dev/packages/positioned_sliver_list) 0.2.5 by the Otzaria contributors, which is itself a fork of [`super_sliver_list`](https://github.com/superlistapp/super_sliver_list) by Matej Knopp and Superlist. Later fixes come from [`super_sliver_list_fork`](https://pub.dev/packages/super_sliver_list_fork) by Telosnex. `positioned_list.dart` contains code from Google's [`scrollable_positioned_list`](https://pub.dev/packages/scrollable_positioned_list). None of these authors endorse this package. The [LICENSE](https://github.com/yelmuratoff/ispect/blob/main/packages/ispect_list/LICENSE) file has their notices.

## The ISpect toolkit

ISpect is a modular monorepo. Pick the packages your project needs. Each one works on its own.

| Package                                                             | What it does                                                                                    |
| ------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------- |
| [`ispect`](https://pub.dev/packages/ispect)                         | Flutter UI: debug panel, log viewer, navigation observer, inspector integration.                |
| [`ispect_devtools`](https://pub.dev/packages/ispect_devtools)       | Flutter DevTools tab with the running app's logs in ISpect's log viewer.                        |
| [`ispect_layout`](https://pub.dev/packages/ispect_layout)           | Visual layout inspector with sizes, constraints, decorations, compare mode, and a color picker. |
| [`ispect_list`](https://pub.dev/packages/ispect_list)               | Lists and slivers for long content: jump to any index, keep the position, stick to the end.     |
| [`ispect_native`](https://pub.dev/packages/ispect_native)           | Why the last launch ended, `OkHttp` and `URLSession` requests, native logs. Android and iOS.    |
| [`ispectify`](https://pub.dev/packages/ispectify)                   | Pure-Dart logging core: typed log entries, filtering, tracing, observers.                       |
| [`ispectify_dio`](https://pub.dev/packages/ispectify_dio)           | Dio HTTP interceptor with automatic redaction.                                                  |
| [`ispectify_grpc`](https://pub.dev/packages/ispectify_grpc)         | gRPC client interceptor with automatic redaction.                                               |
| [`ispectify_http`](https://pub.dev/packages/ispectify_http)         | `http` package interceptor with automatic redaction.                                            |
| [`ispectify_io`](https://pub.dev/packages/ispectify_io)             | `dart:io` `HttpClient` capture with automatic redaction.                                        |
| [`ispectify_ws`](https://pub.dev/packages/ispectify_ws)             | Provider-agnostic WebSocket capture (any client) with automatic redaction.                      |
| [`ispectify_db`](https://pub.dev/packages/ispectify_db)             | Database operation tracing for SQL, ORMs, and KV stores.                                        |
| [`ispectify_bloc`](https://pub.dev/packages/ispectify_bloc)         | BLoC event, state, transition, and error observer.                                              |
| [`ispectify_riverpod`](https://pub.dev/packages/ispectify_riverpod) | Riverpod provider add, update, dispose, and failure observer.                                   |

## AI package skills

Each ISpect package bundles a focused setup skill for coding agents. From your
application directory, after resolving dependencies, install skills for your
direct dependencies with:

```bash
dart run skills@ get
```

For a single package, use `dart run skills@ get -p <package_name>` (for example,
`-p ispectify_dio`). The skills cover public integration APIs, compile-time
gating, and safe capture settings. `ispect` and `ispectify` also ship
`ispect-read-logs` and `ispectify-read-logs`, which let an agent read redacted
logs from a running debug build through the `ext.ispect` VM service extensions,
or from an exported log file.
Run the same `get` command after upgrading to refresh installed skills. See
[Dart package skills](https://dart.dev/ai/package-skills) for installation and
update options. These consumer skills are separate from
the repository's contributor skills.

## Contributing

Contributions are welcome. See [CONTRIBUTING.md](https://github.com/yelmuratoff/ispect/blob/main/CONTRIBUTING.md) for guidelines, and open issues or pull requests at the [ISpect repository](https://github.com/yelmuratoff/ispect).

## License

MIT. See [LICENSE](https://github.com/yelmuratoff/ispect/blob/main/LICENSE).

---

<div align="center">
  <a href="https://github.com/yelmuratoff/ispect/graphs/contributors">
    <img src="https://contrib.rocks/image?repo=yelmuratoff/ispect" alt="Contributors" />
  </a>
</div>
