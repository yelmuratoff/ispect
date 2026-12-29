import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/controls/controls_screen.dart';
import 'package:ispect/src/features/tools/controllers/app_tools.dart';
import 'package:ispect/src/features/tools/presentation/screens/tools_screen.dart';
import 'package:material_ui/material_ui.dart';

enum _Env { dev, prod }

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = ISpectGeneratedLocalizationEn();

  setUp(() {
    ISpect.initialize(
      ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false)),
    );
  });
  tearDown(ISpect.dispose);

  AppTools toolsFor(List<ISpectControl> controls) {
    final tools = AppTools(
      options: ISpectOptions(controls: controls),
      rules: ISpectNetworkRules(),
    );
    addTearDown(tools.dispose);
    return tools;
  }

  Future<void> pumpScreen(WidgetTester tester, AppTools tools) async {
    tester.view
      ..physicalSize = const Size(800, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ISpectScopeController(
        model: ISpectScopeModel(isISpectEnabled: true),
        child: MaterialApp(
          localizationsDelegates: ISpectLocalization.localizationDelegates,
          home: ControlsScreen(tools: tools),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  List<String> changeLog() => [
    for (final log in ISpect.logger.history)
      if (log.key == ISpectLogType.appChange.key) log.message!,
  ];

  List<String> allLog() => [
    for (final log in ISpect.logger.history)
      '${log.message} ${log.exception} ${log.error}',
  ];

  Finder identified(String identifier) => find.byWidgetPredicate(
    (widget) =>
        widget is Semantics && widget.properties.identifier == identifier,
  );

  Finder inside(String identifier, Type type) =>
      find.descendant(of: identified(identifier), matching: find.byType(type));

  testWidgets('a toggle is written, listed and reset', (tester) async {
    var on = false;
    final tools = toolsFor([
      ISpectToggleControl(
        id: 'flag',
        label: 'New checkout',
        description: 'The second design',
        read: () => on,
        write: (value) => on = value,
      ),
    ]);
    await pumpScreen(tester, tools);
    expect(find.text('The second design'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(on, isTrue);
    expect(changeLog(), ['ISpect changed New checkout: off → on']);
    expect(
      tools.activeChanges.single.label(l10n),
      'New checkout: ${l10n.displayOn}',
    );

    expect(await tools.resetAll(), isTrue);
    await tester.pumpAndSettle();

    expect(on, isFalse);
    expect(tools.activeChanges, isEmpty);
  });

  testWidgets('writing the baseline back by hand ends the change', (
    tester,
  ) async {
    var on = false;
    final tools = toolsFor([
      ISpectToggleControl(
        id: 'flag',
        label: 'Flag',
        read: () => on,
        write: (value) => on = value,
      ),
    ]);
    await pumpScreen(tester, tools);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(tools.activeChanges, isEmpty);
  });

  testWidgets('a choice shows names and writes the selected value', (
    tester,
  ) async {
    var env = _Env.dev;
    final tools = toolsFor([
      ISpectChoiceControl<_Env>(
        id: 'env',
        label: 'Environment',
        choices: _Env.values,
        read: () => env,
        write: (value) => env = value,
      ),
    ]);
    await pumpScreen(tester, tools);

    await tester.tap(find.widgetWithText(ChoiceChip, 'prod'));
    await tester.pumpAndSettle();

    expect(env, _Env.prod);
    expect(changeLog(), ['ISpect changed Environment: dev → prod']);
  });

  testWidgets('a value outside the choices is shown with no selection', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      toolsFor([
        ISpectChoiceControl<int>(
          id: 'size',
          label: 'Size',
          choices: const [1, 2],
          choiceLabel: (value) => 'size $value',
          read: () => 7,
          write: (_) {},
        ),
      ]),
    );

    expect(find.text('size 7'), findsOneWidget);
    expect(
      tester.widgetList<ChoiceChip>(find.byType(ChoiceChip)),
      everyElement(
        isA<ChoiceChip>().having((c) => c.selected, 'selected', isFalse),
      ),
    );
  });

  testWidgets('a number steps within its range and rejects other text', (
    tester,
  ) async {
    num limit = 9;
    final tools = toolsFor([
      ISpectNumberControl(
        id: 'limit',
        label: 'Limit',
        min: 0,
        max: 10,
        unit: 'ms',
        read: () => limit,
        write: (value) => limit = value,
      ),
    ]);
    await pumpScreen(tester, tools);
    const id = 'ispect-tools-control-limit';

    await tester.tap(identified('$id-plus'));
    await tester.pumpAndSettle();
    expect(limit, 10);
    expect(
      tester.widget<IconButton>(inside('$id-plus', IconButton)).onPressed,
      isNull,
    );

    for (final text in ['abc', '11']) {
      await tester.enterText(find.byType(TextField), text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(find.text(l10n.controlRange('0', '10')), findsOneWidget);
      expect(limit, 10);
    }

    await tester.enterText(find.byType(TextField), '3');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(limit, 3);
    expect(tools.activeChanges.single.summary, 'Limit: 3 ms');
  });

  String fieldText(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField)).controller!.text;

  Future<void> submit(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  Future<void> focusAndLeave(WidgetTester tester) async {
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
  }

  for (final (name, fails) in [('throws', true), ('is ignored', false)]) {
    testWidgets('a number write that $name shows the value read back', (
      tester,
    ) async {
      var writes = 0;
      await pumpScreen(
        tester,
        toolsFor([
          ISpectNumberControl(
            id: 'limit',
            label: 'Limit',
            min: 0,
            max: 10,
            read: () => 10,
            write: (_) {
              writes++;
              if (fails) throw StateError('broken');
            },
          ),
        ]),
      );

      await submit(tester, '3');

      expect(fieldText(tester), '10');
      expect(
        find.text(l10n.controlWriteFailed),
        fails ? findsOneWidget : findsNothing,
      );
      expect(writes, 1);

      await focusAndLeave(tester);

      expect(writes, 1);
    });
  }

  testWidgets('a number clamped to the current value is shown', (tester) async {
    num limit = 5;
    var writes = 0;
    await pumpScreen(
      tester,
      toolsFor([
        ISpectNumberControl(
          id: 'limit',
          label: 'Limit',
          read: () => limit,
          write: (value) {
            writes++;
            limit = value > 5 ? 5 : value;
          },
        ),
      ]),
    );

    await submit(tester, '8');

    expect(fieldText(tester), '5');
    expect(writes, 1);

    await focusAndLeave(tester);

    expect(writes, 1);
  });

  testWidgets('new closures keep the text being typed', (tester) async {
    var writes = 0;
    ISpectNumberControl control() => ISpectNumberControl(
      id: 'limit',
      label: 'Limit',
      read: () => 10,
      write: (_) => writes++,
    );
    final tools = toolsFor([control()]);
    await pumpScreen(tester, tools);

    await tester.enterText(find.byType(TextField), '7');
    tools.options = ISpectOptions(controls: [control()]);
    await tester.pumpAndSettle();

    expect(fieldText(tester), '7');
    expect(writes, 0);
  });

  testWidgets('an action runs, is logged and is not a change', (tester) async {
    var runs = 0;
    final tools = toolsFor([
      ISpectActionControl(id: 'clear', label: 'Clear cache', run: () => runs++),
    ]);
    await pumpScreen(tester, tools);

    await tester.tap(find.text(l10n.controlRun));
    await tester.pumpAndSettle();

    expect(runs, 1);
    expect(changeLog(), ['ISpect ran Clear cache']);
    expect(tools.activeChanges, isEmpty);
  });

  for (final isAsync in [false, true]) {
    final when = isAsync ? 'later' : 'at once';
    testWidgets('a write that throws $when is shown', (tester) async {
      final tools = toolsFor([
        ISpectToggleControl(
          id: 'flag',
          label: 'Flag',
          read: () => false,
          write: isAsync
              ? (_) async => throw StateError('secret-value')
              : (_) => throw StateError('secret-value'),
        ),
      ]);
      await pumpScreen(tester, tools);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text(l10n.controlWriteFailed), findsOneWidget);
      expect(tools.activeChanges, isEmpty);
      expect(changeLog(), isEmpty);
      expect(allLog().join(), contains('control "flag"'));
      expect(allLog().join(), isNot(contains('secret-value')));
    });
  }

  testWidgets('a read that throws is shown and nothing is written', (
    tester,
  ) async {
    var writes = 0;
    await pumpScreen(
      tester,
      toolsFor([
        ISpectToggleControl(
          id: 'flag',
          label: 'Flag',
          read: () => throw StateError('broken'),
          write: (_) => writes++,
        ),
      ]),
    );

    expect(tester.takeException(), isNull);
    expect(find.text(l10n.controlReadFailed), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
    expect(writes, 0);
  });

  testWidgets('one failed reset leaves the others reset', (tester) async {
    var first = false;
    var second = false;
    var broken = false;
    final tools = toolsFor([
      ISpectToggleControl(
        id: 'first',
        label: 'First',
        read: () => first,
        write: (value) => broken ? throw StateError('broken') : first = value,
      ),
      ISpectToggleControl(
        id: 'second',
        label: 'Second',
        read: () => second,
        write: (value) => second = value,
      ),
    ]);
    await tools.controls.write('first', true);
    await tools.controls.write('second', true);
    broken = true;

    expect(await tools.resetAll(), isFalse);

    expect(second, isFalse);
    expect(tools.activeChanges.single.id, 'control:first');
  });

  testWidgets('a running write keeps one control busy and reset waits', (
    tester,
  ) async {
    var slow = false;
    var other = false;
    final gate = Completer<void>();
    final tools = toolsFor([
      ISpectToggleControl(
        id: 'slow',
        label: 'Slow',
        read: () => slow,
        write: (value) async {
          if (value) await gate.future;
          slow = value;
        },
      ),
      ISpectToggleControl(
        id: 'other',
        label: 'Other',
        read: () => other,
        write: (value) => other = value,
      ),
    ]);
    await pumpScreen(tester, tools);

    await tester.tap(find.byType(Switch).first);
    await tester.pump();

    expect(tester.widget<Switch>(find.byType(Switch).first).onChanged, isNull);
    await tester.tap(find.byType(Switch).last);
    await tester.pump();
    expect(other, isTrue);

    bool? reset;
    unawaited(tools.resetAll().then((value) => reset = value));
    await tester.pump();
    expect(reset, isNull);
    gate.complete();
    await tester.pumpAndSettle();

    expect(reset, isTrue);

    expect(slow, isFalse);
    expect(other, isFalse);
  });

  testWidgets('a value the app changed itself is not overwritten', (
    tester,
  ) async {
    num value = 1;
    final tools = toolsFor([
      ISpectNumberControl(
        id: 'n',
        label: 'N',
        read: () => value,
        write: (next) => value = next,
      ),
    ]);
    await tools.controls.write('n', 2);
    value = 5;

    expect(await tools.resetAll(), isTrue);

    expect(value, 5);
    expect(tools.activeChanges, isEmpty);
  });

  testWidgets('read is called for the screen, a write and a resume only', (
    tester,
  ) async {
    var on = false;
    var reads = 0;
    final tools = toolsFor([
      ISpectToggleControl(
        id: 'flag',
        label: 'Flag',
        read: () {
          reads++;
          return on;
        },
        write: (value) => on = value,
      ),
    ]);
    expect(reads, 0);

    await pumpScreen(tester, tools);
    expect(reads, 1);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(reads, 3);

    on = false;
    [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    await tester.pumpAndSettle();

    expect(reads, 4);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
  });

  testWidgets('a secret value stays out of the log, bar and summary', (
    tester,
  ) async {
    var token = 'first-secret-value';
    final tools = toolsFor([
      ISpectChoiceControl<String>(
        id: 'token',
        label: 'Session',
        choices: const ['first-secret-value', 'second-secret-value'],
        read: () => token,
        write: (value) => token = value,
      ),
    ]);
    await pumpScreen(tester, tools);

    await tester.tap(find.widgetWithText(ChoiceChip, 'second-secret-value'));
    await tester.pumpAndSettle();

    final change = tools.activeChanges.single;
    for (final text in [...changeLog(), change.summary, change.label(l10n)]) {
      expect(text, isNot(contains('secret-value')));
    }
  });

  testWidgets('new closures keep the change and its baseline', (tester) async {
    var on = false;
    ISpectToggleControl control() => ISpectToggleControl(
      id: 'flag',
      label: 'Flag',
      read: () => on,
      write: (value) => on = value,
    );
    final tools = toolsFor([control()]);
    await tools.controls.write('flag', true);

    tools.options = ISpectOptions(controls: [control()]);

    expect(tools.activeChanges, hasLength(1));
    expect(await tools.resetAll(), isTrue);
    expect(on, isFalse);
  });

  testWidgets('a removed control leaves the changes', (tester) async {
    var on = false;
    final tools = toolsFor([
      ISpectToggleControl(
        id: 'flag',
        label: 'Flag',
        read: () => on,
        write: (value) => on = value,
      ),
    ]);
    await tools.controls.write('flag', true);

    tools.options = const ISpectOptions();

    expect(tools.activeChanges, isEmpty);
    expect(tools.isConfigured, isFalse);
    expect(await tools.resetAll(), isTrue);
    expect(on, isTrue);
  });

  testWidgets('the first of two controls with one id wins', (tester) async {
    final messages = <String>[];
    final original = debugPrint;
    debugPrint = (message, {wrapWidth}) => messages.add(message ?? '');
    final AppTools tools;
    try {
      tools = toolsFor([
        ISpectActionControl(id: 'same', label: 'First', run: () {}),
        ISpectActionControl(id: 'same', label: 'Second', run: () {}),
      ]);
    } finally {
      debugPrint = original;
    }

    expect(tools.controls.controls.single.label, 'First');
    expect(messages.single, contains('"same"'));
  });

  testWidgets('Tools lists Controls only when the app declared one', (
    tester,
  ) async {
    Widget app(AppTools tools) => ISpectScopeController(
      model: ISpectScopeModel(isISpectEnabled: true),
      child: MaterialApp(
        localizationsDelegates: ISpectLocalization.localizationDelegates,
        home: ToolsScreen(tools: tools),
      ),
    );

    await tester.pumpWidget(app(toolsFor(const [])));
    await tester.pumpAndSettle();
    expect(identified('ispect-tools-controls'), findsNothing);

    final declared = toolsFor([
      ISpectActionControl(id: 'a', label: 'A', run: () {}),
    ]);
    expect(declared.isConfigured, isTrue);
    await tester.pumpWidget(app(declared));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.controls));
    await tester.pumpAndSettle();

    expect(find.byType(ControlsScreen), findsOneWidget);
  });
}
