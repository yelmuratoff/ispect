import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/services/log_correlation_index.dart';
import 'package:ispect/src/features/bug_report/services/bug_report_hosts.dart';

ISpectLogData? reportableLogOf(ISpectLogData log, {ISpectLogData? correlated}) {
  if (!kISpectEnabled || !BugReportHosts.canOpen) return null;
  final history = ISpect.loggerIfInitialized?.history;
  if (history == null) return null;
  bool isInHistory(ISpectLogData candidate) =>
      history.any((entry) => identical(entry, candidate));
  final related = [
    log,
    correlated ??
        (isInHistory(log)
            ? LogCorrelationIndex().find(log, history, 0)?.log
            : null),
  ];
  for (final candidate in related.nonNulls) {
    if (SessionSteps.of([candidate]).any((step) => step.isFailure)) {
      return isInHistory(candidate) ? candidate : null;
    }
  }
  return null;
}
