import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:ispectify_db_example/storages/flutter_secure_storage_storage.dart';
import 'package:ispectify_db_example/storages/hive_storage.dart';
import 'package:ispectify_db_example/storages/shared_preferences_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _values = <String, Object>{
  'bool': true,
  'int': 7,
  'double': 1.5,
  'text': 'value',
  'texts': <String>['a', 'b'],
};

final class _FailingPreferences extends Fake implements SharedPreferences {
  @override
  Future<bool> setBool(String key, bool value) async => false;

  @override
  Future<bool> setInt(String key, int value) async => false;

  @override
  Future<bool> setDouble(String key, double value) async => false;

  @override
  Future<bool> setString(String key, String value) async => false;

  @override
  Future<bool> setStringList(String key, List<String> value) async => false;

  @override
  Future<bool> remove(String key) async => false;
}

void main() {
  group('SharedPreferencesStorage', () {
    late SharedPreferencesStorage storage;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      storage = SharedPreferencesStorage(
        preferences: await SharedPreferences.getInstance(),
        allowsChanges: true,
      );
    });

    test('returns each type as it was written', () async {
      for (final entry in _values.entries) {
        await storage.write(entry.key, entry.value);
      }

      expect(await storage.keys(), unorderedEquals(_values.keys));
      for (final entry in _values.entries) {
        final value = await storage.read(entry.key);
        expect(value, entry.value);
        expect(value.runtimeType, entry.value.runtimeType);
      }
      expect(await storage.read('texts'), isA<List<String>>());
    });

    test('reads a stored list as a list of texts', () async {
      SharedPreferences.setMockInitialValues({
        'texts': <Object?>['a', 'b'],
      });
      final stored = SharedPreferencesStorage(
        preferences: await SharedPreferences.getInstance(),
      );

      expect(await stored.read('texts'), isA<List<String>>());
      expect(stored.allowsChanges, isFalse);
    });

    test('deletes a key', () async {
      await storage.write('text', 'value');
      await storage.delete('text');

      expect(await storage.keys(), isEmpty);
      expect(await storage.read('text'), isNull);
    });

    test('rejects another type', () async {
      await expectLater(
        storage.write('map', <String, String>{}),
        throwsArgumentError,
      );
      expect(await storage.keys(), isEmpty);
    });

    test('reports a value that was not saved', () async {
      final failing = SharedPreferencesStorage(
        preferences: _FailingPreferences(),
        allowsChanges: true,
      );

      for (final entry in _values.entries) {
        await expectLater(
          failing.write(entry.key, entry.value),
          throwsA(isA<SharedPreferencesSaveException>()),
        );
      }
    });

    test('reports a key that was not deleted', () async {
      final failing = SharedPreferencesStorage(
        preferences: _FailingPreferences(),
        allowsChanges: true,
      );

      await expectLater(
        failing.delete('text'),
        throwsA(isA<SharedPreferencesSaveException>()),
      );
    });
  });

  group('HiveStorage', () {
    late Directory directory;
    late Box<Object?> box;
    late HiveStorage storage;

    setUp(() async {
      directory = Directory.systemTemp.createTempSync('hive_storage_');
      Hive.init(directory.path);
      box = await Hive.openBox<Object?>('settings');
      storage = HiveStorage(box: box, allowsChanges: true);
    });

    tearDown(() async {
      await Hive.close();
      directory.deleteSync(recursive: true);
    });

    test('returns each type after the box is opened again', () async {
      for (final entry in _values.entries) {
        await storage.write(entry.key, entry.value);
      }
      await box.close();
      final reopened = HiveStorage(
        box: await Hive.openBox<Object?>('settings'),
      );

      expect(await reopened.keys(), unorderedEquals(_values.keys));
      for (final entry in _values.entries) {
        expect(await reopened.read(entry.key), entry.value);
      }
      expect(await reopened.read('texts'), isA<List<String>>());
    });

    test('leaves out keys that are not text', () async {
      await box.put(1, 'number key');
      await box.put('text', 'value');

      expect(await storage.keys(), ['text']);
    });

    test('deletes a key', () async {
      await storage.write('text', 'value');
      await storage.delete('text');

      expect(await storage.keys(), isEmpty);
      expect(await storage.read('text'), isNull);
    });
  });

  group('SecureKeysStorage', () {
    const client = FlutterSecureStorage();
    const storage = SecureKeysStorage(storage: client, allowsChanges: true);

    setUp(
      () => FlutterSecureStorage.setMockInitialValues({'token': 'secret'}),
    );

    test('hides values and lists names', () async {
      expect(storage.hidesValues, isTrue);
      expect(await storage.keys(), ['token']);
    });

    test('deletes a key', () async {
      await storage.delete('token');

      expect(await storage.keys(), isEmpty);
    });

    test('refuses to read and write', () async {
      await expectLater(storage.read('token'), throwsUnsupportedError);
      await expectLater(
        storage.write('token', 'other'),
        throwsUnsupportedError,
      );
      expect(await client.read(key: 'token'), 'secret');
    });
  });
}
