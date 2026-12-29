import 'dart:ui' show Brightness, TextDirection;

import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/tools/controllers/active_changes.dart';

/// What ISpect overrides in how the app is displayed. Null leaves a setting to
/// the app.
final class DisplayOverridesController extends ChangeNotifier
    implements ActiveChangesSource {
  static const textScales = [0.85, 1.0, 1.3, 1.5, 2.0, 3.0];

  double? _textScale;
  Brightness? _brightness;
  TextDirection? _direction;
  bool? _boldText;
  bool? _reduceMotion;

  double? get textScale => _textScale;

  set textScale(double? value) {
    if (!kISpectEnabled || value == _textScale) return;
    _textScale = value;
    _changed('text size', value == null ? null : textScaleLabel(value));
  }

  Brightness? get brightness => _brightness;

  set brightness(Brightness? value) {
    if (!kISpectEnabled || value == _brightness) return;
    _brightness = value;
    _changed('theme', value?.name);
  }

  TextDirection? get direction => _direction;

  set direction(TextDirection? value) {
    if (!kISpectEnabled || value == _direction) return;
    _direction = value;
    _changed('direction', value == null ? null : _directionName(value));
  }

  bool? get boldText => _boldText;

  set boldText(bool? value) {
    if (!kISpectEnabled || value == _boldText) return;
    _boldText = value;
    _changed('bold text', value == null ? null : _switchName(value));
  }

  bool? get reduceMotion => _reduceMotion;

  set reduceMotion(bool? value) {
    if (!kISpectEnabled || value == _reduceMotion) return;
    _reduceMotion = value;
    _changed('reduced motion', value == null ? null : _switchName(value));
  }

  bool get isEmpty =>
      _textScale == null &&
      _brightness == null &&
      _direction == null &&
      _boldText == null &&
      _reduceMotion == null;

  static String textScaleLabel(double scale) => '${(scale * 100).round()}%';

  void clear() {
    textScale = null;
    brightness = null;
    direction = null;
    boldText = null;
    reduceMotion = null;
  }

  @override
  List<ActiveChange> get activeChanges {
    final scale = _textScale;
    final theme = _brightness;
    final textDirection = _direction;
    final bold = _boldText;
    final motion = _reduceMotion;
    return [
      if (scale != null)
        ActiveChange(
          id: 'display:text-size',
          summary: 'Text size: ${textScaleLabel(scale)}',
          label: (l10n) => '${l10n.displayTextSize}: ${textScaleLabel(scale)}',
        ),
      if (theme != null)
        ActiveChange(
          id: 'display:theme',
          summary: 'Theme: ${theme.name}',
          label: (l10n) {
            final name = theme == Brightness.dark
                ? l10n.displayDark
                : l10n.displayLight;
            return '${l10n.displayTheme}: $name';
          },
        ),
      if (textDirection != null)
        ActiveChange(
          id: 'display:direction',
          summary: 'Direction: ${_directionName(textDirection)}',
          label: (l10n) {
            final name = textDirection == TextDirection.ltr
                ? l10n.displayLeftToRight
                : l10n.displayRightToLeft;
            return '${l10n.displayDirection}: $name';
          },
        ),
      if (bold != null)
        ActiveChange(
          id: 'display:bold-text',
          summary: 'Bold text: ${_switchName(bold)}',
          label: (l10n) =>
              '${l10n.displayBoldText}: '
              '${bold ? l10n.displayOn : l10n.displayOff}',
        ),
      if (motion != null)
        ActiveChange(
          id: 'display:reduced-motion',
          summary: 'Reduced motion: ${_switchName(motion)}',
          label: (l10n) =>
              '${l10n.displayReducedMotion}: '
              '${motion ? l10n.displayOn : l10n.displayOff}',
        ),
    ];
  }

  @override
  Future<bool> resetChanges() async {
    clear();
    return true;
  }

  void _changed(String setting, String? value) {
    ISpect.loggerIfInitialized?.appChange(
      'ISpect display $setting: ${value ?? 'default'}',
      source: AppChangeSource.display,
    );
    notifyListeners();
  }

  static String _directionName(TextDirection direction) =>
      direction == TextDirection.ltr ? 'left to right' : 'right to left';

  static String _switchName(bool on) => on ? 'on' : 'off';
}
