import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/services/log_correlation_index.dart';
import 'package:ispect/src/features/bug_report/services/bug_report_hosts.dart';

/// The first failed log of [log] and its correlated ones that a report can be
/// about, or null when there is none to offer: no host is mounted, or the log
/// is not in the history of this session.
ISpectLogData? reportableLogOf(ISpectLogData log, {ISpectLogData? correlated}) {
  if (!kISpectEnabled || !BugReportHosts.canOpen) return null;
  final history = ISpect.loggerIfInitialized?.history;
  if (history == null) return null;
  bool isInHistory(ISpectLogData candidate) =>
      history.any((entry) => identical(entry, candidate));
  if (!isInHistory(log)) return null;
  if (_isFailure(log)) return log;
  final related =
      correlated ?? LogCorrelationIndex().find(log, history, 0)?.log;
  return related != null && _isFailure(related) && isInHistory(related)
      ? related
      : null;
}

bool _isFailure(ISpectLogData log) =>
    SessionSteps.of([log]).any((step) => step.isFailure);
