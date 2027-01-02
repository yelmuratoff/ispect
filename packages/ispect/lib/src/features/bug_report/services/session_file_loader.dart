import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/utils/content_processing.dart';
import 'package:ispect/src/common/utils/resource_limits.dart';
import 'package:ispect/src/features/bug_report/services/bug_report_markdown.dart';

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
  Iterable<MapEntry<String, dynamic>> get hostMetadata => metadata.entries
      .where((entry) => !sessionExportFields.contains(entry.key));
}

typedef _SessionInput = ({
  String content,
  DiagnosticResourceLimits resourceLimits,
  DiagnosticProcessingPolicy processingPolicy,
  bool redactionEnabled,
  RedactionService redactionService,
});

typedef _ReportInput = ({
  String content,
  DiagnosticResourceLimits resourceLimits,
});

/// Reads the report of a session file with its pictures, off the UI isolate
/// for large content where isolates exist. Returns null when the content has
/// none that can be read.
Future<ISpectBugReport?> loadSessionReport(String content) async {
  final input = (
    content: content,
    resourceLimits: ISpectResourceLimits.current,
  );
  try {
    return await processContent(
      _readReport,
      input,
      contentLength: content.length,
      policy: _processingPolicy,
      debugLabel: 'ISpect report',
    );
  } on Object {
    return _readReport(input);
  }
}

ISpectBugReport? _readReport(_ReportInput input) => LogsJsonService(
  resourceLimits: input.resourceLimits,
).getReportFromJson(input.content);

DiagnosticProcessingPolicy get _processingPolicy =>
    ISpect.loggerIfInitialized?.options.processingPolicy ??
    DiagnosticProcessingPolicy.balanced;

/// Decodes a session file, off the UI isolate for large content where isolates
/// exist. Throws [FormatException] when the content is not a readable session.
Future<SessionFile> loadSessionFile(String content) async {
  final policy = _processingPolicy;
  final input = (
    content: content,
    resourceLimits: ISpectResourceLimits.current,
    processingPolicy: policy,
    redactionEnabled: ISpectRedaction.enabled,
    redactionService: ISpectRedaction.service,
  );
  try {
    return await processContent(
      _decodeWithPolicy,
      input,
      contentLength: content.length,
      policy: policy,
      debugLabel: 'ISpect session import',
    );
  } on FormatException {
    rethrow;
  } on Object {
    return _decode(input);
  }
}

Future<SessionFile> _decodeWithPolicy(_SessionInput input) =>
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
