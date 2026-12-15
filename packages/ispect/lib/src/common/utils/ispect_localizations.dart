import 'package:ispect/ispect.dart';
import 'package:material_ui/material_ui.dart';

/// Localization helper for ISpect.
///
/// The canonical API is [delegate], which returns ISpect's own localization
/// delegate (used by the debug-only screens, panels, log viewer) merged with
/// the host app's delegates. Material/Cupertino/Widgets globals are owned by
/// the host app and must not be mutated by an ISpect helper, especially in
/// release builds where ISpect is otherwise inert.
///
/// Typical usage:
///
/// ```dart
/// MaterialApp(
///   localizationsDelegates: [
///     GlobalMaterialLocalizations.delegate,
///     GlobalCupertinoLocalizations.delegate,
///     GlobalWidgetsLocalizations.delegate,
///     ...ISpectLocalizations.delegate(),
///   ],
/// )
/// ```
final class ISpectLocalizations {
  /// Returns ISpect's localization delegate concatenated with [delegates].
  ///
  /// When `kISpectEnabled` is `false`, returns [delegates] unchanged so the
  /// helper is a true no-op in release builds.
  static List<LocalizationsDelegate<Object>> delegate({
    List<LocalizationsDelegate<Object>> delegates = const [],
  }) {
    if (!kISpectEnabled) return delegates;
    return [ISpectGeneratedLocalization.delegate, ...delegates];
  }
}
