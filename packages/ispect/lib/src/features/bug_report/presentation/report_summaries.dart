import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/bug_report/controllers/bug_report_controller.dart';

const _separator = ' · ';

String reportWindowLabel(
  BugReportWindow window,
  ISpectGeneratedLocalization l10n,
) => switch (window.duration) {
  null => l10n.bugReportWindowSession,
  final duration => l10n.bugReportWindowMinutes(duration.inMinutes),
};

/// The optional answers that are filled in, or the questions when none is.
String reportDetailsSummary(
  BugReportController controller,
  ISpectGeneratedLocalization l10n,
) {
  final fields = controller.optionalFields;
  final answers = [
    for (final field in fields) controller.fieldValue(field),
    controller.expected,
  ].map(_onOneLine).where((answer) => answer.isNotEmpty);
  return answers.isNotEmpty
      ? answers.join(_separator)
      : [
          l10n.bugReportExpected,
          for (final field in fields) field.label,
        ].join(_separator);
}

/// What goes into the report besides the answers.
String reportContentsSummary(
  BugReportController controller,
  ISpectGeneratedLocalization l10n,
) {
  final contents = controller.contents;
  return [
    reportWindowLabel(controller.window, l10n),
    if (contents.logs.isEmpty)
      l10n.bugReportNoEntries
    else
      l10n.logCount(contents.logs.length),
    if (contents.errors > 0) l10n.errorCount(contents.errors),
    if (controller.includesReplay && controller.replayFrames.isNotEmpty)
      l10n.replayTitle,
  ].join(_separator);
}

/// How many records the report holds, with the requests and errors among them.
String reportCounts(
  BugReportContents contents,
  ISpectGeneratedLocalization l10n,
) => [
  l10n.logCount(contents.logs.length),
  if (contents.requests > 0) l10n.bugReportRequestCount(contents.requests),
  if (contents.errors > 0) l10n.errorCount(contents.errors),
].join(_separator);

/// The time that the replay covers, or null when it is under a second.
String? reportReplayLength(BugReportContents contents) {
  final duration = contents.replayDuration;
  if (duration.inSeconds == 0) return null;
  final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
  return '${duration.inMinutes}:$seconds';
}

String _onOneLine(String text) => text.trim().replaceAll(RegExp(r'\s+'), ' ');
