import 'dart:async';

import 'package:meta/meta.dart';

/// A part of the app that a tester can change from the ISpect panel.
///
/// ISpect keeps no copy of the value: it asks the app for it.
@immutable
sealed class ISpectControl {
  const ISpectControl({
    required this.id,
    required this.label,
    this.description,
  });

  /// Tells controls apart and names the value when it is redacted.
  final String id;

  /// The name shown to the tester.
  final String label;

  final String? description;
}

/// An on and off switch, such as a feature flag.
final class ISpectToggleControl extends ISpectControl {
  const ISpectToggleControl({
    required super.id,
    required super.label,
    required this.read,
    required this.write,
    super.description,
  });

  final bool Function() read;
  // ignore: avoid_positional_boolean_parameters
  final FutureOr<void> Function(bool value) write;
}

/// One value out of several.
final class ISpectChoiceControl<T extends Object> extends ISpectControl {
  const ISpectChoiceControl({
    required super.id,
    required super.label,
    required this.choices,
    required this.read,
    required this.write,
    this.choiceLabel,
    super.description,
  });

  final List<T> choices;
  final T Function() read;
  final FutureOr<void> Function(T value) write;

  /// Names a choice. An enum is shown by its name by default.
  final String Function(T value)? choiceLabel;

  @internal
  String labelOf(Object value) {
    final label = choiceLabel;
    if (label != null && value is T) return label(value);
    return value is Enum ? value.name : '$value';
  }

  @internal
  FutureOr<void> writeChoice(Object value) => write(value as T);
}

/// A number, optionally limited to a range.
final class ISpectNumberControl extends ISpectControl {
  const ISpectNumberControl({
    required super.id,
    required super.label,
    required this.read,
    required this.write,
    this.min,
    this.max,
    this.step = 1,
    this.unit,
    super.description,
  }) : assert(step > 0, 'step must be positive');

  final num Function() read;
  final FutureOr<void> Function(num value) write;
  final num? min;
  final num? max;

  /// How much the minus and plus buttons change the value.
  final num step;

  final String? unit;
}

/// Something the app does on request. It cannot be undone.
final class ISpectActionControl extends ISpectControl {
  const ISpectActionControl({
    required super.id,
    required super.label,
    required this.run,
    super.description,
  });

  final FutureOr<void> Function() run;
}
