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

/// [time] as a report shows it.
String reportStamp(DateTime time) =>
    time.toIso8601String().substring(0, 19).replaceFirst('T', ' ');

/// The text of a ticket for [report]. [report] and [metadata] have to be what
/// the redacting export gives back.
String bugReportMarkdown(
  ISpectBugReport report, {
  required Map<String, Object?> metadata,
  required ISpectGeneratedLocalization l10n,
}) {
  final earlier = math.max(0, report.steps.length - _maxSteps);
  final from = report.from;
  final createdAt = reportStamp(report.createdAt);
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
          : '${reportStamp(about.time)} '
                '${SessionSteps.escapeMarkdown(about.text)}',
    ),
    (l10n.bugReportWhatHappened, report.whatHappened),
    (l10n.bugReportExpected, report.expected),
    (
      l10n.logsViewSteps,
      [
        if (earlier > 0) l10n.bugReportEarlierSteps(earlier),
        SessionSteps.toMarkdown(report.steps.sublist(earlier)),
      ].join('\n\n'),
    ),
    (
      l10n.sessionContext,
      _list([
        ...reportMetadataLines(fields, l10n),
        if (from == null) createdAt else '${reportStamp(from)} – $createdAt',
      ]),
    ),
    (l10n.bugReportChanges, _list(report.activeChanges)),
  ];
  return [
    for (final (heading, body) in sections)
      if (body.trim().isNotEmpty) '### $heading\n\n$body',
  ].join('\n\n');
}

String _list(List<String> lines) => [
  for (final line in lines) '- ${SessionSteps.escapeMarkdown(line)}',
].join('\n');
