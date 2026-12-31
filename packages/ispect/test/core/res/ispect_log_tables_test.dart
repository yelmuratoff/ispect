import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/ispect_default_palette.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_ispect.dart';

double _contrast(Color a, Color b) {
  final (first, second) = (a.computeLuminance(), b.computeLuminance());
  return (math.max(first, second) + 0.05) / (math.min(first, second) + 0.05);
}

void main() {
  final builtInKeys = ISpectLogType.builtIn.map((t) => t.key).toList();

  test('every built-in log type has an icon', () {
    final missing = builtInKeys.where(
      (k) => !ISpectConstants.typeIcons.containsKey(k),
    );

    expect(missing, isEmpty);
  });

  test('every built-in log type has light and dark colors', () {
    final missingLight = builtInKeys.where(
      (k) => !ISpectConstants.lightTypeColors.containsKey(k),
    );
    final missingDark = builtInKeys.where(
      (k) => !ISpectConstants.darkTypeColors.containsKey(k),
    );

    expect(missingLight, isEmpty);
    expect(missingDark, isEmpty);
  });

  test('icon and color tables hold only built-in log types', () {
    for (final table in [
      ISpectConstants.typeIcons,
      ISpectConstants.lightTypeColors,
      ISpectConstants.darkTypeColors,
    ]) {
      expect(table.keys.toSet(), builtInKeys.toSet());
    }
  });

  for (final (name, table, pick) in [
    (
      'light',
      ISpectConstants.lightTypeColors,
      (ISpectDynamicColor color) => color.light!,
    ),
    (
      'dark',
      ISpectConstants.darkTypeColors,
      (ISpectDynamicColor color) => color.dark!,
    ),
  ]) {
    test('every $name log color reads as text on the $name surfaces', () {
      final surfaces = [
        ISpectDefaultPalette.background,
        ISpectDefaultPalette.card,
        ISpectDefaultPalette.rowCard,
      ].map(pick);
      final tooPale = {
        for (final MapEntry(:key, :value) in table.entries)
          if (surfaces.any((surface) => _contrast(value, surface) < 4.5)) key,
      };

      expect(tooPale, isEmpty);
    });
  }

  test('icon and color tables reject mutation', () {
    expect(
      () => ISpectConstants.typeIcons['custom'] = Icons.abc,
      throwsUnsupportedError,
    );
    expect(
      () => ISpectConstants.lightTypeColors['custom'] = Colors.red,
      throwsUnsupportedError,
    );
    expect(
      () => ISpectConstants.darkTypeColors['custom'] = Colors.red,
      throwsUnsupportedError,
    );
  });

  testWidgets('every built-in log type has a description', (tester) async {
    await tester.pumpWidget(appShell(const SizedBox.shrink()));
    final context = tester.element(find.byType(SizedBox));

    final described = ISpectConstants.defaultLogDescriptions(
      context,
    ).map((d) => d.key).toSet();
    final missing = builtInKeys.where((k) => !described.contains(k));

    expect(missing, isEmpty);
  });
}
