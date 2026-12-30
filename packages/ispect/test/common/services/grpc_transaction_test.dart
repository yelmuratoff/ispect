import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/models/export_format.dart';
import 'package:ispect/src/common/services/error_summary_service.dart';
import 'package:ispect/src/common/services/log_correlation_index.dart';
import 'package:ispect/src/common/services/network_timeline_service.dart';
import 'package:ispect/src/common/services/network_transaction_service.dart';
import 'package:ispect/src/common/services/repeated_logs_service.dart';
import 'package:ispect/src/common/services/repeated_requests_service.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/share_all_logs_sheet.dart';

void main() {
  late ISpectLogger logger;

  setUp(() {
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    ISpect.initialize(logger);
    addTearDown(ISpect.dispose);
    logger.clearHistory();
  });

  test('a gRPC request and its end entry become one transaction', () {
    _call(logger, 'a');

    final grouped = NetworkTransactionService().getGroupedEntries(
      logger.history,
      0,
    );

    expect(grouped.entries, hasLength(1));
    final transaction = grouped.entries.single as NetworkTransaction;
    expect(transaction.requestId, 'a');
    expect(transaction.method, 'gRPC');
    expect(transaction.url, 'echo.Echo/Say');
    expect(transaction.grpcStatus, 'OK');
    expect(transaction.statusCode, isNull);
    expect(transaction.isSuccess, isTrue);
  });

  test('stream messages stay separate entries and do not end the call', () {
    _start(logger, 'a', kind: 'streaming');
    _message(logger, ISpectLogType.grpcRequest);
    _message(logger, ISpectLogType.grpcResponse);

    final grouped = NetworkTransactionService().getGroupedEntries(
      logger.history,
      0,
    );

    expect(grouped.entries, hasLength(3));
    expect(grouped.entries.whereType<ISpectLogData>(), hasLength(2));
    expect(
      grouped.entries.whereType<NetworkTransaction>().single.isPending,
      isTrue,
    );
  });

  test('a gRPC call and an HTTP request with one id stay apart', () {
    _call(logger, 'a');
    _httpCall(logger, 'a');

    final grouped = NetworkTransactionService().getGroupedEntries(
      logger.history,
      0,
    );

    expect(grouped.entries.cast<NetworkTransaction>().map((tx) => tx.method), [
      'gRPC',
      'GET',
    ]);
  });

  test('the response opens its request', () {
    _call(logger, 'a');
    final [request, response] = logger.history;
    final index = LogCorrelationIndex();

    expect(index.find(response, logger.history, 0)?.log, same(request));
    expect(index.find(request, logger.history, 0)?.log, same(response));
  });

  test('the timeline shows a gRPC row with its status name', () {
    _call(logger, 'a', status: 'PERMISSION_DENIED', isError: true);

    final row = NetworkTimelineService()
        .build(logger.history, source: logger.history)
        .requests
        .single;

    expect(row.method, 'gRPC');
    expect(row.path, 'echo.Echo/Say');
    expect(row.grpcStatus, 'PERMISSION_DENIED');
    expect(row.status, TimelineStatus.error);
  });

  test('a running gRPC call is pending in the timeline', () {
    _start(logger, 'a');

    final row = NetworkTimelineService()
        .build(logger.history, source: logger.history)
        .requests
        .single;

    expect(row.status, TimelineStatus.pending);
    expect(row.grpcStatus, isNull);
  });

  test('a gRPC error is a failed step and appears in the error summary', () {
    _call(logger, 'a', status: 'PERMISSION_DENIED', isError: true);

    final step = SessionSteps.of(logger.history).single;
    final group = ErrorSummaryService().summarize(logger.history).single;

    expect(step.text, 'gRPC echo.Echo/Say failed (PERMISSION_DENIED)');
    expect(step.isFailure, isTrue);
    expect(group.title, 'gRPC echo.Echo/Say');
    expect(group.location, 'PERMISSION_DENIED');
    expect(group.count, 1);
  });

  test('three equal gRPC calls count as repeated', () {
    for (final id in ['a', 'b', 'c']) {
      _call(logger, id);
    }

    final rows = RepeatedLogsService().group(
      NetworkTransactionService().getGroupedEntries(logger.history, 0).entries,
      0,
    );

    expect((rows.single as RepeatedRequests).count, 3);
  });

  test('gRPC calls with different messages are not folded', () {
    _call(logger, 'a');
    _call(logger, 'b', message: 'other');

    final rows = RepeatedLogsService().group(
      NetworkTransactionService().getGroupedEntries(logger.history, 0).entries,
      0,
    );

    expect(rows, hasLength(2));
  });

  test('frequent gRPC calls are a finding', () {
    for (var i = 0; i < RepeatedRequestsService.minCalls; i++) {
      _call(logger, '$i');
    }

    final finding = RepeatedRequestsService()
        .find(logger.history, source: logger.history)
        .single;

    expect(finding.method, 'gRPC');
    expect(finding.path, 'echo.Echo/Say');
  });

  test('HAR export of a mixed list holds HTTP requests only', () async {
    _call(logger, 'a');
    _httpCall(logger, 'b');

    final har = await buildLogsExportContent(
      ExportFormat.har,
      logs: logger.history,
    );

    final log = (jsonDecode(har) as Map<String, dynamic>)['log'];
    final entries = (log as Map<String, dynamic>)['entries'] as List<dynamic>;
    expect(entries, hasLength(1));
    expect(har, isNot(contains('echo.Echo')));
    expect(exportFormatsFor(logger.history), contains(ExportFormat.har));
  });

  test('gRPC calls alone offer no HAR export', () {
    _call(logger, 'a');

    expect(exportFormatsFor(logger.history), isNot(contains(ExportFormat.har)));
  });
}

