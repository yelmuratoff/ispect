import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ispectify/ispectify.dart';
import 'package:ispectify/src/history/file_log/file_log_codec.dart';
import 'package:ispectify/src/history/file_log/file_log_layout.dart';
import 'package:ispectify/src/history/file_log/file_log_limits.dart';
import 'package:ispectify/src/history/file_log/managed_log_store.dart';
import 'package:ispectify/src/history/file_log/segment_decoder.dart';

/// Decodes stored segments, archives, and legacy day files back into
/// [ISpectLogData], newest file first, deduplicated by id and sorted by time.
///
/// Per-record failures are reported through [onError] and skipped; access
/// failures propagate because they indicate tampering with the store.
final class SegmentReader {
  const SegmentReader({
    required ManagedLogStore store,
    required FileLogCodec codec,
    required FileLogHistoryOptions options,
    required ISpectLoggerOptions loggerOptions,
    required FileLogLimits limits,
    required String sessionId,
    required void Function(FileLogHistoryException error) onError,
  })  : _store = store,
        _codec = codec,
        _options = options,
        _loggerOptions = loggerOptions,
        _limits = limits,
        _sessionId = sessionId,
        _onError = onError;

  final ManagedLogStore _store;
  final FileLogCodec _codec;
  final FileLogHistoryOptions _options;
  final ISpectLoggerOptions _loggerOptions;
  final FileLogLimits _limits;
  final String _sessionId;
  final void Function(FileLogHistoryException error) _onError;

  Future<List<ISpectLogData>> readDirectory(Directory directory) async {
    final validated = await _store.validatedDateDirectory(
      directory.path,
      operation: 'readDirectory',
      allowMissing: true,
    );
    if (validated == null) return const [];
    return readFiles(
      await _store.segmentFiles(
        validated,
        includeArchives: true,
        operation: 'readDirectory',
      ),
    );
  }

  Future<List<ISpectLogData>> readFiles(Iterable<File> files) async {
    final decoder = SegmentDecoder(
      codec: _codec,
      loggerOptions: _loggerOptions,
      limits: _limits,
      sessionId: _sessionId,
    );
    final byId = <String, DecodedLog>{};
    var decodedBytes = 0;
    var inspectedRecords = 0;
    for (final file in files.toList(growable: false).reversed) {
      final isLegacy = FileLogLayout.legacyNamePattern.hasMatch(
        FileLogLayout.basename(file.path),
      );
      final maxBytes = _options.maxTotalSize - decodedBytes;
      final maxRecords = _limits.readRecords - inspectedRecords;
      final ({int bytes, DecodedFile decoded})? content;
      try {
        content = isLegacy
            ? await _readLegacy(
                file,
                decoder: decoder,
                maxBytes: maxBytes,
                maxRecords: maxRecords,
              )
            : await _readSegment(
                file,
                decoder: decoder,
                maxBytes: maxBytes,
                maxRecords: maxRecords,
              );
      } on FileLogAccessException {
        rethrow;
      } on FileLogHistoryException catch (error) {
        _onError(error);
        continue;
      } catch (error, stackTrace) {
        _onError(
          FileLogFormatException(
            operation: isLegacy ? 'readLegacy' : 'readSegment',
            path: file.path,
            cause: error,
            stackTrace: stackTrace,
          ),
        );
        continue;
      }
      if (content == null) {
        _onError(
          FileLogLimitException(operation: 'readTotalSize', path: file.path),
        );
        break;
      }
      final (:bytes, :decoded) = content;
      decodedBytes += bytes;
      inspectedRecords += decoded.inspectedRecords;
      decoded.errors.forEach(_onError);
      for (final entry in decoded.logs) {
        byId.putIfAbsent(entry.id, () => entry);
      }
      if (decoded.hasReachedRecordLimit) {
        _onError(const FileLogLimitException(operation: 'readRecordCount'));
        break;
      }
    }
    final entries = byId.values.toList()
      ..sort((left, right) {
        final byTime = left.time.compareTo(right.time);
        return byTime != 0 ? byTime : left.id.compareTo(right.id);
      });
    return [for (final entry in entries) entry.log];
  }

