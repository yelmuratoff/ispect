import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/storage/storage_controller.dart';

const _secret = 'hunter2-secret-value';

final class _FakeStorage extends ISpectStorage {
  _FakeStorage(this.values, {super.hidesValues, super.allowsChanges = true})
    : super(id: 'prefs', name: 'Preferences');

  final Map<String, Object> values;
  final calls = <String>[];
  final failing = <String>{};

  void _call(String method, [String? key]) {
    calls.add(key == null ? method : '$method $key');
    if (failing.contains(method)) throw StateError('boom $_secret');
  }

  @override
  Future<List<String>> keys() async {
    _call('keys');
    return values.keys.toList();
  }

  @override
  Future<Object?> read(String key) async {
    _call('read', key);
    return values[key];
  }

  @override
  Future<void> write(String key, Object value) async {
    _call('write', key);
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _call('delete', key);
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

  StorageController controllerOf(ISpectStorage storage) {
    final controller = StorageController()..storages = [storage];
    addTearDown(controller.dispose);
    return controller;
  }

  List<String> messages() => [
    for (final log in ISpect.logger.history) '${log.message}',
  ];

  String everything() => [
    for (final log in ISpect.logger.history)
      '${log.message} ${log.additionalData} ${log.exception} ${log.error}',
  ].join('\n');

  test('sorts the keys and never lists the pinned rules', () async {
    final controller = controllerOf(
      _FakeStorage({'b': 1, ISpectNetworkRules.pinnedRulesKey: '[]', 'a': 2}),
    );

    expect(await controller.keys('prefs'), ['a', 'b']);
  });

  test('answers null when the keys cannot be listed', () async {
    final storage = _FakeStorage({'a': 1})..failing.add('keys');
    final controller = controllerOf(storage);

    expect(await controller.keys('prefs'), isNull);
    expect(everything(), isNot(contains(_secret)));
  });

  test('keeps the type of a value', () async {
    final storage = _FakeStorage({'count': 1});
    final controller = controllerOf(storage);

    expect(await controller.write('prefs', 'count', '2'), isFalse);
    expect(storage.calls, ['read count']);

    expect(await controller.write('prefs', 'count', 2), isTrue);
    expect(storage.values['count'], 2);
    expect(messages(), contains('ISpect changed Preferences count'));
    final change = controller.activeChanges.single;
    expect(change.label(l10n), 'Preferences: count changed');
    expect(change.summary, 'Preferences count changed');
  });

  test('does not list a value that was changed back', () async {
    final controller = controllerOf(_FakeStorage({'count': 1}));

    await controller.write('prefs', 'count', 2);
    await controller.write('prefs', 'count', 1);

    expect(controller.activeChanges, isEmpty);
  });

  test('never reads or writes a storage that hides values', () async {
    final storage = _FakeStorage({'token': _secret}, hidesValues: true);
    final controller = controllerOf(storage);

    expect((await controller.read('prefs', 'token')).value, isNull);
    expect(await controller.write('prefs', 'token', 'x'), isFalse);
    final deletion = await controller.delete('prefs', 'token');
    await controller.resetChanges();

    expect(deletion.done, isTrue);
    expect(deletion.undo, isNull);
    expect(storage.calls, ['delete token']);
    expect(controller.activeChanges, isEmpty);
    expect(
      ISpect.logger.history.where((log) => log.key == 'app-change'),
      hasLength(1),
    );
  });

  test('changes nothing unless the storage allows it', () async {
    final storage = _FakeStorage({'a': 1}, allowsChanges: false);
    final controller = controllerOf(storage);

    expect(await controller.write('prefs', 'a', 2), isFalse);
    expect((await controller.delete('prefs', 'a')).done, isFalse);
    expect(storage.calls, isEmpty);
  });

  test('reset restores the value before the first change', () async {
    final storage = _FakeStorage({'count': 1});
    final controller = controllerOf(storage);
    await controller.write('prefs', 'count', 2);
    await controller.write('prefs', 'count', 3);

    expect(await controller.resetChanges(), isTrue);

    expect(storage.values['count'], 1);
    expect(controller.activeChanges, isEmpty);
    expect(messages(), contains('ISpect restored Preferences count'));
  });

  test('reset keeps a value the app wrote itself', () async {
    final storage = _FakeStorage({'count': 1, 'gone': 1});
    final controller = controllerOf(storage);
    await controller.write('prefs', 'count', 2);
    await controller.delete('prefs', 'gone');
    storage.values
      ..['count'] = 9
      ..['gone'] = 8;

    expect(await controller.resetChanges(), isTrue);

    expect(storage.values, {'count': 9, 'gone': 8});
    expect(controller.activeChanges, isEmpty);
  });

  test('reset restores a key that is still missing', () async {
    final storage = _FakeStorage({'gone': 1});
    final controller = controllerOf(storage);
    await controller.delete('prefs', 'gone');
    expect(
      controller.activeChanges.single.label(l10n),
      'Preferences: gone deleted',
    );

    await controller.resetChanges();

    expect(storage.values['gone'], 1);
  });

  test('a read drops a change the app has overwritten', () async {
    final storage = _FakeStorage({'count': 1});
    final controller = controllerOf(storage);
    await controller.write('prefs', 'count', 2);
    storage.values['count'] = 9;

    await controller.read('prefs', 'count');

    expect(controller.activeChanges, isEmpty);
  });

  test('undo writes the same object back', () async {
    final list = <String>['a', 'b'];
    final storage = _FakeStorage({'names': list});
    final controller = controllerOf(storage);
    final deletion = await controller.delete('prefs', 'names');

    expect(await deletion.undo!(), isTrue);

    expect(storage.values['names'], same(list));
    expect(controller.activeChanges, isEmpty);
    expect(messages(), contains('ISpect restored Preferences names'));
  });

  test('undo keeps a value the app wrote after the delete', () async {
    final storage = _FakeStorage({'count': 1});
    final controller = controllerOf(storage);
    final deletion = await controller.delete('prefs', 'count');
    storage.values['count'] = 5;

    await deletion.undo!();

    expect(storage.values['count'], 5);
  });

  test('a failed write is logged and not listed', () async {
    final storage = _FakeStorage({'greeting': 'hello'})..failing.add('write');
    final controller = controllerOf(storage);

    expect(await controller.write('prefs', 'greeting', 'bye'), isFalse);

    expect(controller.activeChanges, isEmpty);
    expect(everything(), contains('could not write to Preferences greeting'));
    expect(everything(), isNot(contains(_secret)));
  });

  test('a failed reset keeps the change listed', () async {
    final storage = _FakeStorage({'count': 1});
    final controller = controllerOf(storage);
    await controller.write('prefs', 'count', 2);
    storage.failing.add('write');

    expect(await controller.resetChanges(), isFalse);
    expect(controller.activeChanges, hasLength(1));
  });

  test('a secret value is in no log or change', () async {
    final storage = _FakeStorage({'password': _secret});
    final controller = controllerOf(storage);

    final read = await controller.read('prefs', 'password');
    expect(read.value!.isMasked, isTrue);
    expect(read.value!.text, isNot(contains(_secret)));
    expect(read.value!.editText, isEmpty);

    await controller.write('prefs', 'password', '$_secret-2');
    final change = controller.activeChanges.single;
    final deletion = await controller.delete('prefs', 'password');
    await deletion.undo!();
    await controller.resetChanges();

    expect(change.summary, isNot(contains(_secret)));
    expect(change.label(l10n), isNot(contains(_secret)));
    expect(everything(), isNot(contains(_secret)));
  });

  test('masks secrets inside a value of a harmless key', () async {
    final controller = controllerOf(
      _FakeStorage({
        'profile': '{"name":"A","password":"$_secret"}',
        'callback': 'https://example.com/done?token=$_secret',
        'history': <String>['https://example.com/done?token=$_secret'],
        'nested': <String, Object>{'raw': '{"password":"$_secret"}'},
      }),
    );

    for (final key in ['profile', 'callback', 'history', 'nested']) {
      final value = (await controller.read('prefs', key)).value!;

      expect(value.text, isNot(contains(_secret)), reason: key);
      expect(value.isMasked, isTrue, reason: key);
      expect(value.editText, isEmpty, reason: key);
    }
  });

  test('shows the start of a very long harmless value', () async {
    final controller = controllerOf(_FakeStorage({'essay': 'word ' * 100000}));

    final value = (await controller.read('prefs', 'essay')).value!;

    expect(value.text, ('word ' * 100000).substring(0, value.text.length));
    expect(value.text.length, kStorageValueMaxLength);
    expect(value.isTruncated, isTrue);
    expect(value.isMasked, isFalse);
    expect(value.isEditable, isFalse);
  });

  test('never cuts a character in half', () async {
    final controller = controllerOf(
      _FakeStorage({'essay': '${'a ' * 9999}a😀 tail'}),
    );

    final value = (await controller.read('prefs', 'essay')).value!;

    expect(value.text, '${'a ' * 9999}a');
    expect(value.isTruncated, isTrue);
  });

  test('takes any number where numbers are one type', () async {
    final storage = _FakeStorage({'whole': 4, 'decimal': 4.5});
    final controller = StorageController(unifiedNumbers: true)
      ..storages = [storage];
    addTearDown(controller.dispose);

    final value = (await controller.read('prefs', 'whole')).value!;

    expect(value.kind, StorageValueKind.decimal);
    expect(await controller.write('prefs', 'whole', 4.5), isTrue);
    expect(await controller.write('prefs', 'decimal', 4), isTrue);
    expect(storage.values, {'whole': 4.5, 'decimal': 4});
  });

  test('keeps whole and decimal numbers apart elsewhere', () async {
    final controller = StorageController(unifiedNumbers: false)
      ..storages = [
        _FakeStorage({'whole': 4, 'decimal': 4.5}),
      ];
    addTearDown(controller.dispose);

    expect(await controller.write('prefs', 'whole', 4.5), isFalse);
    expect(await controller.write('prefs', 'decimal', 4), isFalse);
  });

  test('cuts a long value', () async {
    final controller = controllerOf(_FakeStorage({'essay': 'word ' * 10000}));

    final value = (await controller.read('prefs', 'essay')).value!;

    expect(value.text.length, lessThanOrEqualTo(kStorageValueMaxLength));
  });

  test('parses only the type of the value', () {
    expect(parseStorageValue(StorageValueKind.integer, ' 4 '), 4);
    expect(parseStorageValue(StorageValueKind.integer, '4.5'), isNull);
    expect(parseStorageValue(StorageValueKind.decimal, '4,5'), 4.5);
    expect(parseStorageValue(StorageValueKind.textList, '["a"]'), ['a']);
    expect(parseStorageValue(StorageValueKind.textList, '[1]'), isNull);
    expect(parseStorageValue(StorageValueKind.textList, '['), isNull);
  });
}
