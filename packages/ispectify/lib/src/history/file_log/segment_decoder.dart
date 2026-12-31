import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ispectify/ispectify.dart';
import 'package:ispectify/src/history/file_log/file_log_codec.dart';
import 'package:ispectify/src/history/file_log/file_log_limits.dart';
import 'package:ispectify/src/models/log_id.dart';
import 'package:ispectify/src/utils/event_loop_slice.dart';

typedef DecodedLog = ({String id, DateTime time, ISpectLogData log});

/// What one stored file held, newest record first.
typedef DecodedFile = ({
  List<DecodedLog> logs,
  List<FileLogHistoryException> errors,
  int inspectedRecords,
  bool hasReachedRecordLimit,
});

/// Decodes and redacts the content of stored files under the redaction policy
/// that was active when the decoder was created.
///
/// Files of at least the background processing threshold are decoded in another
/// isolate, and a large segment in several at once. When the redaction service
/// cannot be sent there, the calling isolate decodes them in short slices.
final class SegmentDecoder {
  SegmentDecoder({
    required FileLogCodec codec,
    required ISpectLoggerOptions loggerOptions,
    required FileLogLimits limits,
    required String sessionId,
  })  : _codec = codec,
        _resourceLimits = loggerOptions.resourceLimits,
        _backgroundThresholdBytes =
            loggerOptions.processingPolicy.backgroundProcessingThresholdBytes,
        _recordBytes = limits.recordBytes,
        _importCharacters = limits.importCharacters,
        _importBytes = limits.importBytes,
        _readNodes = limits.readNodes,
        _readRecords = limits.readRecords,
        _sessionId = sessionId,
        _redactionEnabled = ISpectRedaction.enabled,
        _redactionService = ISpectRedaction.service;

  static final int _maxParts = (Platform.numberOfProcessors - 2).clamp(1, 6);

  final FileLogCodec _codec;
  final DiagnosticResourceLimits _resourceLimits;
  final int _backgroundThresholdBytes;
  final int _recordBytes;
  final int _importCharacters;
  final int _importBytes;
  final int _readNodes;
  final int _readRecords;
  final String _sessionId;
  final bool _redactionEnabled;
  final RedactionService _redactionService;

  Future<DecodedFile> decodeSegment(
    Uint8List bytes, {
    required String path,
    required int maxRecords,
  }) async {
    final parts = _partsOf(bytes);
    final decodedParts = await Future.wait([
      for (final part in parts)
        _decodePart(part, path: path, maxRecords: maxRecords),
    ]);
    if (decodedParts.length == 1) return decodedParts.single;

    final logs = <DecodedLog>[];
    final errors = <FileLogHistoryException>[];
    var inspectedRecords = 0;
    var hasReachedRecordLimit = false;
    for (final (index, decodedPart) in decodedParts.indexed) {
      final remaining = maxRecords - inspectedRecords;
      final decoded = decodedPart.inspectedRecords > remaining
          ? await _decodePart(parts[index], path: path, maxRecords: remaining)
          : decodedPart;
      logs.addAll(decoded.logs);
      errors.addAll(decoded.errors);
      inspectedRecords += decoded.inspectedRecords;
      hasReachedRecordLimit = decoded.hasReachedRecordLimit;
      if (hasReachedRecordLimit) break;
    }
    return (
      logs: logs,
      errors: errors,
      inspectedRecords: inspectedRecords,
      hasReachedRecordLimit: hasReachedRecordLimit,
    );
  }

  /// Splits [bytes] between records, newest part first.
  List<Uint8List> _partsOf(Uint8List bytes) {
    final count = math.min(
      _maxParts,
      bytes.length ~/ (_backgroundThresholdBytes * 2),
    );
    if (count < 2) return [bytes];
    final parts = <Uint8List>[];
    var end = bytes.length;
    for (var index = count - 1; index > 0; index--) {
      final start = bytes.lastIndexOf(0x0A, bytes.length * index ~/ count) + 1;
      if (start == 0 || start >= end) continue;
      parts.add(bytes.sublist(start, end));
      end = start;
    }
    return parts..add(bytes.sublist(0, end));
  }

  Future<DecodedFile> _decodePart(
    Uint8List bytes, {
    required String path,
    required int maxRecords,
  }) =>
      _decode(
        bytes.length,
        (slice) => _decodeSegment(
          bytes,
          path: path,
          maxRecords: maxRecords,
          slice: slice,
        ),
      );

  Future<DecodedFile> decodeLegacy(
    String text, {
    required String path,
    required int maxRecords,
  }) =>
      _decode(
        text.length,
        (slice) => _decodeLegacy(
          text,
          path: path,
          maxRecords: maxRecords,
          slice: slice,
        ),
      );

  Future<DecodedFile> _decode(
    int size,
    Future<DecodedFile> Function(EventLoopSlice? slice) body,
  ) async {
    if (size >= _backgroundThresholdBytes) {
      try {
        return await Isolate.run(
          () => _withPolicy(() => body(null)),
          debugName: 'ISpect session read',
        );
      } on FileLogHistoryException {
        rethrow;
      } on Object {
        return _withPolicy(() => body(EventLoopSlice()));
      }
    }
    return _withPolicy(() => body(EventLoopSlice()));
  }

