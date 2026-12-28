import 'package:material_ui/material_ui.dart';

/// Supported file formats for log export.
enum ExportFormat {
  json('JSON', 'json', Icons.data_object_rounded),
  text('Text', 'txt', Icons.text_snippet_outlined),
  markdown('Markdown', 'md', Icons.article_outlined),
  csv('CSV', 'csv', Icons.table_chart_outlined),
  har('HAR', 'har', Icons.http_rounded);

  const ExportFormat(this.label, this.extension, this.icon);

  /// Formats that can hold any log. [har] holds HTTP requests only.
  static const List<ExportFormat> logFormats = [json, text, markdown, csv];

  final String label;
  final String extension;
  final IconData icon;
}

/// The kind of export action being performed.
///
/// Passed to [ExportContentBuilder] so callers can vary content
/// (e.g. full data for share/download, truncated for clipboard copy).
enum ExportAction { share, download, copy }

/// Builds the export content string for a given [format] and [action].
///
/// [redactKeys] is an optional local policy override. A null value tells the
/// receiving exporter to resolve the global redaction policy.
typedef ExportContentBuilder =
    Future<String> Function(
      ExportFormat format, {
      required ExportAction action,
      Set<String>? redactKeys,
    });
