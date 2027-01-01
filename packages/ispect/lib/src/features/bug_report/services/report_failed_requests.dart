import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/services/network_transaction_service.dart';
import 'package:ispect/src/common/utils/default_curl_redactor.dart';

const _maxRequests = 5;
const _maxCurlLength = 2000;
const _firstErrorStatus = 400;

typedef _Failure = ({NetworkTransaction transaction, int count});

/// The failed requests among [logs], newest first and without repeats.
///
/// A request that started before [logs] is found in [source]. Only the
/// returned requests go through the redacting export.
Future<List<ISpectFailedRequest>> reportFailedRequests(
  List<ISpectLogData> logs, {
  required List<ISpectLogData> source,
}) async {
  final failures = _failuresOf(logs, source);
  if (failures.isEmpty) return const [];

  const service = LogsJsonService();
  final exported = await service.importSession(
    await service.exportToJson([
      for (final (:transaction, count: _) in failures) ...{
        transaction.request,
        if (transaction.response case final response?) response,
        if (transaction.error case final error?) error,
      },
    ]),
  );
  final redactedLogs = exported.logs.logs;
  final redacted = {
    for (final transaction in _group(redactedLogs, redactedLogs))
      transaction.request.id: transaction,
  };
  return [
    for (final failure in failures)
      if (redacted[failure.transaction.request.id] case final transaction?)
        if (_describe(transaction, failure.count) case final request?) request,
  ];
}

Iterable<NetworkTransaction> _group(
  List<ISpectLogData> logs,
  List<ISpectLogData> source,
) => NetworkTransactionService()
    .getGroupedEntries(logs, 0, source: source)
    .entries
    .whereType<NetworkTransaction>();

List<_Failure> _failuresOf(
  List<ISpectLogData> logs,
  List<ISpectLogData> source,
) {
  final byKind = <String, _Failure>{};
  for (final transaction in _group(logs, source).toList().reversed) {
    if (!_hasFailed(transaction)) continue;
    final path = Uri.tryParse(transaction.url ?? '')?.path ?? '';
    final kind = [
      transaction.method,
      NetworkPathPattern.normalize(path),
      _statusOf(transaction),
    ].join(' ');
    final known = byKind[kind];
    byKind[kind] = (
      transaction: known?.transaction ?? transaction,
      count: (known?.count ?? 0) + 1,
    );
  }
  return byKind.values.take(_maxRequests).toList();
}

bool _hasFailed(NetworkTransaction transaction) =>
    transaction.isError || (transaction.statusCode ?? 0) >= _firstErrorStatus;

String? _statusOf(NetworkTransaction transaction) =>
    transaction.statusCode?.toString() ?? transaction.grpcStatus;

ISpectFailedRequest? _describe(NetworkTransaction transaction, int count) {
  final url = transaction.url;
  if (url == null) return null;
  final curl = transaction.request.curlCommandWith(
    redactor: defaultCurlRedactor,
  );
  return ISpectFailedRequest(
    method: transaction.method ?? 'Request',
    url: url,
    time: transaction.request.time,
    status: _statusOf(transaction),
    duration: transaction.duration,
    count: count,
    curl: curl == null || curl.length > _maxCurlLength ? null : curl,
  );
}
