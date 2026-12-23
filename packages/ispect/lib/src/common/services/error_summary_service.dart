import 'dart:convert';

import 'package:ispect/src/common/extensions/datetime.dart';
import 'package:ispect/src/common/services/network_transaction_service.dart';
import 'package:ispect/src/common/utils/severity_bar.dart';
import 'package:ispectify/ispectify.dart';

/// One time an error was logged.
final class ErrorOccurrence {
  const ErrorOccurrence(this.log, {this.request});

  final ISpectLogData log;

  /// The request log of a failed HTTP exchange, when it was captured.
  final ISpectLogData? request;

  DateTime get time => log.time;
}

/// Errors that share a cause, shown as one row of the error summary.
final class ErrorGroup {
  const ErrorGroup({
    required this.id,
    required this.title,
    required this.location,
    required this.occurrences,
  });

  final String id;

  /// What went wrong, worded as in the latest occurrence.
  final String title;

  /// Where it went wrong, or null when the logs don't say.
  final String? location;

  /// Every occurrence, oldest first. Never empty.
  final List<ErrorOccurrence> occurrences;

  ErrorOccurrence get first => occurrences.first;

  ErrorOccurrence get latest => occurrences.last;

  int get count => occurrences.length;

  /// Whether every occurrence was logged on one calendar day.
  bool get isWithinOneDay =>
      first.time.toFormattedString() == latest.time.toFormattedString();
}

final class _Cause {
  const _Cause({required this.id, required this.title, this.location});

  final String id;
  final String title;
  final String? location;
}

/// Groups errors by cause: exceptions by type and top stack frames, failed
/// requests by method, path and status, and everything else by its text.
///
/// Ids and numbers in paths and texts don't tell causes apart.
final class ErrorSummaryService {
  static const _framesInFingerprint = 3;

  final _transactions = NetworkTransactionService();
  final _causes = Expando<_Cause>();

  List<ISpectLogData>? _cachedLogs;
  List<ErrorGroup> _cachedGroups = const [];

  /// Returns the errors among [logs], the most frequent first and the most
  /// recent first among equally frequent ones.
  List<ErrorGroup> summarize(List<ISpectLogData> logs) {
    if (identical(logs, _cachedLogs)) return _cachedGroups;
    _cachedLogs = logs;
    return _cachedGroups = _summarize(logs);
  }

  List<ErrorGroup> _summarize(List<ISpectLogData> logs) {
    final rows = _transactions.getGroupedEntries(logs, 0).entries;
    final causes = <String, List<(ErrorOccurrence, _Cause)>>{};
    for (final row in rows) {
      final found = switch (row) {
        final NetworkTransaction transaction => _failedRequest(transaction),
        final ISpectLogData log
            when classifySeverity(log) == LogSeverity.error =>
          log.isHttpLog
              ? _failedRequest(
                  NetworkTransaction(
                    requestId: log.id,
                    request: log,
                    error: log,
                  ),
                )
              : (ErrorOccurrence(log), _causeOf(log)),
        _ => null,
      };
      if (found == null) continue;
      (causes[found.$2.id] ??= []).add(found);
    }

    return [
      for (final MapEntry(key: id, value: found) in causes.entries)
        _group(id, found),
    ]..sort((a, b) {
      final byCount = b.count.compareTo(a.count);
      return byCount != 0 ? byCount : b.latest.time.compareTo(a.latest.time);
    });
  }

  ErrorGroup _group(String id, List<(ErrorOccurrence, _Cause)> found) {
    found.sort((a, b) => a.$1.time.compareTo(b.$1.time));
    final (_, cause) = found.last;
    return ErrorGroup(
      id: id,
      title: cause.title,
      location: cause.location,
      occurrences: List.unmodifiable([
        for (final (occurrence, _) in found) occurrence,
      ]),
    );
  }

  (ErrorOccurrence, _Cause)? _failedRequest(NetworkTransaction transaction) {
    final request = transaction.request;
    final failure = [
      ?transaction.error,
      ?transaction.response,
      request,
    ].where((log) => classifySeverity(log) == LogSeverity.error).firstOrNull;
    if (failure == null) return null;

    final occurrence = ErrorOccurrence(
      failure,
      request: identical(request, failure) ? null : request,
    );
    final url = transaction.url;
    if (url == null) return (occurrence, _causeOf(failure));

    final (:host, :path) = _splitUrl(url);
    final status =
        transaction.statusCode ?? _typeOf(_failureText(failure) ?? '');
    final title = [?transaction.method, path].join(' ');
    return (
      occurrence,
      _Cause(
        id: 'http|$title|$host|$status',
        title: title,
        location: [
          '$status',
          host,
        ].where((part) => part.isNotEmpty).join(' · '),
      ),
    );
  }

  _Cause _causeOf(ISpectLogData log) => _causes[log] ??= _findCause(log);

