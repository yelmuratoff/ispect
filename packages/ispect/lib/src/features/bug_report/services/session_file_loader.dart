import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/utils/resource_limits.dart';

/// The decoded content of a session file.
@immutable
final class SessionFile {
  const SessionFile({
    required this.logs,
    required this.report,
    required this.metadata,
    required this.skippedEntries,
    this.skippedImages = 0,
    this.isReportUnreadable = false,
  });

  static const _exportFields = {
    'exportedAt',
    'version',
    'totalLogs',
    'exportedLogs',
    'truncated',
    'platform',
  };

  final List<ISpectLogData> logs;
  final ISpectBugReport? report;
  final Map<String, dynamic> metadata;
  final int skippedEntries;

  /// Pictures of the report that could not be read.
  final int skippedImages;

  /// Whether the file has a report that could not be read.
  final bool isReportUnreadable;

  bool get isTruncated => metadata['truncated'] == true;

  /// The metadata that describes the app and the device.
  Iterable<MapEntry<String, dynamic>> get hostMetadata =>
      metadata.entries.where((entry) => !_exportFields.contains(entry.key));
}

typedef _SessionInput = ({
  String content,
  DiagnosticResourceLimits resourceLimits,
  DiagnosticProcessingPolicy processingPolicy,
  bool redactionEnabled,
  RedactionService redactionService,
});

/// Decodes a session file, off the UI isolate for large content where isolates
/// exist. Throws [FormatException] when the content is not a readable session.
Future<SessionFile> loadSessionFile(String content) async {
  final policy =
      ISpect.loggerIfInitialized?.options.processingPolicy ??
      DiagnosticProcessingPolicy.balanced;
  final input = (
    content: content,
    resourceLimits: ISpectResourceLimits.current,
    processingPolicy: policy,
    redactionEnabled: ISpectRedaction.enabled,
    redactionService: ISpectRedaction.service,
  );
  if (content.length < policy.backgroundProcessingThresholdBytes) {
    return _decode(input);
  }
  if (kIsWeb) return Future(() => _decode(input));
  try {
    return await compute(
      _decodeInBackground,
      input,
      debugLabel: 'ISpect session import',
    );
  } on FormatException {
    rethrow;
  } on Object {
    return _decode(input);
  }
}

Future<SessionFile> _decodeInBackground(_SessionInput input) =>
    ISpectRedaction.runWithPolicy(
      enabled: input.redactionEnabled,
      service: input.redactionService,
      body: () => _decode(input),
    );

Future<SessionFile> _decode(_SessionInput input) async {
  final service = LogsJsonService(
    resourceLimits: input.resourceLimits,
    processingPolicy: input.processingPolicy,
  );
  final session = await service.importSession(input.content);
  return SessionFile(
    logs: session.logs.logs,
    report: session.report,
    metadata: session.metadata ?? const {},
    skippedEntries: session.logs.skippedEntries,
    skippedImages: session.skippedImages,
    isReportUnreadable: session.isReportUnreadable,
  );
}