  /// Returns null when [file] is larger than [maxBytes].
  Future<({int bytes, DecodedFile decoded})?> _readLegacy(
    File file, {
    required SegmentDecoder decoder,
    required int maxBytes,
    required int maxRecords,
  }) async {
    final length = await _store.managedFileLength(
      file,
      operation: 'readLegacy',
    );
    if (length > maxBytes) return null;
    final decoded = await decoder.decodeLegacy(
      await _store.readLegacyText(file),
      path: file.path,
      maxRecords: maxRecords,
    );
    return (bytes: length, decoded: decoded);
  }

  /// Returns null when [file] holds more than [maxBytes].
  Future<({int bytes, DecodedFile decoded})?> _readSegment(
    File file, {
    required SegmentDecoder decoder,
    required int maxBytes,
    required int maxRecords,
  }) async {
    final bytes = await _store.readArtifactBytes(file);
    if (bytes.length > maxBytes) return null;
    final decoded = await decoder.decodeSegment(
      bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
      path: file.path,
      maxRecords: maxRecords,
    );
    return (bytes: bytes.length, decoded: decoded);
  }

  Future<int> countDateEntries(DateTime date) async {
    var count = 0;
    var decodedBytes = 0;
    final directory = await _store.validatedDateDirectory(
      _store.dateDirectoryPath(date),
      operation: 'countDateEntries',
      allowMissing: true,
    );
    if (directory != null) {
      final files = await _store.segmentFiles(
        directory,
        includeArchives: true,
        operation: 'countDateEntries',
      );
      for (final file in files) {
        List<int> bytes;
        try {
          bytes = await _store.readArtifactBytes(file);
        } on FileLogLimitException catch (error) {
          _onError(error);
          continue;
        } on FileLogAccessException {
          rethrow;
        } catch (error, stackTrace) {
          _onError(
            FileLogFormatException(
              operation: 'readSegment',
              path: file.path,
              cause: error,
              stackTrace: stackTrace,
            ),
          );
          continue;
        }
        decodedBytes += bytes.length;
        if (decodedBytes > _options.maxTotalSize) {
          throw FileLogLimitException(
            operation: 'countDateEntries',
            path: file.path,
          );
        }
        final completeLength = bytes.isNotEmpty && bytes.last == 0x0A
            ? bytes.length
            : bytes.lastIndexOf(0x0A) + 1;
        if (completeLength == 0) continue;
        String text;
        try {
          text = utf8.decoder.convert(bytes, 0, completeLength);
        } on FormatException catch (_, stackTrace) {
          _onError(
            FileLogFormatException(
              operation: 'decodeSegmentUtf8',
              path: file.path,
              cause: const FormatException('Invalid file-log UTF-8'),
              stackTrace: stackTrace,
            ),
          );
          continue;
        }
        var lineStart = 0;
        for (var index = 0; index <= text.length; index++) {
          if (index != text.length && text.codeUnitAt(index) != 0x0a) {
            continue;
          }
          if (index > lineStart) {
            count++;
            if (count > _limits.readRecords) {
              throw const FileLogLimitException(
                operation: 'countDateEntries',
              );
            }
          }
          lineStart = index + 1;
        }
      }
    }
    final legacy = await _store.validatedLegacyFile(
      File(_store.legacyFilePath(date)),
      operation: 'countDateEntries',
      allowMissing: true,
    );
    if (legacy != null) {
      final legacyLength = await _store.managedFileLength(
        legacy,
        operation: 'countDateEntries',
      );
      if (decodedBytes + legacyLength > _options.maxTotalSize) {
        throw const FileLogLimitException(operation: 'countDateEntries');
      }
      try {
        count += _codec
            .decodeLegacyArray(
              await _store.readLegacyText(legacy),
              maxCharacters: _limits.importCharacters,
              maxEncodedBytes: _limits.importBytes,
              maxDepth: _loggerOptions.resourceLimits.maxTraversalDepth,
              maxNodes: _limits.readNodes,
              maxCollectionItems:
                  _loggerOptions.resourceLimits.maxCollectionItems,
              maxRootCollectionItems: _limits.readRecords,
            )
            .length;
      } on FileLogAccessException {
        rethrow;
      } on FileLogHistoryException catch (error) {
        _onError(error);
      } catch (error, stackTrace) {
        _onError(
          FileLogFormatException(
            operation: 'readLegacy',
            path: legacy.path,
            cause: error,
            stackTrace: stackTrace,
          ),
        );
      }
      if (count > _limits.readRecords) {
        throw const FileLogLimitException(operation: 'countDateEntries');
      }
    }
    return count;
  }
}
