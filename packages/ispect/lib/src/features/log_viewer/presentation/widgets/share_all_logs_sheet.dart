import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/controllers/export_controller.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/models/export_format.dart';
import 'package:ispect/src/common/services/network_transaction_service.dart';
import 'package:ispect/src/common/utils/resource_limits.dart';
import 'package:ispect/src/common/widgets/export_sheet.dart';
import 'package:material_ui/material_ui.dart';

class ISpectShareAllLogsBottomSheet {
  const ISpectShareAllLogsBottomSheet({
    this.logs,
    this.onShare,
    this.metadataProvider,
  });

  final List<ISpectLogData>? logs;
  final ISpectShareCallback? onShare;
  final ISpectMetadataProvider? metadataProvider;

  Future<void> show(BuildContext context) {
    final options = context.iSpect.options;
    final snapshot = logs ?? ISpect.logger.history;
    final controller = ExportController(
      availableFormats: exportFormatsFor(snapshot),
      onShare: onShare ?? options.onShare,
    );

    return ISpectExportSheet.show(
      context,
      controller: controller,
      subtitle: context.ispectL10n.logCount(snapshot.length),
      contentBuilder: (format, {required action, redactKeys}) async {
        final metadata = await (metadataProvider ?? options.metadataProvider)
            ?.call();
        return buildLogsExportContent(
          format,
          logs: snapshot,
          redactKeys: redactKeys,
          metadata: metadata,
        );
      },
    ).whenComplete(controller.dispose);
  }
}

/// Formats that can represent [logs]: HAR needs at least one HTTP request.
List<ExportFormat> exportFormatsFor(List<ISpectLogData> logs) => [
  ...ExportFormat.logFormats,
  if (logs.any(
    (log) => httpTransactionMatcher.extractCorrelationId(log) != null,
  ))
    ExportFormat.har,
];

/// Encodes the supplied log snapshot for the shared export sheet.
Future<String> buildLogsExportContent(
  ExportFormat format, {
  required List<ISpectLogData> logs,
  Set<String>? redactKeys,
  RedactionService? redactionService,
  ISpectMetadata? metadata,
}) async {
  if (logs.isEmpty) return '';

  final effectiveRedactor = ISpectRedaction.resolveService(
    service: redactionService,
    sensitiveKeys: redactKeys,
  );
  final limits = (ISpectResourceLimits.current)..validate();
  final scheduling =
      (ISpect.loggerIfInitialized?.options.processingPolicy ??
            DiagnosticProcessingPolicy.balanced)
        ..validate();
  if (logs.length >= scheduling.backgroundExportEntryThreshold) {
    await Future<void>.delayed(Duration.zero);
  }
  return switch (format) {
    ExportFormat.json =>
      LogsJsonService(
        resourceLimits: limits,
        processingPolicy: scheduling,
      ).exportToJson(
        logs,
        redactionService: effectiveRedactor,
        metadata: metadata,
      ),
    ExportFormat.text => LogExporter.toTextAsync(
      logs,
      redactionService: effectiveRedactor,
      metadata: metadata,
      resourceLimits: limits,
    ),
    ExportFormat.markdown => LogExporter.toMarkdownAsync(
      logs,
      redactionService: effectiveRedactor,
      metadata: metadata,
      resourceLimits: limits,
    ),
    ExportFormat.csv => LogExporter.toCsvAsync(
      logs,
      redactionService: effectiveRedactor,
      resourceLimits: limits,
    ),
    ExportFormat.har => HarExporter.export(
      NetworkTransactionService(
        matcher: httpTransactionMatcher,
      ).getGroupedEntries(logs, 0).transactions.values.toList(),
      redactionService: effectiveRedactor,
      resourceLimits: limits,
    ),
  };
}