  _Cause _findCause(ISpectLogData log) {
    final captured = captureISpectLogWithoutPayload(log);
    final key = captured.key ?? '';
    final failure = _failureText(log);
    final title = failure ?? log.messageText;
    final frames = _topFrames(captured.stackTraceText);
    if (frames.isEmpty) {
      final operation = _tracedOperation(log);
      return _Cause(
        id: [
          'text',
          key,
          operation,
          title,
        ].join('|').replaceAll(_idPattern, '#'),
        title: title,
        location: failure == null || operation.isEmpty ? null : operation,
      );
    }
    final type = failure == null ? key : _typeOf(failure);
    return _Cause(
      id: 'stack|$type|${frames.join('|')}',
      title: title,
      location: _describeFrame(frames.first),
    );
  }

  String? _failureText(ISpectLogData log) {
    final captured = captureISpectLogWithoutPayload(log);
    return [
      if (log.traceCategory != null) _textField(log, TraceKeys.error),
      captured.exceptionText,
      captured.errorText,
    ].nonNulls.where((text) => text.trim().isNotEmpty).firstOrNull;
  }

  String _tracedOperation(ISpectLogData log) => log.traceCategory == null
      ? ''
      : [
          ?_textField(log, TraceKeys.operation),
          ?_textField(log, TraceKeys.target),
        ].join(' ');

  String? _textField(ISpectLogData log, String key) =>
      switch (maskedDiagnosticField(log, key)) {
        final String text => text,
        _ => null,
      };

  static final _idPattern = RegExp(
    r'(?<![\w-])(?:'
    '[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}'
    '|0x[0-9a-f]+'
    r'|(?=[a-f]*\d)[0-9a-f]{8,}'
    r'|(?=(?:[a-z_-]*\d){3})[a-z0-9_-]{16,}'
    r')(?![\w-])'
    r'|\d+',
    caseSensitive: false,
  );

  static final _prefixedIdPattern = RegExp(r'^[A-Za-z]+[-_]\d[\d-]*$');

  bool _isIdSegment(String segment) {
    final match = _idPattern.matchAsPrefix(segment);
    return match?.end == segment.length || _prefixedIdPattern.hasMatch(segment);
  }

  ({String host, String path}) _splitUrl(String url) {
    final bare = url.split(RegExp('[?#]')).first;
    final schemeEnd = bare.indexOf('://');
    final rest = schemeEnd < 0 ? bare : bare.substring(schemeEnd + 3);
    final pathStart = schemeEnd < 0 ? 0 : rest.indexOf('/');
    final host = pathStart < 0 ? rest : rest.substring(0, pathStart);
    final path = pathStart < 0 ? '/' : rest.substring(pathStart);
    return (
      host: host,
      path: [
        for (final segment in path.split('/'))
          if (_isIdSegment(segment)) '{id}' else segment,
      ].join('/'),
    );
  }

  static final _typeEnd = RegExp(r'[:(\n]| \[');

  String _typeOf(String failure) => failure
      .trimLeft()
      .split(_typeEnd)
      .first
      .trim()
      .replaceAll(_idPattern, '#');

  static final _frameNumber = RegExp(r'^#\d+\s+');
  static final _webFrame = RegExp(r'\s\d+:\d+(?:\s|$)|:\d+:\d+\)?$');
  static final _absoluteAddress = RegExp(r'\babs [0-9a-f]+ ');

  bool _isSdkFrame(String frame) =>
      frame.contains('(dart:') ||
      frame.contains('(package:flutter/') ||
      frame.startsWith('dart:') ||
      frame.startsWith('package:flutter/') ||
      frame.contains('dart-sdk/');

  /// The frames closest to the failure, without the SDK ones unless there is
  /// nothing else.
  List<String> _topFrames(String? stackTrace) {
    if (stackTrace == null) return const [];
    final appFrames = <String>[];
    final sdkFrames = <String>[];
    for (final raw in LineSplitter.split(stackTrace)) {
      final line = raw.trim();
      if (!_frameNumber.hasMatch(line) && !_webFrame.hasMatch(line)) continue;
      final frame = line
          .replaceFirst(_frameNumber, '')
          .replaceFirst(_absoluteAddress, '');
      if (_isSdkFrame(frame)) {
        if (sdkFrames.length < _framesInFingerprint) sdkFrames.add(frame);
        continue;
      }
      appFrames.add(frame);
      if (appFrames.length == _framesInFingerprint) break;
    }
    return appFrames.isEmpty ? sdkFrames : appFrames;
  }

  static final _vmFrame = RegExp(r'^(.+) \((?:.*/)?([^/]+?\.dart:\d+)');

  String _describeFrame(String frame) => switch (_vmFrame.firstMatch(frame)) {
    final match? => '${match[1]} · ${match[2]}',
    null => frame,
  };
}
