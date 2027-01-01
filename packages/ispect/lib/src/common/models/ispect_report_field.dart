import 'package:meta/meta.dart';

/// A field of the app that the bug report form asks for.
@immutable
sealed class ISpectReportField {
  const ISpectReportField({
    required this.id,
    required this.label,
    this.isRequired = false,
  });

  /// Names the field in the report.
  ///
  /// The value is masked when this is a sensitive key such as `token`.
  final String id;

  final String label;

  /// Whether the report cannot be sent without a value.
  final bool isRequired;
}

/// A field whose value is one of [options], for example the severity.
final class ISpectReportChoice extends ISpectReportField {
  const ISpectReportChoice({
    required super.id,
    required super.label,
    required this.options,
    super.isRequired,
  });

  final List<String> options;
}

/// A field with one line of text, for example a ticket number.
final class ISpectReportText extends ISpectReportField {
  const ISpectReportText({
    required super.id,
    required super.label,
    this.hint,
    this.keepsValue = false,
    super.isRequired,
  });

  final String? hint;

  /// Whether the value stays for the next report until the app is closed, as
  /// the name of the tester should.
  final bool keepsValue;
}

/// The value of an [ISpectReportField] in a report.
@immutable
final class ISpectReportFieldValue {
  const ISpectReportFieldValue({
    required this.id,
    required this.label,
    required this.value,
  });

  final String id;
  final String label;
  final String value;
}
