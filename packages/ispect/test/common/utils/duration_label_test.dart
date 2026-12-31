import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/src/common/utils/duration_label.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_ckb.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_ru.dart';

void main() {
  final en = ISpectGeneratedLocalizationEn();

  for (final (duration, label) in const [
    (Duration.zero, '0 ms'),
    (Duration(milliseconds: 999), '999 ms'),
    (Duration(seconds: 1), '1 s'),
    (Duration(milliseconds: 2840), '2.8 s'),
    (Duration(milliseconds: 9999), '9.9 s'),
    (Duration(milliseconds: 10900), '10 s'),
    (Duration(milliseconds: 59999), '59 s'),
    (Duration(minutes: 1), '1 min'),
    (Duration(seconds: 91), '1 min 31 s'),
    (Duration(hours: 1), '1 h'),
    (Duration(hours: 26, minutes: 5, seconds: 9), '26 h 5 min'),
  ]) {
    test('$duration reads "$label"', () {
      expect(en.durationLabel(duration), label);
    });
  }

  test('a language without number rules uses the English ones', () {
    expect(
      ISpectGeneratedLocalizationCkb().durationLabel(
        const Duration(milliseconds: 2840),
      ),
      contains('2.8'),
    );
  });

  test('short offsets can stay in seconds', () {
    expect(
      en.durationLabel(const Duration(milliseconds: 240), inSeconds: true),
      '0.2 s',
    );
  });

  test('units and the decimal mark follow the language', () {
    expect(
      ISpectGeneratedLocalizationRu().durationLabel(
        const Duration(milliseconds: 2840),
      ),
      '2,8 с',
    );
    expect(
      ISpectGeneratedLocalizationRu().durationLabel(
        const Duration(seconds: 91),
      ),
      '1 мин 31 с',
    );
  });
}
