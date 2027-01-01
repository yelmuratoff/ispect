import 'package:collection/collection.dart';
import 'package:ispectify/ispectify.dart';

/// Turns log entries into the steps of a session.
abstract final class SessionSteps {
  static const _maxErrorLength = 200;

  static final _lineBreaks = RegExp(r'[\r\n\v\f\u0085\u2028\u2029]+');
  static final _queryStart = RegExp('[?#]');
  static final _authority = RegExp('^(?:[A-Za-z][A-Za-z0-9+.-]*:)?//[^/]*');
  static final _typeName = RegExp(
    r"^(?:Instance of '([A-Za-z]\w*)(?:<.*>)?'"
    r'|((?:[A-Za-z]\w*)?(?:Exception|Error))(?=$|[:\[\(<])'
    r'|([A-Za-z]\w*(?:Exception|Error))(?= ))',
  );
  static final _markdownControl = RegExp(r'[\\`*_\[\]<>#|~!&]');

  /// The steps of [logs], ordered by time.
  ///
  /// Navigation, user actions, lifecycle changes, bad ends of earlier
  /// launches, changes made by ISpect, marked moments, failed requests and
  /// errors become steps; other entries are left out. Every text passes the active redaction policy.
  /// Returns nothing without `ISPECT_ENABLED`.
  static List<SessionStep> of(
    Iterable<ISpectLogData> logs, {
    RedactionService? redactionService,
  }) {
    if (!kISpectEnabled) return const [];
    final redactor = ISpectRedaction.enabled
        ? ISpectRedaction.resolveService(service: redactionService)
        : null;
    final steps = <SessionStep>[];
    for (final log in logs) {
      final step = _stepOf(log, redactor);
      if (step != null) steps.add(step);
    }
    mergeSort<SessionStep>(steps, compare: (a, b) => a.time.compareTo(b.time));
    return steps;
  }

  /// The steps as a numbered Markdown list.
  static String toMarkdown(List<SessionStep> steps) => [
        for (final (index, step) in steps.indexed)
          '${index + 1}. ${_clock(step.time)} ${escapeMarkdown(step.text)}',
      ].join('\n');

  static SessionStep? _stepOf(ISpectLogData log, RedactionService? redactor) {
    final key = log.key;
    if (key == ISpectLogType.route.key) {
      final entry = routeEntryOf(log);
      final to = entry?.to;
      if (entry == null || to == null) return null;
      final verb = entry.opened ? 'Opened' : 'Returned to';
      return _step(
        log,
        SessionStepKind.navigation,
        _redact('$verb $to', redactor),
      );
    }
    final isAction = key == ISpectLogType.userAction.key;
    if (isAction || key == ISpectLogType.appLifecycle.key) {
      return _step(
        log,
        isAction ? SessionStepKind.action : SessionStepKind.lifecycle,
        _redact(log.messageText, redactor),
      );
    }
    if (key == ISpectLogType.launchEnd.key) {
      return _step(
        log,
        SessionStepKind.lifecycle,
        _redact(log.messageText, redactor),
        isFailure: true,
      );
    }
    final isMark = key == ISpectLogType.mark.key;
    if (isMark || key == ISpectLogType.appChange.key) {
      return _step(
        log,
        isMark ? SessionStepKind.mark : SessionStepKind.change,
        _redact(log.messageText, redactor),
      );
    }
    if (_isNetwork(log)) {
      final transaction = NetworkTransaction(
        requestId: log.id,
        request: log,
        response: log,
      );
      final status = transaction.statusCode;
      if (!log.isError && (status == null || status < 400)) return null;
      final url = transaction.url;
      if (url != null) {
        final rule = transaction.networkRule;
        final ruleName = rule?['name'] ?? rule?['id'];
        final text = StringBuffer(
          '${transaction.method ?? 'Request'} ${_pathOf(url)} failed',
        );
        final outcome = status ?? transaction.grpcStatus;
        if (outcome != null) text.write(' ($outcome)');
        if (ruleName != null) {
          text.write(' (caused by ISpect rule "$ruleName")');
        }
        return _step(
          log,
          SessionStepKind.request,
          _redact(text.toString(), redactor),
          isFailure: true,
        );
      }
    }
    if (!log.isError || key == ISpectLogType.nativeLog.key) return null;
    return _step(
      log,
      SessionStepKind.error,
      _errorText(log, redactor),
      isFailure: true,
    );
  }

  static SessionStep _step(
    ISpectLogData log,
    SessionStepKind kind,
    String text, {
    bool isFailure = false,
  }) =>
      SessionStep(
        logId: log.id,
        time: log.time,
        kind: kind,
        text: text.replaceAll(_lineBreaks, ' '),
        isFailure: isFailure,
      );

  static bool _isNetwork(ISpectLogData log) {
    if (log.key == ISpectLogType.httpResponse.key ||
        log.key == ISpectLogType.httpError.key) {
      return true;
    }
    final category = maskedDiagnosticField(log, TraceKeys.category);
    return category == TraceCategoryIds.network ||
        category == TraceCategoryIds.grpc;
  }

  static String _pathOf(String url) {
    final path =
        url.split(_queryStart).first.replaceFirst(_authority, '').trim();
    return path.isEmpty ? '/' : path;
  }

  static String _errorText(ISpectLogData log, RedactionService? redactor) {
    final captured = captureISpectLogWithoutPayload(log);
    final diagnostic = captured.exceptionText ?? captured.errorText;
    final operation = maskedDiagnosticField(log, TraceKeys.operation);
    final traced = operation is String
        ? maskedDiagnosticField(log, TraceKeys.error)
        : null;
    final type =
        _typeOf(diagnostic) ?? _typeOf(traced is String ? traced : null);
    if (type != null) return _redact(type, redactor);

    final message = log.messageText.trim();
    var source = message.isNotEmpty ? message : diagnostic?.trim() ?? '';
    if (operation is String &&
        _isBareFailure(source.split(_lineBreaks).first, operation)) {
      final target = maskedDiagnosticField(log, TraceKeys.target);
      source = [operation, if (target is String) target, 'failed'].join(' ');
    }
    final line = _redact(source, redactor).split(_lineBreaks).first;
    if (line.isEmpty) return log.key ?? ISpectLogType.error.key;
    return String.fromCharCodes(line.runes.take(_maxErrorLength));
  }

  static bool _isBareFailure(String line, String operation) =>
      line == 'FAILED' ||
      line == '$operation FAILED' ||
      line.endsWith(') FAILED') &&
          (line.startsWith('(') || line.startsWith('$operation ('));

  static String? _typeOf(String? diagnostic) {
    if (diagnostic == null) return null;
    final match = _typeName.firstMatch(diagnostic);
    final name = match?.group(1) ?? match?.group(2) ?? match?.group(3);
    final isFamilyOnly =
        (name == 'Exception' || name == 'Error') && name == diagnostic;
    return isFamilyOnly ? null : name;
  }

  static String _redact(String text, RedactionService? redactor) {
    if (redactor == null) return text;
    try {
      final redacted = redactor.redactForExport(text);
      return redacted is String ? redacted : defaultPlaceholder;
    } on Object {
      return defaultPlaceholder;
    }
  }

  static String _clock(DateTime time) => [time.hour, time.minute, time.second]
      .map((part) => part.toString().padLeft(2, '0'))
      .join(':');

  /// [text] on one line, with the characters that Markdown reads as markup
  /// escaped.
  static String escapeMarkdown(String text) => text
      .replaceAll(_lineBreaks, ' ')
      .replaceAllMapped(_markdownControl, (match) => '\\${match[0]}');
}
