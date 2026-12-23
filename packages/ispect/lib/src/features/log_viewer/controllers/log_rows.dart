import 'package:ispect/src/common/services/repeated_logs_service.dart';
import 'package:ispect/src/common/utils/severity_bar.dart';
import 'package:ispectify/ispectify.dart';

/// Every log a list [row] stands for, oldest first.
Iterable<ISpectLogData> logsInRow(Object row) => switch (row) {
  final ISpectLogData log => [log],
  final RepeatedLogs repeats => repeats.entries,
  final RepeatedRequests repeats => repeats.transactions.expand(logsInRow),
  final NetworkTransaction tx => [tx.request, ?tx.response, ?tx.error],
  _ => const [],
};

/// The log that selecting [row] opens.
ISpectLogData? primaryLogOf(Object row) => switch (row) {
  final ISpectLogData log => log,
  final RepeatedLogs repeats => repeats.latest,
  final RepeatedRequests repeats => primaryLogOf(repeats.latest),
  final NetworkTransaction tx => tx.response ?? tx.error ?? tx.request,
  _ => null,
};

/// Whether [row] holds a log the header counts as an error.
bool isErrorRow(Object row) => switch (row) {
  final RepeatedLogs repeats => _isError(repeats.latest),
  RepeatedRequests() => false,
  _ => logsInRow(row).any(_isError),
};

bool _isError(ISpectLogData log) => classifySeverity(log) == LogSeverity.error;
