import 'package:ispectify/src/history/serialization.dart';
import 'package:ispectify/src/models/data.dart';
import 'package:ispectify/src/models/diagnostic_resource_limits.dart';
import 'package:ispectify/src/redaction/egress_provenance.dart';
import 'package:ispectify/src/redaction/redaction_service.dart';

/// Returns the bounded JSON form of [log] for an outbound document.
///
/// A null [redactor] leaves the captured values unmasked.
Object? prepareExportRecord(
  ISpectLogData log, {
  required RedactionService? redactor,
  required DiagnosticResourceLimits resourceLimits,
}) {
  if (redactor == null) {
    return LogExportOutput.boundJsonValue(
      log.toExportJson(redactionActive: false),
      resourceLimits: resourceLimits,
    );
  }
  if (isExportRedacted(
    log,
    service: redactor,
    resourceLimits: resourceLimits,
  )) {
    return log.toExportJson(redactionActive: false);
  }
  return redactor.redactEnvelopeForExport(
    log.toExportJson(redactionActive: true),
    rootValueKeys: const {'key'},
    resourceLimits: resourceLimits,
  );
}
