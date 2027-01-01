/// What a [SessionStep] is about.
enum SessionStepKind {
  navigation,
  action,
  lifecycle,
  request,
  error,
  change,
  mark,
}

/// One thing that happened in a session, in words.
final class SessionStep {
  const SessionStep({
    required this.logId,
    required this.time,
    required this.kind,
    required this.text,
    this.isFailure = false,
  });

  static final _lineBreaks = RegExp(r'[\r\n\v\f\u0085\u2028\u2029]+');

  /// The id of the entry the step was derived from.
  final String logId;
  final DateTime time;
  final SessionStepKind kind;

  /// A single line of English text.
  final String text;
  final bool isFailure;

  Map<String, Object?> toJson() => {
        'logId': logId,
        'time': time.toIso8601String(),
        'kind': kind.name,
        'text': text,
        'isFailure': isFailure,
      };

  /// Reads the output of [toJson]. Returns null for anything else.
  static SessionStep? tryParse(Object? json) {
    if (json is! Map) return null;
    final logId = json['logId'];
    final time = json['time'];
    final kindName = json['kind'];
    final text = json['text'];
    final isFailure = json['isFailure'];
    if (logId is! String ||
        time is! String ||
        text is! String ||
        isFailure is! bool) {
      return null;
    }
    final parsedTime = DateTime.tryParse(time);
    if (parsedTime == null) return null;
    for (final kind in SessionStepKind.values) {
      if (kind.name != kindName) continue;
      return SessionStep(
        logId: logId,
        time: parsedTime,
        kind: kind,
        text: text.replaceAll(_lineBreaks, ' '),
        isFailure: isFailure,
      );
    }
    return null;
  }
}
