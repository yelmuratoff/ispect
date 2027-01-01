import 'package:ispect/src/common/models/ispect_bug_report.dart';
import 'package:meta/meta.dart';

/// A bug report that is ready to be sent to a tracker or a server.
///
/// Every field is redacted data, taken from the same export that writes a
/// session file. The pictures of [report] are masked when they are taken but
/// are not redacted after that.
@immutable
final class ISpectReportRequest {
  const ISpectReportRequest({
    required this.title,
    required this.markdown,
    required this.report,
    required this.sessionJson,
    required this.fileName,
  });

  /// The first line of the description, cut to 80 characters.
  final String title;

  /// The text of the ticket as Markdown.
  final String markdown;

  /// The report with its pictures.
  final ISpectBugReport report;

  /// The full content of the session file.
  final String sessionJson;

  /// A name for the session file, with its extension.
  final String fileName;

  @override
  String toString() => 'ISpectReportRequest(fileName: $fileName)';
}
