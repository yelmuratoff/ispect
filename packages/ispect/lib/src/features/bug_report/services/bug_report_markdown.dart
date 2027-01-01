import 'dart:math' as math;

import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/bug_report/presentation/report_metadata_lines.dart';

/// The metadata fields of a session file that describe the export, not the app.
const sessionExportFields = {
  'exportedAt',
  'version',
  'totalLogs',
  'exportedLogs',
  'truncated',
  'platform',
};

const _maxSteps = 30;

final _backticks = RegExp('`+');

/// [time] as a report shows it.
String reportStamp(DateTime time) =>
    time.toIso8601String().substring(0, 19).replaceFirst('T', ' ');

/// The time that [report] covers, or only its end when that is all it has.
String reportPeriod(ISpectBugReport report) => [
  ?report.from,
  report.until ?? report.createdAt,
].map(reportStamp).join(' – ');

/// The text of a ticket for [report]. [report] and [metadata] have to be what
/// the redacting export gives back.
String bugReportMarkdown(
  ISpectBugReport report, {
  required Map<String, Object?> metadata,
  required ISpectGeneratedLocalization l10n,
  List<ISpectFailedRequest> failedRequests = const [],
}) {
  final earlier = math.max(0, report.steps.length - _maxSteps);
  final fields = {
    for (final MapEntry(:key, :value) in metadata.entries)
      if (!sessionExportFields.contains(key)) key: value,
  };
  final about = report.about;
  final sections = [
    (
      l10n.error,
      about == null
          ? ''
          : [
              [
                reportStamp(about.time),
                SessionSteps.escapeMarkdown(about.text),
              ].join(' '),
              if (report.errorCode case final code?)
                l10n.bugReportErrorCode(code),
            ].join('\n\n'),
    ),
    (l10n.bugReportWhatHappened, report.whatHappened),
    (l10n.bugReportExpected, report.expected),
    (
      l10n.bugReportDetails,
      _list([
        for (final field in report.fields) '${field.label}: ${field.value}',
      ]),
    ),
    (
      l10n.bugReportMarks,
      _list([
        for (final step in report.steps)
          if (step.kind == SessionStepKind.mark)
            '${reportStamp(step.time)} ${step.text}',
      ]),
    ),
    (
      l10n.logsViewSteps,
      [
        if (earlier > 0) l10n.bugReportEarlierSteps(earlier),
        SessionSteps.toMarkdown(report.steps.sublist(earlier)),
      ].join('\n\n'),
    ),
    (
      l10n.bugReportFailedRequests,
      failedRequests.map(_failedRequest).join('\n\n'),
    ),
    (
      l10n.sessionContext,
      _list([...reportMetadataLines(fields, l10n), reportPeriod(report)]),
    ),
    (l10n.bugReportChanges, _list(report.activeChanges)),
  ];
  return [
    for (final (heading, body) in sections)
      if (body.trim().isNotEmpty) '### $heading\n\n$body',
  ].join('\n\n');
}

String _failedRequest(ISpectFailedRequest request) {
  final curl = request.curl;
  final duration = request.duration;
  final facts = [
    if (request.status case final status?) status,
    if (duration != null) '${duration.inMilliseconds} ms',
    if (request.count > 1) '×${request.count}',
  ];
  return [
    SessionSteps.escapeMarkdown(
      [
        reportStamp(request.time),
        request.method,
        request.url,
        if (facts.isNotEmpty) '(${facts.join(', ')})',
      ].join(' '),
    ),
    if (curl != null) _codeBlock(curl),
  ].join('\n\n');
}

String _codeBlock(String code) {
  final longestRun = _backticks
      .allMatches(code)
      .fold(0, (length, match) => math.max(length, match.end - match.start));
  final fence = '`' * math.max(3, longestRun + 1);
  return '${fence}sh\n$code\n$fence';
}

String _list(List<String> lines) => [
  for (final line in lines) '- ${SessionSteps.escapeMarkdown(line)}',
].join('\n');
