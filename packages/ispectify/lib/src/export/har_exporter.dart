import 'dart:convert';
import 'dart:math' as math;

import 'package:ispectify/src/export/export_record.dart';
import 'package:ispectify/src/history/serialization.dart';
import 'package:ispectify/src/models/data.dart';
import 'package:ispectify/src/models/diagnostic_resource_limits.dart';
import 'package:ispectify/src/network/network_json_keys.dart';
import 'package:ispectify/src/network/network_log_payload.dart';
import 'package:ispectify/src/network/network_log_renderer.dart';
import 'package:ispectify/src/network/network_transaction.dart';
import 'package:ispectify/src/redaction/redaction_service.dart';
import 'package:ispectify/src/redaction/redaction_toggle.dart';
import 'package:ispectify/src/trace/trace_keys.dart';

/// Exports HTTP transactions as a HAR 1.2 document.
///
/// Browser developer tools and HTTP clients can open the result. HAR has no
/// place for logs, WebSocket messages or database calls, so use another format
/// for a complete session.
abstract final class HarExporter {
  static const _maxSlice = Duration(milliseconds: 4);

  static const _timingNote =
      'ISpect measures the whole request, so "wait" holds the total time.';

  /// Builds a HAR document from [transactions], in the given order.
  ///
  /// Works on the calling isolate and yields every few milliseconds. Changes
  /// made to [transactions] or [ISpectRedaction] after the call do not affect
  /// the result.
  ///
  /// Values are masked with [redactionService], or with the global policy when
  /// it is omitted. Pass `enableRedaction: false` only for a local debugging
  /// opt-out.
  ///
  /// Only the last [maxEntries] transactions are exported, by default
  /// [DiagnosticResourceLimits.maxExportEntries]. An entry that does not fit
  /// into [DiagnosticResourceLimits.maxExportDocumentBytes] is left out as a
  /// whole. `log.comment` tells how many entries are missing.
  ///
  /// Throws an [ArgumentError] when [maxEntries] is out of range.
  static Future<String> export(
    List<NetworkTransaction> transactions, {
    int? maxEntries,
    RedactionService? redactionService,
    bool enableRedaction = true,
    DiagnosticResourceLimits resourceLimits = DiagnosticResourceLimits.balanced,
  }) {
    resourceLimits.validate();
    final entryLimit = maxEntries ?? resourceLimits.maxExportEntries;
    RangeError.checkValueInInterval(
      entryLimit,
      1,
      DiagnosticResourceLimits.maxAllowedExportEntries,
      'maxEntries',
    );
    final total = transactions.length;
    final kept = transactions.sublist(math.max(0, total - entryLimit));
    final redactionActive = enableRedaction && ISpectRedaction.enabled;
    final service = ISpectRedaction.resolveService(service: redactionService);
    return ISpectRedaction.runWithPolicy(
      enabled: redactionActive,
      service: service,
      body: () => _write(
        kept,
        total: total,
        redactor: redactionActive ? service : null,
        resourceLimits: resourceLimits,
      ),
    );
  }

