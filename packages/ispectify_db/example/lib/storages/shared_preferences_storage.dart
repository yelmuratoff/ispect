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

/// Thrown when [SharedPreferences] reports that a change was not saved.
final class SharedPreferencesSaveException implements Exception {
  const SharedPreferencesSaveException();

  @override
  String toString() => 'SharedPreferences did not save the change';
}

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
    final saved = await switch (value) {
      final bool flag => _preferences.setBool(key, flag),
      final int number => _preferences.setInt(key, number),
      final double number => _preferences.setDouble(key, number),
      final String text => _preferences.setString(key, text),
      final List<String> texts => _preferences.setStringList(key, texts),
      _ => throw ArgumentError(
          'SharedPreferences cannot save ${value.runtimeType}',
        ),
    };
    if (!saved) throw const SharedPreferencesSaveException();
  }

  @override
  Future<void> delete(String key) async {
    final deleted = await _preferences.remove(key);
    if (!deleted) throw const SharedPreferencesSaveException();
  }
}