void _start(ISpectLogger logger, String id, {String kind = 'unary'}) => _emit(
  logger,
  ISpectLogType.grpcRequest,
  correlationId: id,
  meta: {
    'requestId': id,
    'kind': kind,
    if (kind == 'unary') 'data': {'value': 'hello'},
  },
);

void _message(ISpectLogger logger, ISpectLogType type) => _emit(
  logger,
  type,
  meta: {
    'index': 0,
    'data': {'value': 'part'},
  },
);

void _call(
  ISpectLogger logger,
  String id, {
  String status = 'OK',
  bool isError = false,
  String message = 'hello',
}) {
  _start(logger, id);
  _emit(
    logger,
    isError ? ISpectLogType.grpcError : ISpectLogType.grpcResponse,
    correlationId: id,
    isError: isError,
    meta: {
      'requestId': id,
      'kind': 'unary',
      'grpcStatus': status,
      if (!isError) 'data': {'value': message},
    },
  );
}

void _emit(
  ISpectLogger logger,
  ISpectLogType type, {
  required Map<String, Object?> meta,
  String? correlationId,
  bool isError = false,
}) => logger.trace(
  category: grpcCategory,
  source: 'grpc',
  operation: 'Say',
  target: 'echo.Echo/Say',
  logKey: type.key,
  success: !isError,
  error: isError ? 'no access' : null,
  duration: const Duration(milliseconds: 100),
  correlationId: correlationId,
  meta: meta,
);

void _httpCall(ISpectLogger logger, String id) {
  for (final type in [ISpectLogType.httpRequest, ISpectLogType.httpResponse]) {
    logger.logData(
      ISpectLogData(
        '${type.key} $id',
        key: type.key,
        additionalData: <String, dynamic>{
          TraceKeys.category: TraceCategoryIds.network,
          TraceKeys.operation: 'GET',
          TraceKeys.target: 'https://api.example.com/users',
          TraceKeys.meta: <String, dynamic>{'requestId': id},
        },
      ),
    );
  }
}
