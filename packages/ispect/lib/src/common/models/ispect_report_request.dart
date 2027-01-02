import 'package:ispect/src/common/models/ispect_bug_report.dart';
import 'package:ispect/src/common/models/ispect_failed_request.dart';
import 'package:meta/meta.dart';

/// A bug report that is ready to be sent to a tracker or a server.
///
/// Every field is redacted data, taken from the same export that writes a
/// session file. The pictures of [report] are masked when they are taken but
/// are not redacted after that.
@immutable
final class ISpectReportRequest {
  const ISpectReportRequest({
    required this.id,
    required this.title,
    required this.markdown,
    required this.report,
    required this.sessionJson,
    required this.fileName,
    this.failedRequests = const [],
  });

  /// Identifies the report. It stays the same when the same report is sent
  /// again and is new once the tester changed it.
  ///
  /// Holds only letters and digits. Write it into the ticket and look for it
  /// before creating another one, since a report that seemed to fail may have
  /// arrived.
  final String id;

  /// The first line of the description, or of the error in a report without
  /// one, cut to 80 characters.
  final String title;

  /// The text of the ticket as Markdown.
  final String markdown;

  /// The report with its pictures.
  final ISpectBugReport report;

  /// The full content of the session file.
  final String sessionJson;

  /// A name for the session file, with its extension.
  final String fileName;

  /// The failed requests that [markdown] lists, newest first.
  final List<ISpectFailedRequest> failedRequests;

  @override
  String toString() => 'ISpectReportRequest(id: $id, fileName: $fileName)';
}