  static Future<String> _write(
    List<NetworkTransaction> transactions, {
    required int total,
    required RedactionService? redactor,
    required DiagnosticResourceLimits resourceLimits,
  }) async {
    const head = '{"log":{"version":"1.2",'
        '"creator":{"name":"ISpect","version":"8"},"entries":[';
    String tail(int missing) => '],"comment":${jsonEncode(
          missing == 0
              ? _timingNote
              : '$_timingNote $missing of $total requests are left out.',
        )}}}';

    var remaining = resourceLimits.maxExportDocumentBytes -
        head.length -
        tail(total).length;
    final output = StringBuffer(head);
    var written = 0;
    final slice = Stopwatch()..start();
    for (final transaction in transactions) {
      if (slice.elapsed >= _maxSlice) {
        await Future<void>.delayed(Duration.zero);
        slice.reset();
      }
      final entry = _encodeEntry(
        transaction,
        redactor: redactor,
        resourceLimits: resourceLimits,
      );
      if (entry == null) continue;
      final separator = written == 0 ? '' : ',';
      final bytes = separator.length +
          LogExportOutput.utf8Length(entry, limit: math.max(0, remaining));
      if (bytes > remaining) continue;
      output
        ..write(separator)
        ..write(entry);
      remaining -= bytes;
      written++;
    }
    output.write(tail(total - written));
    return output.toString();
  }

  static String? _encodeEntry(
    NetworkTransaction transaction, {
    required RedactionService? redactor,
    required DiagnosticResourceLimits resourceLimits,
  }) {
    try {
      _HarLog? prepare(ISpectLogData? log) => log == null
          ? null
          : _HarLog.prepare(
              log,
              redactor: redactor,
              resourceLimits: resourceLimits,
            );
      return jsonEncode(
        _entry(
          transaction,
          request: _HarLog.prepare(
            transaction.request,
            redactor: redactor,
            resourceLimits: resourceLimits,
          ),
          response: prepare(transaction.response),
          error: prepare(transaction.error),
        ),
      );
    } on Object {
      return null;
    }
  }

  static Map<String, Object?> _entry(
    NetworkTransaction source, {
    required _HarLog request,
    required _HarLog? response,
    required _HarLog? error,
  }) {
    final masked = NetworkTransaction(
      requestId: source.requestId,
      request: request.data,
      response: response?.data,
      error: error?.data,
    );
    final milliseconds = math.max(0, source.duration?.inMilliseconds ?? 0);
    final hasRequestLog = !identical(source.request, source.response) &&
        !identical(source.request, source.error);
    final loggedAt = captureISpectLogDataForEgress(source.request).time.toUtc();
    final startedAt = hasRequestLog
        ? loggedAt
        : loggedAt.subtract(Duration(milliseconds: milliseconds));
    final failure = error?.failure;
    final rule = masked.networkRule;

    return {
      'startedDateTime': startedAt.toIso8601String(),
      'time': milliseconds,
      'request': _request(masked),
      'response': _response(masked, failure: failure),
      'cache': const <String, Object?>{},
      'timings': {'send': 0, 'wait': milliseconds, 'receive': 0},
      '_ispectRequestId': source.requestId,
      if (failure != null) '_ispectError': failure,
      if (rule != null) '_ispectNetworkRule': rule,
      if (rule != null)
        'comment': 'Changed by ISpect rule "${rule['name']}" '
            '(${rule['action']}).',
    };
  }

  static Map<String, Object?> _request(NetworkTransaction transaction) {
    final payload = NetworkLogRenderer.requestPayload(transaction.request);
    final rawUrl = transaction.url ?? '';
    final uri = Uri.tryParse(rawUrl);
    final headers = _headers(payload);
    final body = _bodyText(payload);
    return {
      'method': transaction.method ?? '',
      'url': uri?.toString() ?? rawUrl,
      'httpVersion': '',
      'cookies': const <Object?>[],
      'headers': headers,
      'queryString': uri == null ? const <Object?>[] : _queryString(uri),
      if (body != null)
        'postData': {
          'mimeType': transaction.requestContentType ?? _mimeType(headers),
          'text': body,
        },
      'headersSize': -1,
      'bodySize': transaction.requestContentLength ?? -1,
    };
  }

  static Map<String, Object?> _response(
    NetworkTransaction transaction, {
    required String? failure,
  }) {
    final log = transaction.response ?? transaction.error;
    final payload =
        log == null ? null : NetworkLogRenderer.responsePayload(log);
    final headers = _headers(payload);
    final body = _bodyText(payload);
    final status = transaction.statusCode ?? 0;
    final bodySize = transaction.responseContentLength;
    return {
      'status': status,
      'statusText': transaction.statusMessage ?? '',
      'httpVersion': '',
      'cookies': const <Object?>[],
      'headers': headers,
      'content': {
        'size':
            bodySize ?? (body == null ? 0 : LogExportOutput.utf8Length(body)),
        'mimeType': _mimeType(headers),
        if (body != null) 'text': body,
      },
      'redirectURL': '',
      'headersSize': -1,
      'bodySize': bodySize ?? -1,
      if (failure != null && status == 0) '_error': failure,
    };
  }

  static List<_HarPair> _headers(NetworkLogPayload? payload) => [
        for (final MapEntry(:key, :value)
            in payload?.headers.entries ?? const <MapEntry<String, Object?>>[])
          for (final item in value is Iterable<Object?> ? value : [value])
            {'name': key, 'value': _text(item)},
      ];

  static List<_HarPair> _queryString(Uri uri) {
    try {
      return [
        for (final MapEntry(:key, value: values)
            in uri.queryParametersAll.entries)
          for (final value in values) {'name': key, 'value': value},
      ];
    } on FormatException {
      return const [];
    }
  }

  static String _mimeType(List<_HarPair> headers) => headers
      .where((header) => header['name']?.toLowerCase() == 'content-type')
      .map((header) => header['value'] ?? '')
      .firstWhere((value) => value.isNotEmpty, orElse: () => '');

  static String? _bodyText(NetworkLogPayload? payload) =>
      payload == null || !payload.hasBody ? null : _text(payload.body);

  static String _text(Object? value) => switch (value) {
        null => '',
        final String text => text,
        _ => jsonEncode(value),
      };
}

typedef _HarPair = Map<String, String>;

final class _HarLog {
  const _HarLog._(this.data, this.failure);

  factory _HarLog.prepare(
    ISpectLogData log, {
    required RedactionService? redactor,
    required DiagnosticResourceLimits resourceLimits,
  }) {
    final record = prepareExportRecord(
      log,
      redactor: redactor,
      resourceLimits: resourceLimits,
    );
    if (record is! Map<Object?, Object?>) {
      throw const FormatException('Unexpected export record');
    }
    final additionalData = record['additional-data'];
    return _HarLog._(
      ISpectLogData(
        null,
        key: captureISpectLogDataForEgress(log).key,
        additionalData: additionalData is Map<Object?, Object?>
            ? {
                for (final MapEntry(:key, :value) in additionalData.entries)
                  if (key is String) key: value,
              }
            : null,
        resourceLimits: resourceLimits,
      ),
      _failure(record, additionalData),
    );
  }

  final ISpectLogData data;
  final String? failure;

  static String? _failure(
    Map<Object?, Object?> record,
    Object? additionalData,
  ) {
    final trace = _map(additionalData);
    final errorData =
        _map(_map(trace[TraceKeys.meta])[NetworkJsonKeys.errorData]);
    return [
      errorData[NetworkJsonKeys.message],
      record['exception'],
      record['error'],
      errorData[NetworkJsonKeys.type],
      trace[TraceKeys.error],
    ].whereType<String>().where((text) => text.isNotEmpty).firstOrNull;
  }

  static Map<Object?, Object?> _map(Object? value) =>
      value is Map<Object?, Object?> ? value : const {};
}