  Future<DecodedFile> _withPolicy(Future<DecodedFile> Function() body) =>
      ISpectRedaction.runWithPolicy(
        enabled: _redactionEnabled,
        service: _redactionService,
        body: body,
      );

  Future<DecodedFile> _decodeSegment(
    Uint8List bytes, {
    required String path,
    required int maxRecords,
    required EventLoopSlice? slice,
  }) async {
    final logs = <DecodedLog>[];
    final errors = <FileLogHistoryException>[];
    var inspectedRecords = 0;
    DecodedFile result({bool hasReachedRecordLimit = false}) => (
          logs: logs,
          errors: errors,
          inspectedRecords: inspectedRecords,
          hasReachedRecordLimit: hasReachedRecordLimit,
        );

    final completeLength = bytes.lastIndexOf(0x0A) + 1;
    if (completeLength == 0) return result();
    final String text;
    try {
      text = utf8.decoder.convert(bytes, 0, completeLength);
    } on FormatException catch (_, stackTrace) {
      errors.add(
        FileLogFormatException(
          operation: 'decodeSegmentUtf8',
          path: path,
          cause: const FormatException('Invalid file-log UTF-8'),
          stackTrace: stackTrace,
        ),
      );
      return result();
    }

    var lineEnd = text.length;
    for (var index = text.length - 1; index >= -1; index--) {
      if (index >= 0 && text.codeUnitAt(index) != 0x0a) continue;
      final lineStart = index + 1;
      if (lineStart == lineEnd) {
        lineEnd = index;
        continue;
      }
      if (inspectedRecords >= maxRecords) {
        return result(hasReachedRecordLimit: true);
      }
      inspectedRecords++;
      if (slice != null && slice.isSpent) await slice.renew();
      final line = text.substring(lineStart, lineEnd);
      lineEnd = index;
      try {
        logs.add(_decodeRecord(line));
      } on FileLogAccessException {
        rethrow;
      } on FileLogLimitException catch (error) {
        errors.add(error);
      } on FileLogFormatException catch (error) {
        errors.add(error);
      }
    }
    return result();
  }

  DecodedLog _decodeRecord(String line) {
    final log = _codec.decodeLine(
      line,
      maxCharacters: _recordBytes,
      maxEncodedBytes: _recordBytes,
      maxDepth: _resourceLimits.maxTraversalDepth,
      maxNodes: _resourceLimits.maxImportNodes,
      maxCollectionItems: _resourceLimits.maxCollectionItems,
    );
    if (!ISpectRedaction.enabled) return _decoded(log);
    final storedSessionId = captureISpectLogDataForEgress(
      log,
    ).additionalData?[TraceKeys.sessionId];
    return _decoded(
      storedSessionId is String && LogId.isValid(storedSessionId)
          ? _roundTrip(log, sessionId: storedSessionId)
          : _roundTripWithoutSession(log),
    );
  }

  Future<DecodedFile> _decodeLegacy(
    String text, {
    required String path,
    required int maxRecords,
    required EventLoopSlice? slice,
  }) async {
    final logs = <DecodedLog>[];
    final errors = <FileLogHistoryException>[];
    var inspectedRecords = 0;
    var hasReachedRecordLimit = false;
    try {
      final legacyLogs = _codec.decodeLegacyArray(
        text,
        maxCharacters: _importCharacters,
        maxEncodedBytes: _importBytes,
        maxDepth: _resourceLimits.maxTraversalDepth,
        maxNodes: _readNodes,
        maxCollectionItems: _resourceLimits.maxCollectionItems,
        maxRootCollectionItems: _readRecords,
      );
      for (final log in legacyLogs.reversed) {
        if (inspectedRecords >= maxRecords) {
          hasReachedRecordLimit = true;
          break;
        }
        inspectedRecords++;
        if (slice != null && slice.isSpent) await slice.renew();
        logs.add(
          _decoded(
            ISpectRedaction.enabled ? _roundTripWithoutSession(log) : log,
          ),
        );
      }
    } on FileLogAccessException {
      rethrow;
    } on FileLogHistoryException catch (error) {
      errors.add(error);
    } catch (error, stackTrace) {
      errors.add(
        FileLogFormatException(
          operation: 'readLegacy',
          path: path,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
    return (
      logs: logs,
      errors: errors,
      inspectedRecords: inspectedRecords,
      hasReachedRecordLimit: hasReachedRecordLimit,
    );
  }

  DecodedLog _decoded(ISpectLogData log) {
    final captured = captureISpectLogDataForEgress(log);
    return (id: captured.id, time: captured.time, log: log);
  }

  ISpectLogData _roundTrip(ISpectLogData data, {required String sessionId}) =>
      _codec.roundTrip(data, sessionId: sessionId, maxBytes: _recordBytes);

  ISpectLogData _roundTripWithoutSession(ISpectLogData data) =>
      FileLogCodec.withoutSessionId(
        _roundTrip(FileLogCodec.withoutSessionId(data), sessionId: _sessionId),
      );
}
