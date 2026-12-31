import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect_layout/ispect_layout.dart';
import 'package:ispect_layout/src/widgets/components/box_info_panel_widget.dart';
import 'package:material_ui/material_ui.dart';

const _containerKey = ValueKey('container');
const _roundedMaterialChildKey = ValueKey('rounded-material-child');
const _page1ContainerKey = ValueKey('page1-container');
const _page2ContainerKey = ValueKey('page2-container');
const _pushButtonKey = ValueKey('push-page2');
const _rowTextKey = ValueKey('row-text');
const _chipIconKey = ValueKey('chip-icon');
const _chipLabelKey = ValueKey('chip-label');

Widget _buildBody({int maxRenderTreeClipboardCharacters = 10000}) {
  return MaterialApp(
    builder: (context, child) => Inspector(
      maxRenderTreeClipboardCharacters: maxRenderTreeClipboardCharacters,
      child: child!,
    ),
    home: Scaffold(
      backgroundColor: Colors.black,
      body: SizedBox(
        width: 200.0,
        height: 400.0,
        child: Stack(
          children: [
            Center(
              child: Container(
                key: _containerKey,
                width: 100.0,
                height: 100.0,
                decoration: const BoxDecoration(
                  color: Colors.blue,
                  borderRadius: BorderRadius.all(Radius.circular(12.0)),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _buildPrecisionBody() {
  return MaterialApp(
    builder: (context, child) => Inspector(decimalPlaces: 3, child: child!),
    home: Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: Container(
          key: _containerKey,
          width: 100.125,
          height: 100.375,
          decoration: const BoxDecoration(color: Colors.blue),
        ),
      ),
    ),
  );
}

Widget _buildDefaultPrecisionBody() {
  return MaterialApp(
    builder: (context, child) => Inspector(child: child!),
    home: Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: Container(
          key: _containerKey,
          width: 100.25,
          height: 100.75,
          color: Colors.blue,
        ),
      ),
    ),
  );
}

Widget _buildCollapsedPanelBody() {
  return MaterialApp(
    builder: (context, child) =>
        Inspector(initialPanelExpanded: false, child: child!),
    home: Scaffold(
      backgroundColor: Colors.black,
      body: const SizedBox.expand(),
    ),
  );
}

Widget _buildCustomShortcutBody() {
  return MaterialApp(
    builder: (context, child) => Inspector(
      controller: InspectorController(
        zoomShortcutActivators: const [
          SingleActivator(LogicalKeyboardKey.keyZ, alt: true, meta: true),
        ],
      ),
      child: child!,
    ),
    home: Scaffold(
      backgroundColor: Colors.black,
      body: const SizedBox.expand(),
    ),
  );
}

Widget _buildNavigationStackBody() {
  return MaterialApp(
    builder: (context, child) => Inspector(child: child!),
    home: Scaffold(
      backgroundColor: Colors.black,
      body: Builder(
        builder: (context) => Stack(
          children: [
            Center(
              child: Container(
                key: _page1ContainerKey,
                width: 100.0,
                height: 100.0,
                color: Colors.blue,
              ),
            ),
            Align(
              alignment: Alignment.topLeft,
              child: ElevatedButton(
                key: _pushButtonKey,
                onPressed: () => Navigator.of(context).push<void>(
                  PageRouteBuilder<void>(
                    // Non-opaque keeps page 1 onstage, proving the active
                    // barrier blocks render boxes from the route underneath.
                    opaque: false,
                    barrierColor: const Color(0x99000000),
                    pageBuilder: (_, _, _) => Align(
                      alignment: Alignment.topRight,
                      child: Container(
                        key: _page2ContainerKey,
                        width: 30.0,
                        height: 30.0,
                        color: Colors.green,
                      ),
                    ),
                  ),
                ),
                child: const Text('push'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _buildBreadcrumbBody() {
  return MaterialApp(
    builder: (context, child) => Inspector(child: child!),
    home: Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            SizedBox(
              width: 80.0,
              height: 40.0,
              child: ColoredBox(
                color: Colors.red,
                child: Center(
                  child: Text(
                    'hello',
                    key: _rowTextKey,
                    textDirection: TextDirection.ltr,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _buildChipIconBody() {
  return MaterialApp(
    builder: (context, child) => Inspector(child: child!),
    home: Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: ActionChip(
          avatar: const SizedBox(
            key: _chipIconKey,
            width: 18.0,
            height: 18.0,
            child: ColoredBox(color: Colors.red),
          ),
          label: const Text('Error', key: _chipLabelKey),
          onPressed: () {},
        ),
      ),
    ),
  );
}

Widget _buildMaterialShapeBody() {
  return MaterialApp(
    builder: (context, child) => Inspector(child: child!),
    home: Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: Material(
          color: Colors.orange,
          elevation: 4.0,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(18.0)),
          ),
          child: const SizedBox(
            key: _roundedMaterialChildKey,
            width: 120.0,
            height: 48.0,
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('Inspector', () {
    testWidgets('leaves focus to the app when the view regains it', (
      tester,
    ) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => Inspector(child: child!),
          home: Scaffold(body: TextField(focusNode: node, autofocus: true)),
        ),
      );
      await tester.pump();

      for (final (state, direction) in [
        (ViewFocusState.unfocused, ViewFocusDirection.undefined),
        (ViewFocusState.focused, ViewFocusDirection.forward),
      ]) {
        tester.binding.handleViewFocusChanged(
          ViewFocusEvent(
            viewId: tester.view.viewId,
            state: state,
            direction: direction,
          ),
        );
        await tester.pump();
        expect(node.hasPrimaryFocus, state == ViewFocusState.focused);
      }
    });

    testWidgets('panel shows up properly', (tester) async {
      await tester.pumpWidget(_buildBody());

      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
      expect(find.byIcon(Icons.format_shapes), findsOneWidget);
      expect(find.byIcon(Icons.colorize), findsOneWidget);
    });

    testWidgets('panel can be collapsed', (tester) async {
      await tester.pumpWidget(_buildBody());

      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
      expect(find.byIcon(Icons.format_shapes), findsOneWidget);
      expect(find.byIcon(Icons.colorize), findsOneWidget);

      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pump();

      expect(find.byIcon(Icons.chevron_left), findsOneWidget);
      expect(find.byIcon(Icons.format_shapes), findsNothing);
      expect(find.byIcon(Icons.colorize), findsNothing);
    });

    testWidgets('panel can be reopened', (tester) async {
      await tester.pumpWidget(_buildBody());
      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pump();

      expect(find.byIcon(Icons.chevron_left), findsOneWidget);
      expect(find.byIcon(Icons.format_shapes), findsNothing);
      expect(find.byIcon(Icons.colorize), findsNothing);

      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pump();

      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
      expect(find.byIcon(Icons.format_shapes), findsOneWidget);
      expect(find.byIcon(Icons.colorize), findsOneWidget);
    });

    testWidgets('panel can start collapsed', (tester) async {
      await tester.pumpWidget(_buildCollapsedPanelBody());

      expect(find.byIcon(Icons.chevron_left), findsOneWidget);
      expect(find.byIcon(Icons.format_shapes), findsNothing);
      expect(find.byIcon(Icons.colorize), findsNothing);
    });

    testWidgets('applies a changed theme without remounting', (tester) async {
      const updated = InspectorTheme(chromeSurfaceColor: Color(0xFF101010));
      Widget build(InspectorTheme theme) => MaterialApp(
        home: Scaffold(
          body: Inspector(
            theme: theme,
            child: Stack(
              children: [
                Center(
                  child: Container(
                    key: _containerKey,
                    width: 100.0,
                    height: 100.0,
                    color: Colors.blue,
                  ),
                ),
                const Align(alignment: Alignment.topLeft, child: _Counter()),
              ],
            ),
          ),
        ),
      );
      FloatingActionButton zoomButton() => tester.widget(
        find.ancestor(
          of: find.byIcon(Icons.zoom_in),
          matching: find.byType(FloatingActionButton),
        ),
      );
      InspectorController currentController() =>
          tester.state<InspectorState>(find.byType(Inspector)).controller;

      await tester.pumpWidget(build(InspectorTheme.defaults));
      expect(
        zoomButton().backgroundColor,
        InspectorTheme.defaults.chromeSurfaceColor,
      );

      await tester.tap(find.text('count: 0'));
      await tester.pump();
      expect(find.text('count: 1'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.format_shapes));
      await tester.pump();
      await tester.tapAt(tester.getCenter(find.byKey(_containerKey)));
      await tester.pump();
      final controllerBefore = currentController();
      expect(controllerBefore.currentRenderBoxNotifier.value, isNotNull);

      await tester.pumpWidget(build(updated));

      final controller = currentController();
      expect(controller, same(controllerBefore));
      expect(controller.theme, updated);
      expect(zoomButton().backgroundColor, const Color(0xFF101010));
      expect(controller.modeNotifier.value, InspectorMode.inspector);
      expect(
        controller.currentRenderBoxNotifier.value?.targetRenderBox,
        same(tester.renderObject(find.byKey(_containerKey))),
      );
      expect(find.text('count: 1'), findsOneWidget);
    });

    testWidgets('keeps a supplied controller when only the theme changes', (
      tester,
    ) async {
      final controller = InspectorController();
      addTearDown(controller.dispose);
      Widget build(InspectorTheme theme) => MaterialApp(
        builder: (context, child) =>
            Inspector(controller: controller, theme: theme, child: child!),
        home: const Scaffold(body: SizedBox.expand()),
      );

      await tester.pumpWidget(build(InspectorTheme.defaults));
      await tester.pumpWidget(
        build(const InspectorTheme(chromeSurfaceColor: Color(0xFF101010))),
      );

      final state = tester.state<InspectorState>(find.byType(Inspector));
      expect(state.controller, same(controller));
      expect(controller.theme, InspectorTheme.defaults);
    });

    testWidgets('switching isEnabled keeps the child state', (tester) async {
      Widget build({required bool isEnabled}) => MaterialApp(
        home: Scaffold(
          body: Inspector(
            isEnabled: isEnabled,
            child: const Align(alignment: Alignment.topLeft, child: _Counter()),
          ),
        ),
      );

      await tester.pumpWidget(build(isEnabled: false));
      await tester.tap(find.text('count: 0'));
      await tester.pump();

      await tester.pumpWidget(build(isEnabled: true));
      expect(find.text('count: 1'), findsOneWidget);

      await tester.pumpWidget(build(isEnabled: false));
      expect(find.text('count: 1'), findsOneWidget);
    });
  });

  group('Widget inspector', () {
    testWidgets('can be toggled', (tester) async {
      await tester.pumpWidget(_buildBody());

      final finder = find.ancestor(
        of: find.byIcon(Icons.format_shapes),
        matching: find.byType(FloatingActionButton),
      );

      FloatingActionButton getButton() =>
          tester.widget(finder) as FloatingActionButton;

      expect(
        getButton().backgroundColor,
        InspectorTheme.defaults.chromeSurfaceColor,
      );
      expect(
        getButton().foregroundColor,
        InspectorTheme.defaults.chromeOnSurfaceColor,
      );

      await tester.tap(find.byIcon(Icons.format_shapes));
      await tester.pump();

      expect(
        getButton().backgroundColor,
        InspectorTheme.defaults.chromeAccentColor,
      );
      expect(getButton().foregroundColor, Colors.white);

      await tester.tap(find.byIcon(Icons.format_shapes));
      await tester.pump();

      expect(
        getButton().backgroundColor,
        InspectorTheme.defaults.chromeSurfaceColor,
      );
      expect(
        getButton().foregroundColor,
        InspectorTheme.defaults.chromeOnSurfaceColor,
      );
    });

    testWidgets('can be toggled via keyboard shortcut', (tester) async {
      await tester.pumpWidget(_buildBody());

      final finder = find.ancestor(
        of: find.byIcon(Icons.format_shapes),
        matching: find.byType(FloatingActionButton),
      );

      FloatingActionButton getButton() =>
          tester.widget(finder) as FloatingActionButton;

      expect(
        getButton().backgroundColor,
        InspectorTheme.defaults.chromeSurfaceColor,
      );
      expect(
        getButton().foregroundColor,
        InspectorTheme.defaults.chromeOnSurfaceColor,
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.alt);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyW);
      await tester.pump();

      expect(
        getButton().backgroundColor,
        InspectorTheme.defaults.chromeAccentColor,
      );
      expect(getButton().foregroundColor, Colors.white);

      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyW);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.alt);
      await tester.pump();

      expect(
        getButton().backgroundColor,
        InspectorTheme.defaults.chromeSurfaceColor,
      );
      expect(
        getButton().foregroundColor,
        InspectorTheme.defaults.chromeOnSurfaceColor,
      );
    });

    testWidgets('zoom can be toggled via keyboard shortcut', (tester) async {
      await tester.pumpWidget(_buildBody());

      final finder = find.ancestor(
        of: find.byIcon(Icons.zoom_in),
        matching: find.byType(FloatingActionButton),
      );

      FloatingActionButton getButton() =>
          tester.widget(finder) as FloatingActionButton;

      expect(
        getButton().backgroundColor,
        InspectorTheme.defaults.chromeSurfaceColor,
      );
      expect(
        getButton().foregroundColor,
        InspectorTheme.defaults.chromeOnSurfaceColor,
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.alt);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyZ);
      await tester.pump();

      expect(
        getButton().backgroundColor,
        InspectorTheme.defaults.chromeAccentColor,
      );
      expect(getButton().foregroundColor, Colors.white);

      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.alt);
      await tester.pump();

      expect(
        getButton().backgroundColor,
        InspectorTheme.defaults.chromeSurfaceColor,
      );
      expect(
        getButton().foregroundColor,
        InspectorTheme.defaults.chromeOnSurfaceColor,
      );
    });

    testWidgets('supports custom multikey zoom shortcuts', (tester) async {
      await tester.pumpWidget(_buildCustomShortcutBody());

      final finder = find.ancestor(
        of: find.byIcon(Icons.zoom_in),
        matching: find.byType(FloatingActionButton),
      );

      FloatingActionButton getButton() =>
          tester.widget(finder) as FloatingActionButton;

      expect(
        getButton().backgroundColor,
        InspectorTheme.defaults.chromeSurfaceColor,
      );
      expect(
        getButton().foregroundColor,
        InspectorTheme.defaults.chromeOnSurfaceColor,
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.alt);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.meta);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyZ);
      await tester.pump();

      expect(
        getButton().backgroundColor,
        InspectorTheme.defaults.chromeAccentColor,
      );
      expect(getButton().foregroundColor, Colors.white);

      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.meta);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.alt);
      await tester.pump();

      expect(
        getButton().backgroundColor,
        InspectorTheme.defaults.chromeSurfaceColor,
      );
      expect(
        getButton().foregroundColor,
        InspectorTheme.defaults.chromeOnSurfaceColor,
      );
    });

    testWidgets(
      'mode entered from the panel survives an unrelated key release',
      (tester) async {
        final hostKeyUps = <LogicalKeyboardKey>[];
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => Focus(
              onKeyEvent: (node, event) {
                if (event is KeyUpEvent) hostKeyUps.add(event.logicalKey);
                return KeyEventResult.ignored;
              },
              child: Inspector(child: child!),
            ),
            home: const Scaffold(body: SizedBox.expand()),
          ),
        );
        final controller = tester
            .state<InspectorState>(find.byType(Inspector))
            .controller;

        await tester.tap(find.byIcon(Icons.format_shapes));
        await tester.pump();
        expect(controller.modeNotifier.value, InspectorMode.inspector);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();

        expect(controller.modeNotifier.value, InspectorMode.inspector);
        expect(hostKeyUps, contains(LogicalKeyboardKey.shiftLeft));
      },
    );

    testWidgets(
      'mode entered from the panel survives a press and release of its '
      'own shortcut',
      (tester) async {
        await tester.pumpWidget(_buildBody());
        final controller = tester
            .state<InspectorState>(find.byType(Inspector))
            .controller;

        await tester.tap(find.byIcon(Icons.format_shapes));
        await tester.pump();
        expect(controller.modeNotifier.value, InspectorMode.inspector);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.alt);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyW);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyW);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.alt);
        await tester.pump();

        expect(controller.modeNotifier.value, InspectorMode.inspector);
      },
    );

    testWidgets(
      'color picker entered by setMode survives a press and release of its '
      'shortcut',
      (tester) async {
        await tester.pumpWidget(_buildBody());
        final controller = tester
            .state<InspectorState>(find.byType(Inspector))
            .controller;

        controller.setMode(InspectorMode.colorPicker);
        await tester.pump();
        expect(controller.modeNotifier.value, InspectorMode.colorPicker);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.alt);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyC);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyC);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.alt);
        await tester.pump();

        expect(controller.modeNotifier.value, InspectorMode.colorPicker);
      },
    );

    testWidgets('respects decimalPlaces from Inspector', (tester) async {
      await tester.pumpWidget(_buildPrecisionBody());
      await tester.tap(find.byIcon(Icons.format_shapes));
      await tester.pump();

      final container =
          tester.renderObject(find.byKey(_containerKey)) as RenderBox;
      final position =
          (container.localToGlobal(Offset.zero) & container.size).center;

      await tester.tapAt(position);
      await tester.pump();

      expect(find.text('100.125 × 100.375'), findsWidgets);
    });

    testWidgets('preserves hundredths with the default precision', (
      tester,
    ) async {
      await tester.pumpWidget(_buildDefaultPrecisionBody());
      await tester.tap(find.byIcon(Icons.format_shapes));
      await tester.pump();

      final container =
          tester.renderObject(find.byKey(_containerKey)) as RenderBox;
      final position =
          (container.localToGlobal(Offset.zero) & container.size).center;

      await tester.tapAt(position);
      await tester.pump();

      expect(find.text('100.25 × 100.75'), findsWidgets);
    });

    testWidgets('render-tree copy honors the configured character budget', (
      tester,
    ) async {
      String? clipboardText;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboardText = (call.arguments as Map?)?['text'] as String?;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );

      await tester.pumpWidget(_buildBody(maxRenderTreeClipboardCharacters: 40));
      await tester.tap(find.byIcon(Icons.format_shapes));
      await tester.pump();

      final container =
          tester.renderObject(find.byKey(_containerKey)) as RenderBox;
      await tester.tapAt(
        (container.localToGlobal(Offset.zero) & container.size).center,
      );
      await tester.pump();
      await tester.tap(find.byIcon(Icons.copy_rounded));
      await tester.pump();

      expect(clipboardText, isNotNull);
      expect(clipboardText, hasLength(40));
      expect(clipboardText, endsWith('\n…'));
      expect(
        find.textContaining('Only the start of the render tree was copied'),
        findsOneWidget,
      );
    });

    test('rejects unsafe render-tree clipboard budgets', () {
      expect(
        () => InspectorController(maxRenderTreeClipboardCharacters: 0),
        throwsArgumentError,
      );
      expect(
        () => InspectorController(
          maxRenderTreeClipboardCharacters:
              InspectorController.maxAllowedRenderTreeClipboardCharacters + 1,
        ),
        throwsArgumentError,
      );
    });

    testWidgets('can hit-test a Container', (tester) async {
      await tester.pumpWidget(_buildBody());
      await tester.tap(find.byIcon(Icons.format_shapes));
      await tester.pump();

      final container =
          tester.renderObject(find.byKey(_containerKey)) as RenderBox;

      final position =
          (container.localToGlobal(Offset.zero) & container.size).center;

      await tester.tapAt(position);
      await tester.pump();

      expect(find.textContaining('DecoratedBox'), findsWidgets);
      expect(find.text('100.00 × 100.00'), findsWidgets);

      await tester.tap(find.byType(BoxInfoPanelWidget));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('50.00'), findsWidgets);
      expect(find.text('150.00'), findsWidgets);
      expect(find.text('border radius'), findsOneWidget);
      expect(find.text('12.00'), findsOneWidget);
    });

    testWidgets('shows shape border radius for Material shapes', (
      tester,
    ) async {
      await tester.pumpWidget(_buildMaterialShapeBody());
      await tester.tap(find.byIcon(Icons.format_shapes));
      await tester.pump();

      final child =
          tester.renderObject(find.byKey(_roundedMaterialChildKey))
              as RenderBox;

      final position = (child.localToGlobal(Offset.zero) & child.size).center;

      await tester.tapAt(position);
      await tester.pump();

      await tester.tap(find.byType(BoxInfoPanelWidget));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('RoundedRectangleBorder'), findsOneWidget);
      expect(find.text('border radius'), findsOneWidget);
      expect(find.text('18.00'), findsOneWidget);
    });

    testWidgets(
      'breadcrumb lets the user reselect an ancestor Row from a Text tap',
      (tester) async {
        await tester.pumpWidget(_buildBreadcrumbBody());

        await tester.tap(find.byIcon(Icons.format_shapes));
        await tester.pump();
        await tester.tapAt(tester.getCenter(find.byKey(_rowTextKey)));
        await tester.pump();

        expect(find.textContaining('Paragraph'), findsWidgets);

        final flexChip = find.text('Flex');
        expect(flexChip, findsOneWidget);

        await tester.tap(flexChip);
        await tester.pump();

        expect(find.textContaining('Flex'), findsWidgets);
        expect(find.text('80.00 × 40.00'), findsWidgets);
      },
    );

    testWidgets(
      "selects a chip's avatar icon instead of routing every tap to the label",
      (tester) async {
        // _RenderChip tests child centers, requiring a second hit test for avatars.
        await tester.pumpWidget(_buildChipIconBody());
        await tester.tap(find.byIcon(Icons.format_shapes));
        await tester.pump();

        final avatar =
            tester.renderObject(find.byKey(_chipIconKey)) as RenderBox;
        await tester.tapAt(
          (avatar.localToGlobal(Offset.zero) & avatar.size).center,
        );
        await tester.pump();

        expect(find.text('18.00 × 18.00'), findsWidgets);
        expect(find.textContaining('RenderParagraph'), findsNothing);
      },
    );

    testWidgets(
      'does not hit-test widgets from routes underneath the active one',
      (tester) async {
        await tester.pumpWidget(_buildNavigationStackBody());

        await tester.tap(find.byKey(_pushButtonKey));
        await tester.pumpAndSettle();
        expect(find.byKey(_page2ContainerKey), findsOneWidget);

        await tester.tap(find.byIcon(Icons.format_shapes));
        await tester.pump();

        final page1 =
            tester.renderObject(find.byKey(_page1ContainerKey)) as RenderBox;
        final position = (page1.localToGlobal(Offset.zero) & page1.size).center;

        await tester.tapAt(position);
        await tester.pump();

        expect(find.text('100.00 × 100.00'), findsNothing);
      },
    );
  });
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int _count = 0;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => setState(() => _count++),
    child: Text('count: $_count'),
  );
}
