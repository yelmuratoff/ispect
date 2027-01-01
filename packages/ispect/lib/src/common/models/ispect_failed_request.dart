import 'package:meta/meta.dart';

/// A request that failed in the time window of a bug report.
///
/// Its texts come from the redacting export, as the session file does.
@immutable
final class ISpectFailedRequest {
  const ISpectFailedRequest({
    required this.method,
    required this.url,
    required this.time,
    this.status,
    this.duration,
    this.count = 1,
    this.curl,
  });

  final String method;
  final String url;

  /// When the latest of the equal failures started.
  final DateTime time;

  /// The HTTP status code, the gRPC status, or null without an answer.
  final String? status;
  final Duration? duration;

  /// How many times the same request failed the same way.
  final int count;

  /// The request as a cURL command, or null when there is none or it is too
  /// long for a ticket.
  final String? curl;
}
