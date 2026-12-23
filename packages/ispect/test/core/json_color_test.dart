import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('JsonColors.statusCodeColors', () {
    test('2xx maps to the success pair', () {
      expect(JsonColors.statusCodeColors(200), (
        JsonColors.statusSuccess,
        JsonColors.statusSuccessDark,
      ));
      expect(JsonColors.statusCodeColors(299), (
        JsonColors.statusSuccess,
        JsonColors.statusSuccessDark,
      ));
    });

    test('3xx maps to the warning pair (boundary at 300)', () {
      expect(JsonColors.statusCodeColors(300), (
        JsonColors.statusWarning,
        JsonColors.statusWarningDark,
      ));
      expect(JsonColors.statusCodeColors(399), (
        JsonColors.statusWarning,
        JsonColors.statusWarningDark,
      ));
    });

    test('4xx and 5xx map to the error pair (boundary at 400)', () {
      expect(JsonColors.statusCodeColors(400), (
        JsonColors.statusError,
        JsonColors.statusErrorDark,
      ));
      expect(JsonColors.statusCodeColors(503), (
        JsonColors.statusError,
        JsonColors.statusErrorDark,
      ));
    });
  });

  test('status text is readable on its own tint in both themes', () {
    double contrast(Color a, Color b) {
      final [low, high] = [a.computeLuminance(), b.computeLuminance()]..sort();
      return (high + 0.05) / (low + 0.05);
    }

    for (final (brightness, surface) in const [
      (Brightness.light, Color(0xFFF1F1F4)),
      (Brightness.dark, Color(0xFF1E1E22)),
    ]) {
      for (final code in const [200, 304, 404]) {
        final (color, _) = JsonColors.statusCodeColors(code);
        final text = JsonColors.statusTextColorFor(color, brightness);
        final tint = Color.alphaBlend(color.withValues(alpha: 0.12), surface);

        expect(
          contrast(text, tint),
          greaterThanOrEqualTo(4.5),
          reason: '$code $brightness',
        );
      }
    }
  });
}
