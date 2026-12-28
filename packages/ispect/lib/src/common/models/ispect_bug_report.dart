import 'package:ispectify/ispectify.dart';
import 'package:meta/meta.dart';

/// What a person says went wrong, stored in the `report` block of a session.
@immutable
final class ISpectBugReport {
  const ISpectBugReport({
    required this.whatHappened,
    required this.expected,
    required this.createdAt,
    this.from,
    this.steps = const [],
  });

  /// The session JSON field that holds the report.
  static const exportKey = 'report';

  static const _version = 1;
  static const _maxTextLength = 4000;
  static const _maxSteps = 200;

  final String whatHappened;
  final String expected;
  final DateTime createdAt;

  /// The start of the reported time window, or null for the whole session.
  final DateTime? from;

  /// The steps of the window, oldest first.
  final List<SessionStep> steps;

  /// Texts are cut at 4,000 characters and [steps] to the newest 200.
  Map<String, Object?> toJson() => {
    'version': _version,
    'createdAt': createdAt.toIso8601String(),
    'from': from?.toIso8601String(),
    'whatHappened': cutText(whatHappened),
    'expected': cutText(expected),
    'steps': [for (final step in _newest(steps)) step.toJson()],
  };

  /// Reads the output of [toJson]. Returns null for anything else, including a
  /// newer version of the block. Steps that cannot be read are left out.
  static ISpectBugReport? tryParse(Object? json) {
    if (json is! Map || json['version'] != _version) return null;
    final createdAt = json['createdAt'];
    final from = json['from'];
    final whatHappened = json['whatHappened'];
    final expected = json['expected'];
    final steps = json['steps'];
    if (createdAt is! String ||
        from is! String? ||
        whatHappened is! String ||
        expected is! String ||
        steps is! List) {
      return null;
    }
    final parsedCreatedAt = DateTime.tryParse(createdAt);
    final parsedFrom = from == null ? null : DateTime.tryParse(from);
    if (parsedCreatedAt == null || (from != null && parsedFrom == null)) {
      return null;
    }
    return ISpectBugReport(
      whatHappened: cutText(whatHappened),
      expected: cutText(expected),
      createdAt: parsedCreatedAt,
      from: parsedFrom,
      steps: List.unmodifiable(
        _newest([
          for (final step in steps)
            if (SessionStep.tryParse(step) case final parsed?) parsed,
        ]),
      ),
    );
  }

  /// Cuts a report text to the length the block stores.
  @internal
  static String cutText(String text) => text.length <= _maxTextLength
      ? text
      : String.fromCharCodes(text.runes.take(_maxTextLength));

  static List<SessionStep> _newest(List<SessionStep> steps) =>
      steps.length <= _maxSteps
      ? steps
      : steps.sublist(steps.length - _maxSteps);
}
