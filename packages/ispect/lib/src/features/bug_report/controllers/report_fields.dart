import 'package:ispect/ispect.dart';

/// Holds what the tester filled in for the fields of the app.
final class ReportFields {
  final _values = <String, String>{};
  List<ISpectReportField> _fields = const [];
  Set<String> _missing = const {};

  /// The fields of the app, each id once.
  List<ISpectReportField> get all => _fields;

  bool get isEmpty => _values.values.every((value) => value.isEmpty);

  /// Every value that is not empty, also of a field the app does not show now.
  List<ISpectReportFieldValue> get stored => [
    for (final MapEntry(:key, :value) in _values.entries)
      if (value.isNotEmpty)
        ISpectReportFieldValue(id: key, label: key, value: value),
  ];

  /// The values of [all] that go into a report.
  List<ISpectReportFieldValue> get filledIn => [
    for (final field in _fields)
      if (valueOf(field).trim() case final value when value.isNotEmpty)
        ISpectReportFieldValue(id: field.id, label: field.label, value: value),
  ];

  void show(List<ISpectReportField> fields) {
    final ids = <String>{};
    _missing = const {};
    _fields = List.unmodifiable(
      fields
          .where((field) => ids.add(field.id))
          .take(ISpectBugReport.maxFields),
    );
  }

  void restore(List<ISpectReportFieldValue> values) =>
      _values.addAll({for (final field in values) field.id: field.value});

  String valueOf(ISpectReportField field) {
    final value = _values[field.id] ?? '';
    return field is ISpectReportChoice && !field.options.contains(value)
        ? ''
        : value;
  }

  /// Whether the last [findMissing] found no value for [field].
  bool isMissing(ISpectReportField field) => _missing.contains(field.id);

  /// Returns whether the form has to show [field] anew.
  bool setValue(ISpectReportField field, String value) {
    _values[field.id] = value;
    final isFilledIn = value.trim().isNotEmpty && isMissing(field);
    if (isFilledIn) _missing = {..._missing}..remove(field.id);
    return isFilledIn || field is ISpectReportChoice;
  }

  /// Marks the required fields without a value and returns whether there are
  /// any.
  bool findMissing() {
    _missing = {
      for (final field in _fields)
        if (field.isRequired && valueOf(field).trim().isEmpty) field.id,
    };
    return _missing.isNotEmpty;
  }

  /// Drops the values of a draft that was sent, except those a field keeps.
  void clear() {
    final kept = {
      for (final field in _fields)
        if (field is ISpectReportText && field.keepsValue) field.id,
    };
    _values.removeWhere((id, _) => !kept.contains(id));
  }
}
