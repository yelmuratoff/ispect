import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/storage/storage_screen.dart';
import 'package:ispect/src/features/tools/controllers/app_tools.dart';
import 'package:ispect/src/features/tools/presentation/screens/tools_screen.dart';
import 'package:material_ui/material_ui.dart';

const _secret = 'hunter2-secret-value';

final class _FakeStorage extends ISpectStorage {
  _FakeStorage(
    this.values, {
    super.id = 'prefs',
    super.name = 'Preferences',
    super.hidesValues,
    super.allowsChanges = true,
  });

  final Map<String, Object> values;
  final calls = <String>[];
  bool failsToList = false;

  @override
  Future<List<String>> keys() async {
    calls.add('keys');
    if (failsToList) throw StateError('boom');
    return values.keys.toList();
  }

  @override
  Future<Object?> read(String key) async {
    calls.add('read $key');
    return values[key];
  }

  @override
  Future<void> write(String key, Object value) async {
    calls.add('write $key');
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    calls.add('delete $key');
    values.remove(key);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = ISpectGeneratedLocalizationEn();

  setUp(() {
    ISpect.initialize(
      ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false)),
    );
  });

  tearDown(ISpect.dispose);

  Future<AppTools> pumpStorage(
    WidgetTester tester,
    List<ISpectStorage> storages, {
    Widget Function(AppTools)? home,
  }) async {
    final tools = AppTools(options: ISpectOptions(storages: storages));
    addTearDown(tools.dispose);
    await tester.pumpWidget(
      ISpectScopeController(
        model: ISpectScopeModel(isISpectEnabled: true),
        child: MaterialApp(
          localizationsDelegates: ISpectLocalization.localizationDelegates,
          supportedLocales: ISpectLocalization.supportedLocales,
          home: home?.call(tools) ?? StorageScreen(tools: tools),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return tools;
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('is offered on Tools when the app has a storage', (tester) async {
    await pumpStorage(tester, [
      _FakeStorage({'a': 1}),
    ], home: (tools) => ToolsScreen(tools: tools));

    await tap(tester, l10n.storage);

    expect(find.byType(StorageScreen), findsOneWidget);
    expect(find.text('a'), findsOneWidget);
  });

  testWidgets('lists several storages first', (tester) async {
    await pumpStorage(tester, [
      _FakeStorage({'a': 1}),
      _FakeStorage({'b': 1}, id: 'secure', name: 'Keychain'),
    ]);

    expect(find.text('a'), findsNothing);
    await tap(tester, 'Keychain');

    expect(find.text('b'), findsOneWidget);
  });

  testWidgets('sorts and searches the keys', (tester) async {
    await pumpStorage(tester, [
      _FakeStorage({'zeta': 1, 'alpha': 1}),
    ]);

    expect(
      tester.getTopLeft(find.text('alpha')).dy,
      lessThan(tester.getTopLeft(find.text('zeta')).dy),
    );
    await tester.enterText(find.byType(TextField), 'ZE');
    await tester.pumpAndSettle();

    expect(find.text('alpha'), findsNothing);
    expect(find.text('zeta'), findsOneWidget);
  });

  testWidgets('builds only the visible rows', (tester) async {
    await pumpStorage(tester, [
      _FakeStorage({for (var i = 0; i < 5000; i++) 'key$i': i}),
    ]);

    expect(find.byType(ListTile).evaluate().length, lessThan(40));
  });

  testWidgets('offers to try again when the keys fail to load', (tester) async {
    final storage = _FakeStorage({'a': 1})..failsToList = true;
    await pumpStorage(tester, [storage]);

    expect(find.text(l10n.storageLoadFailed), findsOneWidget);
    storage.failsToList = false;
    await tap(tester, l10n.storageTryAgain);

    expect(find.text('a'), findsOneWidget);
  });

  testWidgets('reads a value only when its entry is opened', (tester) async {
    final storage = _FakeStorage({'greeting': 'hello'});
    await pumpStorage(tester, [storage]);
    expect(storage.calls, ['keys']);

    await tap(tester, 'greeting');

    expect(storage.calls, ['keys', 'read greeting']);
    expect(find.text('hello'), findsOneWidget);
  });

  testWidgets('says that a storage is read only', (tester) async {
    await pumpStorage(tester, [
      _FakeStorage({'greeting': 'hello'}, allowsChanges: false),
    ]);
    expect(find.text(l10n.storageReadOnly), findsOneWidget);

    await tap(tester, 'greeting');

    expect(find.text(l10n.storageReadOnly), findsOneWidget);
    expect(find.text(l10n.storageEdit), findsNothing);
    expect(find.text(l10n.storageDelete), findsNothing);
  });

  testWidgets('asks before deleting a hidden value', (tester) async {
    final storage = _FakeStorage({'token': _secret}, hidesValues: true);
    final tools = await pumpStorage(tester, [storage]);
    await tap(tester, 'token');
    expect(find.text(l10n.storageValuesHidden), findsOneWidget);
    expect(find.text(l10n.storageEdit), findsNothing);

    await tap(tester, l10n.storageDelete);
    expect(find.text(l10n.storageDeleteHidden), findsOneWidget);
    await tap(tester, l10n.cancel);
    expect(storage.values, contains('token'));

    await tap(tester, l10n.storageDelete);
    await tester.tap(find.text(l10n.storageDelete).last);
    await tester.pumpAndSettle();

    expect(storage.values, isEmpty);
    expect(find.text(l10n.screenshotEditorUndo), findsNothing);
    expect(tools.activeChanges, isEmpty);
    expect(storage.calls.where((call) => call.startsWith('read')), isEmpty);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('edits a boolean with a switch', (tester) async {
    final storage = _FakeStorage({'onboarded': false});
    await pumpStorage(tester, [storage]);
    await tap(tester, 'onboarded');
    await tap(tester, l10n.storageEdit);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tap(tester, l10n.storageSave);

    expect(storage.values['onboarded'], isTrue);
    expect(find.text('true'), findsOneWidget);
  });

  testWidgets('keeps a number a number', (tester) async {
    final storage = _FakeStorage({'launches': 3});
    await pumpStorage(tester, [storage]);
    await tap(tester, 'launches');
    await tap(tester, l10n.storageEdit);

    await tester.enterText(find.byType(TextField), 'many');
    await tester.pumpAndSettle();
    expect(find.text(l10n.controlEnterNumber), findsOneWidget);
    await tap(tester, l10n.storageSave);
    expect(storage.values['launches'], 3);

    await tester.enterText(find.byType(TextField), '7');
    await tester.pumpAndSettle();
    await tap(tester, l10n.storageSave);

    expect(storage.values['launches'], 7);
  });

  testWidgets('edits a list of texts as JSON', (tester) async {
    final storage = _FakeStorage({
      'names': <String>['a'],
    });
    await pumpStorage(tester, [storage]);
    await tap(tester, 'names');
    await tap(tester, l10n.storageEdit);

    await tester.enterText(find.byType(TextField), '[1]');
    await tester.pumpAndSettle();
    expect(find.text(l10n.storageEnterList), findsOneWidget);
    await tester.enterText(find.byType(TextField), '["b","c"]');
    await tester.pumpAndSettle();
    await tap(tester, l10n.storageSave);

    expect(storage.values['names'], ['b', 'c']);
  });

  testWidgets('shows other types without an edit button', (tester) async {
    await pumpStorage(tester, [
      _FakeStorage({
        'map': <String, Object>{'a': 1},
      }),
    ]);

    await tap(tester, 'map');

    expect(find.text(l10n.storageEdit), findsNothing);
    expect(find.text(l10n.storageDelete), findsOneWidget);
  });

  testWidgets('never shows a masked value', (tester) async {
    final semantics = tester.ensureSemantics();
    final storage = _FakeStorage({'password': _secret});
    await pumpStorage(tester, [storage]);

    void expectHidden() {
      expect(find.textContaining(_secret), findsNothing);
      expect(find.bySemanticsLabel(RegExp(_secret)), findsNothing);
    }

    await tap(tester, 'password');
    expectHidden();
    await tap(tester, l10n.storageEdit);
    expect(find.text(l10n.storageMasked), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    await tap(tester, l10n.storageSave);
    expect(storage.values['password'], _secret);
    expectHidden();

    await tester.enterText(find.byType(TextField), 'replaced');
    await tester.pumpAndSettle();
    await tap(tester, l10n.storageSave);
    expect(storage.values['password'], 'replaced');

    await tap(tester, l10n.resetAll);
    expect(storage.values['password'], _secret);
    expectHidden();

    await tap(tester, l10n.storageDelete);
    expectHidden();
    await tap(tester, l10n.screenshotEditorUndo);
    expectHidden();
    semantics.dispose();
  });

  for (final MapEntry(key: name, value: stored) in {
    'a JSON text': '{"name":"A","password":"$_secret"}',
    'a link': 'https://example.com/done?token=$_secret',
  }.entries) {
    testWidgets('never shows a secret inside $name', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpStorage(tester, [
        _FakeStorage({'profile': stored}),
      ]);

      await tap(tester, 'profile');

      expect(find.textContaining(_secret), findsNothing);
      expect(find.bySemanticsLabel(RegExp(_secret)), findsNothing);
      await tap(tester, l10n.storageEdit);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(find.textContaining(_secret), findsNothing);
      semantics.dispose();
    });
  }

  testWidgets('shows a value cut next to an emoji', (tester) async {
    await pumpStorage(tester, [
      _FakeStorage({'essay': '${'a ' * 9999}a😀 tail'}),
    ]);

    await tap(tester, 'essay');

    expect(tester.takeException(), isNull);
    expect(find.text(l10n.storageTruncated), findsOneWidget);
  });

  testWidgets('undoes a delete', (tester) async {
    final storage = _FakeStorage({'launches': 3});
    await pumpStorage(tester, [storage]);
    await tap(tester, 'launches');

    await tap(tester, l10n.storageDelete);
    expect(storage.values, isEmpty);
    expect(find.text('launches'), findsNothing);
    expect(find.text(l10n.storageDeleted('launches')), findsOneWidget);

    await tap(tester, l10n.screenshotEditorUndo);

    expect(storage.values['launches'], 3);
    expect(find.text('launches'), findsOneWidget);
  });

  testWidgets('keeps undo readable', (tester) async {
    await pumpStorage(tester, [
      _FakeStorage({'launches': 3}),
    ]);
    await tap(tester, 'launches');
    await tap(tester, l10n.storageDelete);

    final background = tester
        .widget<Material>(
          find
              .descendant(
                of: find.byType(SnackBar),
                matching: find.byType(Material),
              )
              .first,
        )
        .color!;
    for (final text in [
      l10n.storageDeleted('launches'),
      l10n.screenshotEditorUndo,
    ]) {
      final color = tester
          .renderObject<RenderParagraph>(find.text(text))
          .text
          .style!
          .color!;
      final [low, high] = [
        color.computeLuminance(),
        background.computeLuminance(),
      ]..sort();
      expect(
        (high + 0.05) / (low + 0.05),
        greaterThanOrEqualTo(4.5),
        reason: text,
      );
    }

    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('offers undo for ten seconds', (tester) async {
    await pumpStorage(tester, [
      _FakeStorage({'launches': 3}),
    ]);
    await tap(tester, 'launches');
    await tap(tester, l10n.storageDelete);

    await tester.pump(const Duration(seconds: 8));
    expect(find.text(l10n.screenshotEditorUndo), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.text(l10n.screenshotEditorUndo), findsNothing);
  });
}
