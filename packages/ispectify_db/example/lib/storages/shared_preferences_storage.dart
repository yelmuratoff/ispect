/// Ready-to-copy [ISpectStorage] for **shared_preferences**.
///
/// ## Setup
/// ```dart
/// final storage = SharedPreferencesStorage(
///   preferences: await SharedPreferences.getInstance(),
///   allowsChanges: true,
/// );
/// ```
library;

import 'package:ispectify/ispectify.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lets ISpect browse [SharedPreferences].
final class SharedPreferencesStorage extends ISpectStorage {
  const SharedPreferencesStorage({
    required SharedPreferences preferences,
    super.allowsChanges,
    super.id = 'shared_preferences',
    super.name = 'SharedPreferences',
  }) : _preferences = preferences;

  final SharedPreferences _preferences;

  @override
  Future<List<String>> keys() async => _preferences.getKeys().toList();

  @override
  Future<Object?> read(String key) async {
    final value = _preferences.get(key);
    return value is List ? value.cast<String>().toList() : value;
  }

  @override
  Future<void> write(String key, Object value) async {
    switch (value) {
      case final bool flag:
        await _preferences.setBool(key, flag);
      case final int number:
        await _preferences.setInt(key, number);
      case final double number:
        await _preferences.setDouble(key, number);
      case final String text:
        await _preferences.setString(key, text);
      case final List<String> texts:
        await _preferences.setStringList(key, texts);
      default:
        throw ArgumentError(
          'SharedPreferences cannot save ${value.runtimeType}',
        );
    }
  }

  @override
  Future<void> delete(String key) async {
    await _preferences.remove(key);
  }
}
