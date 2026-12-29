/// Ready-to-copy [ISpectStorage] for **flutter_secure_storage**.
///
/// ## Setup
/// ```dart
/// const storage = SecureKeysStorage(
///   storage: FlutterSecureStorage(),
///   allowsChanges: true,
/// );
/// ```
library;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:ispectify/ispectify.dart';

/// Lets ISpect list and delete the keys of a [FlutterSecureStorage].
///
/// Values are always hidden. The plugin has no call that returns only names,
/// so [keys] calls `readAll()`, keeps the names and drops the values.
final class SecureKeysStorage extends ISpectStorage {
  const SecureKeysStorage({
    required FlutterSecureStorage storage,
    super.allowsChanges,
    super.id = 'flutter_secure_storage',
    super.name = 'Secure storage',
  })  : _storage = storage,
        super(hidesValues: true);

  final FlutterSecureStorage _storage;

  @override
  Future<List<String>> keys() async => (await _storage.readAll()).keys.toList();

  @override
  Future<Object?> read(String key) async =>
      throw UnsupportedError('Secure values are hidden');

  @override
  Future<void> write(String key, Object value) async =>
      throw UnsupportedError('Secure values are hidden');

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}
