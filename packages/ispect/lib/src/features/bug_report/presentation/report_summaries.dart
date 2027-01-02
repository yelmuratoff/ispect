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

/// How many records of each kind the report holds.
String reportCounts(
  BugReportContents contents,
  ISpectGeneratedLocalization l10n,
) => [
  l10n.logCount(contents.logs.length),
  l10n.bugReportRequestCount(contents.requests),
  l10n.errorCount(contents.errors),
].join(_separator);

String _onOneLine(String text) => text.trim().replaceAll(RegExp(r'\s+'), ' ');
