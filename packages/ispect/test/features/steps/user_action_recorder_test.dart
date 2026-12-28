import 'dart:ui' show PointerDeviceKind, SemanticsAction, SemanticsActionEvent;

import 'package:flutter/gestures.dart' show kLongPressTimeout, kPressTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:material_ui/material_ui.dart';

final class _FaultyKey extends ValueKey<String> {
  const _FaultyKey() : super('faulty');

  static bool armed = false;

  @override
  String get value => armed ? throw StateError('broken key') : super.value;
}

class _Host extends StatefulWidget {
  const _Host({required this.child});

  final Widget child;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  @override
  Widget build(BuildContext context) => widget.child;
}

void main() {
  late ISpectLogger logger;

  setUp(() {
    logger = ISpectFlutter.init(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
    ISpect.initialize(logger, force: true);
  });

  tearDown(() async {
    ISpectNavigatorObserver.resetCurrent();
    await ISpect.dispose();
  });

  Future<void> pumpApp(
    WidgetTester tester,
    Widget body, {
    bool record = true,
    DraggablePanelController? controller,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: ISpectLocalizations.delegate(),
        navigatorObservers: ISpectNavigatorObserver.observers(),
        builder: (_, child) => ISpectBuilder.wrap(
          options: ISpectOptions(recordUserActions: record),
          controller: controller,
          child: child!,
        ),
        home: _Host(
          child: Scaffold(body: Center(child: body)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  List<ISpectLogData> actions() => logger.history
      .where((log) => log.key == ISpectLogType.userAction.key)
      .toList();

  Map<String, Object?> meta(ISpectLogData log) =>
      Map<String, Object?>.from(log.additionalData![TraceKeys.meta] as Map);

  Future<void> performSemantics(
    WidgetTester tester,
    Finder finder, [
    SemanticsAction action = SemanticsAction.tap,
  ]) async {
    final node = tester.getSemantics(finder);
    tester.platformDispatcher.onSemanticsActionEvent!(
      SemanticsActionEvent(
        type: action,
        viewId: tester.view.viewId,
        nodeId: node.id,
      ),
    );
    await tester.pumpAndSettle();
  }

  group('records a tap on', () {
    final controls = <String, Widget>{
      'FilledButton': FilledButton(
        onPressed: () {},
        child: const Text('target'),
      ),
      'IconButton': IconButton(onPressed: () {}, icon: const Text('target')),
      'ListTile': ListTile(onTap: () {}, title: const Text('target')),
      'Switch': Switch(value: false, onChanged: (_) {}),
      'TextField': const TextField(),
      'ActionChip': ActionChip(onPressed: () {}, label: const Text('target')),
      'MenuItemButton': MenuItemButton(
        onPressed: () {},
        child: const Text('target'),
      ),
    };

    for (final MapEntry(key: name, value: control) in controls.entries) {
      testWidgets(name, (tester) async {
        await pumpApp(tester, control);

        await tester.tap(find.byWidget(control));
        await tester.pumpAndSettle();

        expect(actions(), hasLength(1));
        expect(meta(actions().single), containsPair('widget', name));
        expect(meta(actions().single), containsPair('gesture', 'tap'));
        expect(meta(actions().single), containsPair('enabled', true));
        expect(meta(actions().single), containsPair('route', '/'));
      });
    }

    testWidgets('a disabled button', (tester) async {
      await pumpApp(
        tester,
        const FilledButton(onPressed: null, child: Text('target')),
      );

      await tester.tap(find.text('target'));

      expect(meta(actions().single), containsPair('widget', 'FilledButton'));
      expect(meta(actions().single), containsPair('enabled', false));
    });

    testWidgets('a button beside the title of a tile', (tester) async {
      await pumpApp(
        tester,
        ListTile(
          onTap: () {},
          title: const Text('title'),
          trailing: IconButton(onPressed: () {}, icon: const Text('target')),
        ),
      );

      await tester.tap(find.text('target'));

      expect(meta(actions().single), containsPair('widget', 'IconButton'));
    });

    testWidgets('a dialog button and the dialog barrier', (tester) async {
      await pumpApp(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                actions: [
                  TextButton(onPressed: () {}, child: const Text('confirm')),
                ],
              ),
            ),
            child: const Text('open'),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('confirm'));
      expect(meta(actions().last), containsPair('widget', 'TextButton'));

      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      expect(actions(), hasLength(3));
      expect(meta(actions().last), containsPair('widget', 'ModalBarrier'));
    });

    testWidgets('a custom control with its identifier', (tester) async {
      await pumpApp(
        tester,
        Semantics(
          identifier: 'custom-pay',
          child: GestureDetector(onTap: () {}, child: const Text('target')),
        ),
      );

      await tester.tap(find.text('target'));

      expect(meta(actions().single), containsPair('widget', 'GestureDetector'));
      expect(meta(actions().single), containsPair('element-id', 'custom-pay'));
    });

    testWidgets('a keyed button', (tester) async {
      await pumpApp(
        tester,
        FilledButton(
          key: const ValueKey('pay'),
          onPressed: () {},
          child: const Text('target'),
        ),
      );

      await tester.tap(find.text('target'));

      expect(meta(actions().single), containsPair('element-id', 'pay'));
    });

    for (final key in ['Иван Петров', 'user@example.com']) {
      testWidgets('a button keyed "$key" without the key', (tester) async {
        await pumpApp(
          tester,
          FilledButton(
            key: ValueKey(key),
            onPressed: () {},
            child: const Text('target'),
          ),
        );

        await tester.tap(find.text('target'));

        expect(meta(actions().single), isNot(contains('element-id')));
        expect(actions().single.messageText, isNot(contains(key)));
      });
    }

    testWidgets('a long press, timed at its start', (tester) async {
      DateTime? handledAt;
      await pumpApp(
        tester,
        FilledButton(
          onPressed: () {},
          onLongPress: () => handledAt = DateTime.now(),
          child: const Text('target'),
        ),
      );

      await tester.longPress(find.text('target'));

      expect(meta(actions().single), containsPair('gesture', 'long-press'));
      expect(actions().single.time.isAfter(handledAt!), isFalse);
    });

    testWidgets('a long press that opens a page, on the page it began', (
      tester,
    ) async {
      await pumpApp(
        tester,
        Builder(
          builder: (context) => FilledButton(
            onPressed: () {},
            onLongPress: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: '/next'),
                builder: (_) => const Scaffold(),
              ),
            ),
            child: const Text('target'),
          ),
        ),
      );

      await tester.longPress(find.text('target'));
      await tester.pumpAndSettle();

      expect(meta(actions().single), containsPair('gesture', 'long-press'));
      expect(meta(actions().single), containsPair('widget', 'FilledButton'));
      expect(meta(actions().single), containsPair('route', '/'));
    });

    testWidgets('a long press that removes its row, as that row', (
      tester,
    ) async {
      final rows = ['first', 'second'];
      await pumpApp(
        tester,
        StatefulBuilder(
          builder: (context, setState) => Column(
            children: [
              for (final row in rows)
                ListTile(
                  key: ValueKey(row),
                  onLongPress: () => setState(() => rows.remove(row)),
                  title: Text(row),
                ),
            ],
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('first')),
      );
      await tester.pump(kLongPressTimeout + kPressTimeout);
      await tester.pumpAndSettle();
      await gesture.up();

      expect(find.text('first'), findsNothing);
      expect(meta(actions().single), containsPair('element-id', 'first'));
    });

    testWidgets('a disabled menu checkbox', (tester) async {
      await pumpApp(
        tester,
        const CheckboxMenuButton(
          value: false,
          onChanged: null,
          child: Text('target'),
        ),
      );

      await tester.tap(find.text('target'));

      expect(
        meta(actions().single),
        containsPair('widget', 'CheckboxMenuButton'),
      );
      expect(meta(actions().single), containsPair('enabled', false));
    });

    testWidgets('a custom control in a slot of a tile', (tester) async {
      await pumpApp(
        tester,
        ListTile(
          key: const ValueKey('tile'),
          onTap: () {},
          title: const Text('title'),
          trailing: GestureDetector(onTap: () {}, child: const Text('target')),
        ),
      );

      await tester.tap(find.text('target'));

      expect(meta(actions().single), containsPair('widget', 'GestureDetector'));
      expect(meta(actions().single), isNot(contains('element-id')));
    });

    testWidgets('each half of a double tap', (tester) async {
      await pumpApp(
        tester,
        FilledButton(onPressed: () {}, child: const Text('target')),
      );

      await tester.tap(find.text('target'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('target'));
      await tester.pumpAndSettle();

      expect(actions(), hasLength(2));
    });
  }, skip: !kISpectEnabled);

  group('records nothing for', () {
    Widget list() => ListView(
      children: [
        for (var i = 0; i < 40; i++)
          ListTile(onTap: () {}, title: Text('row $i')),
      ],
    );

    testWidgets('a scroll', (tester) async {
      await pumpApp(tester, list());

      await tester.drag(find.text('row 3'), const Offset(0, -200));
      await tester.pumpAndSettle();

      expect(actions(), isEmpty);
    });

    testWidgets('a drag', (tester) async {
      await pumpApp(
        tester,
        GestureDetector(
          onTap: () {},
          onPanUpdate: (_) {},
          child: const Text('target'),
        ),
      );

      await tester.drag(find.text('target'), const Offset(80, 0));

      expect(actions(), isEmpty);
    });

    testWidgets('a trackpad pan', (tester) async {
      await pumpApp(tester, list());
      final center = tester.getCenter(find.text('row 3'));
      final gesture = await tester.createGesture(
        kind: PointerDeviceKind.trackpad,
      );

      await gesture.panZoomStart(center);
      await gesture.panZoomUpdate(center, pan: const Offset(0, -100));
      await gesture.panZoomEnd();
      await tester.pumpAndSettle();

      expect(actions(), isEmpty);
    });

    testWidgets('empty space', (tester) async {
      await pumpApp(
        tester,
        FilledButton(onPressed: () {}, child: const Text('target')),
      );

      await tester.tapAt(const Offset(40, 100));

      expect(actions(), isEmpty);
    });

    testWidgets('the ISpect panel and screens', (tester) async {
      final semantics = tester.ensureSemantics();
      final controller = DraggablePanelController();
      addTearDown(controller.dispose);
      await pumpApp(tester, const Text('host'), controller: controller);

      controller.expand();
      await tester.pumpAndSettle();
      await performSemantics(tester, find.byIcon(Icons.reorder_rounded));
      controller.expand();
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.undo_rounded));
      await tester.pumpAndSettle();
      controller.expand();
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.reorder_rounded));
      await tester.pumpAndSettle();

      await tester.tapAt(tester.view.physicalSize.center(Offset.zero) / 3);
      await tester.pumpAndSettle();
      await performSemantics(
        tester,
        find.byType(IconButton).hitTestable().first,
      );

      expect(actions(), isEmpty);
      semantics.dispose();
    });

    testWidgets('a tap while the option is off', (tester) async {
      expect(const ISpectOptions().recordUserActions, isFalse);
      await pumpApp(
        tester,
        FilledButton(onPressed: () {}, child: const Text('target')),
        record: false,
      );

      await tester.tap(find.text('target'));

      expect(actions(), isEmpty);
    });
  }, skip: !kISpectEnabled);

  group('accessibility activation', () {
    testWidgets('is recorded once', (tester) async {
      final semantics = tester.ensureSemantics();
      var taps = 0;
      await pumpApp(
        tester,
        FilledButton(onPressed: () => taps++, child: const Text('target')),
      );

      await performSemantics(tester, find.text('target'));

      expect(taps, 1);
      expect(meta(actions().single), containsPair('widget', 'FilledButton'));
      semantics.dispose();
    });

    testWidgets('and its pointer tap give one entry', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpApp(
        tester,
        FilledButton(onPressed: () {}, child: const Text('target')),
      );

      await tester.tap(find.text('target'));
      await performSemantics(tester, find.text('target'));

      expect(actions(), hasLength(1));
      semantics.dispose();
    });
  }, skip: !kISpectEnabled);

  testWidgets('no label, typed text, hint or tooltip reaches an export', (
    tester,
  ) async {
    await pumpApp(
      tester,
      Column(
        children: [
          const TextField(
            decoration: InputDecoration(hintText: 'private-hint'),
          ),
          FilledButton(onPressed: () {}, child: const Text('private-label')),
          IconButton(
            tooltip: 'private-tooltip',
            onPressed: () {},
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );

    await tester.enterText(find.byType(TextField), 'private-typed');
    await tester.tap(find.byType(TextField));
    await tester.tap(find.text('private-label'));
    await tester.longPress(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    final export = await tester.runAsync(
      () => const LogsJsonService().exportToJson(
        logger.history,
        enableRedaction: false,
      ),
    );

    expect(export, contains('FilledButton'));
    expect(export, isNot(contains('private-')));
  }, skip: !kISpectEnabled);

  testWidgets(
    'host callbacks run in the same order with recording on and off',
    (tester) async {
      Future<List<String>> run({required bool record}) async {
        final events = <String>[];
        await tester.pumpWidget(const SizedBox.shrink());
        await pumpApp(
          tester,
          GestureDetector(
            onTapDown: (_) => events.add('down'),
            onTapUp: (_) => events.add('up'),
            onTap: () => events.add('tap'),
            onTapCancel: () => events.add('cancel'),
            onLongPress: () => events.add('long-press'),
            child: const Text('target'),
          ),
          record: record,
        );

        await tester.tap(find.text('target'));
        await tester.longPress(find.text('target'));
        await tester.drag(find.text('target'), const Offset(80, 0));
        await tester.pumpAndSettle();
        return events;
      }

      final off = await run(record: false);
      final on = await run(record: true);

      expect(off, isNotEmpty);
      expect(on, off);
    },
    skip: !kISpectEnabled,
  );

  testWidgets('switching the option keeps the host state', (tester) async {
    Widget button() =>
        FilledButton(onPressed: () {}, child: const Text('target'));

    await pumpApp(tester, button(), record: false);
    final state = tester.state(find.byType(_Host));

    await pumpApp(tester, button());
    await tester.tap(find.text('target'));
    expect(tester.state(find.byType(_Host)), same(state));
    expect(actions(), hasLength(1));

    await pumpApp(tester, button(), record: false);
    await tester.tap(find.text('target'));
    expect(tester.state(find.byType(_Host)), same(state));
    expect(actions(), hasLength(1));
  }, skip: !kISpectEnabled);

  testWidgets('a failing resolver leaves the host callback working', (
    tester,
  ) async {
    var taps = 0;
    await pumpApp(
      tester,
      FilledButton(
        key: const _FaultyKey(),
        onPressed: () => taps++,
        child: const Text('target'),
      ),
    );
    addTearDown(() => _FaultyKey.armed = false);

    _FaultyKey.armed = true;
    await tester.tap(find.text('target'));
    _FaultyKey.armed = false;
    await tester.pumpAndSettle();

    expect(taps, 1);
    expect(actions(), isEmpty);
    expect(tester.takeException(), isNull);
  }, skip: !kISpectEnabled);
}
