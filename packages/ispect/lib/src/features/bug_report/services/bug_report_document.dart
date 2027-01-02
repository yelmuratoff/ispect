import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/bug_report/services/bug_report_contents.dart';
import 'package:ispect/src/features/bug_report/services/bug_report_markdown.dart';
import 'package:ispect/src/features/bug_report/services/report_failed_requests.dart';
import 'package:ispect/src/features/bug_report/services/session_file_loader.dart';

/// The text of a ticket. The Markdown and the report are null when the export
/// had no room for the report.
typedef BugReportTicket = ({
  String title,
  String? markdown,
  ISpectBugReport? report,
  List<ISpectFailedRequest> failedRequests,
});

/// A written report with its logs, ready to become a file or a ticket.
@immutable
final class BugReportDocument {
  const BugReportDocument({
    required this.contents,
    required this.report,
    required this.metadata,
  });

  static const _maxSubjectLength = 80;
  static const _fallbackSubject = 'ISpect bug report';
  static const _service = LogsJsonService();

  final BugReportContents contents;
  final ISpectBugReport report;
  final ISpectMetadata? metadata;

  /// Writes the content of the session file.
  Future<String> export() =>
      _service.exportToJson(contents.logs, metadata: metadata, report: report);

  /// Writes the title and the Markdown from what the redacting export gives
  /// back.
  Future<BugReportTicket> ticket(ISpectGeneratedLocalization? l10n) async {
    final json = await _service.exportToJson(
      const [],
      metadata: metadata,
      report: ISpectBugReport(
        whatHappened: report.whatHappened,
        expected: report.expected,
        createdAt: report.createdAt,
        from: report.from,
        until: report.until,
        steps: report.steps,
        activeChanges: report.activeChanges,
        about: report.about,
        errorCode: report.errorCode,
        fields: report.fields,
      ),
    );
    final written = _service.getReportFromJson(json);
    final subject = [
      written?.whatHappened,
      written?.about?.text,
      written?.expected,
    ].map((text) => text?.trim() ?? '').where((text) => text.isNotEmpty);
    final failedRequests = await reportFailedRequests(
      contents.logs,
      source: contents.source,
    );
    return (
      report: written,
      failedRequests: failedRequests,
      title: subject.isEmpty
          ? _fallbackSubject
          : _subjectOf(
              const LineSplitter().convert(subject.first).first.trim(),
            ),
      markdown: written == null
          ? null
          : bugReportMarkdown(
              written,
              metadata: _service.getMetadataFromJson(json) ?? const {},
              l10n: l10n ?? ISpectGeneratedLocalizationEn(),
              failedRequests: failedRequests,
            ),
    );
  }

  /// Writes what the tracker of the app gets.
  ///
  /// Throws [StateError] when the export has no room for the report.
  Future<ISpectReportRequest> request({
    required String id,
    required String fileName,
    ISpectGeneratedLocalization? l10n,
  }) async {
    final content = await export();
    final (:title, :markdown, report: written, :failedRequests) = await ticket(
      l10n,
    );
    if (markdown == null || written == null) {
      throw StateError('The export has no room for the report');
    }
    return ISpectReportRequest(
      id: id,
      title: title,
      markdown: markdown,
      report: await loadSessionReport(content) ?? written,
      sessionJson: content,
      fileName: fileName,
      failedRequests: failedRequests,
    );
  }

  static String _subjectOf(String line) {
    final runes = line.runes;
    if (runes.length <= _maxSubjectLength) return line;
    final start = String.fromCharCodes(runes.take(_maxSubjectLength - 1));
    return '${start.trimRight()}…';
  }
}
