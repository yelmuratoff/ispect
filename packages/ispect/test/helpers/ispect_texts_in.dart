import 'package:ispect/ispect.dart';
import 'package:material_ui/material_ui.dart';

/// Loads the ISpect texts of [locale] whatever the locale of the app is.
final class ISpectTextsIn
    extends LocalizationsDelegate<ISpectGeneratedLocalization> {
  const ISpectTextsIn(this.locale);

  final Locale locale;

  @override
  bool isSupported(Locale _) => true;

  @override
  Future<ISpectGeneratedLocalization> load(Locale _) =>
      ISpectGeneratedLocalization.delegate.load(locale);

  @override
  bool shouldReload(ISpectTextsIn old) => old.locale != locale;
}
