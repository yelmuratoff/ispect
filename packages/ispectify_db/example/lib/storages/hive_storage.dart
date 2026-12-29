/// Ready-to-copy [ISpectStorage] for **hive_ce** (Hive Community Edition).
///
/// ## Setup
/// ```dart
/// final storage = HiveStorage(
///   box: await Hive.openBox<Object?>('settings'),
///   allowsChanges: true,
/// );
/// ```
library;

import 'package:hive_ce/hive.dart';
import 'package:ispectify/ispectify.dart';

/// Lets ISpect browse an open Hive [Box].
///
/// Keys that are not text are left out.
final class HiveStorage extends ISpectStorage {
  HiveStorage({
    required Box<Object?> box,
    super.allowsChanges,
  })  : _box = box,
        super(id: 'hive:${box.name}', name: 'Hive ${box.name}');

  final Box<Object?> _box;

  @override
  Future<List<String>> keys() async => _box.keys.whereType<String>().toList();

  @override
  Future<Object?> read(String key) async {
    final value = _box.get(key);
    return value is List && value.every((item) => item is String)
        ? value.cast<String>().toList()
        : value;
  }

  @override
  Future<void> write(String key, Object value) => _box.put(key, value);

  @override
  Future<void> delete(String key) => _box.delete(key);
}
