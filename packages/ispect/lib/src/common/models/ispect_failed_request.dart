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

  @internal
  Map<String, Object?> toJson() => {
    'method': method,
    'url': url,
    'time': time.toIso8601String(),
    'status': status,
    'durationMs': duration?.inMilliseconds,
    'count': count,
    'curl': curl,
  };

  /// Reads the output of [toJson]. Returns null for anything else.
  @internal
  static ISpectFailedRequest? tryParse(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final method = json['method'];
    final url = json['url'];
    final time = json['time'];
    final parsedTime = time is String ? DateTime.tryParse(time) : null;
    if (method is! String || url is! String || parsedTime == null) return null;
    final status = json['status'];
    final duration = json['durationMs'];
    final count = json['count'];
    final curl = json['curl'];
    return ISpectFailedRequest(
      method: method,
      url: url,
      time: parsedTime,
      status: status is String ? status : null,
      duration: duration is int ? Duration(milliseconds: duration) : null,
      count: count is int ? count : 1,
      curl: curl is String ? curl : null,
    );
  }
}
