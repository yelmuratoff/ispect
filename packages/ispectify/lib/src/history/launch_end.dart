import 'package:ispectify/src/models/log_id.dart';
import 'package:meta/meta.dart';

/// Why a launch ended badly.
enum LaunchEndKind {
  notResponding('not-responding'),
  watchdog('watchdog'),
  crash('crash'),
  nativeCrash('native-crash'),
  lowMemory('low-memory'),
  killed('killed');

  const LaunchEndKind(this.id);

  /// The stable name used in JSON.
  final String id;
}

/// The bad end of one app launch.
@immutable
final class LaunchEnd {
  const LaunchEnd({
    required this.kind,
    required this.endedAt,
    this.launchId,
    this.startedAt,
    this.detail,
  });

  /// Why the launch ended.
  final LaunchEndKind kind;

  /// When the launch ended.
  final DateTime endedAt;

  /// The ID of the launch that ended, or `null` when it is not known.
  final String? launchId;

  /// When the launch that ended started, or `null` when it is not known.
  final DateTime? startedAt;

  /// A short description of the end, without any app data.
  final String? detail;

  /// What happened in one English sentence, with [detail] when there is one.
  String get summary {
    final message = switch (kind) {
      LaunchEndKind.notResponding => 'Last launch stopped responding (ANR)',
      LaunchEndKind.watchdog =>
        'Last launch was stopped by the system watchdog',
      LaunchEndKind.crash => 'Last launch crashed',
      LaunchEndKind.nativeCrash => 'Last launch crashed in native code',
      LaunchEndKind.lowMemory => 'Last launch was killed: low memory',
      LaunchEndKind.killed => 'Last launch was killed by the system',
    };
    final detail = this.detail;
    if (detail == null || detail.isEmpty) return message;
    return '$message${message.contains(':') ? ' - ' : ': '}$detail';
  }

  static const _maxEpochMilliseconds = 8640000000000000;

  /// Reads the value written by [toJson], or returns `null` when [json] is
  /// not a valid launch end.
  static LaunchEnd? tryParse(Object? json) {
    if (json is! Map) return null;
    final id = json['kind'];
    final kind =
        LaunchEndKind.values.where((value) => value.id == id).firstOrNull;
    final endedAt = _tryParseTime(json['endedAt']);
    if (kind == null || endedAt == null) return null;

    final launchId = json['launchId'];
    if (launchId != null && (launchId is! String || !LogId.isValid(launchId))) {
      return null;
    }
    final rawStartedAt = json['startedAt'];
    final startedAt = _tryParseTime(rawStartedAt);
    if (rawStartedAt != null && startedAt == null) return null;
    final detail = json['detail'];
    if (detail != null && detail is! String) return null;

    return LaunchEnd(
      kind: kind,
      endedAt: endedAt,
      launchId: launchId as String?,
      startedAt: startedAt,
      detail: detail as String?,
    );
  }

  static DateTime? _tryParseTime(Object? value) {
    if (value is! num ||
        !value.isFinite ||
        value.abs() > _maxEpochMilliseconds) {
      return null;
    }
    return DateTime.fromMillisecondsSinceEpoch(value.toInt());
  }

  /// A JSON map with times in milliseconds since the epoch.
  Map<String, Object?> toJson() => {
        'kind': kind.id,
        'endedAt': endedAt.millisecondsSinceEpoch,
        if (launchId case final id?) 'launchId': id,
        if (startedAt case final time?)
          'startedAt': time.millisecondsSinceEpoch,
        if (detail case final text?) 'detail': text,
      };
}

/// Knows how earlier launches of the app ended.
abstract interface class LaunchEndSource {
  /// All known bad ends, newest first.
  Future<List<LaunchEnd>> load();

  /// The end of the launch before this one, only when it ended badly.
  Future<LaunchEnd?> lastLaunch();

  /// Forgets all known ends.
  Future<void> clear();
}

/// Has an ID for the current app launch.
abstract interface class LaunchIdentified {
  /// The ID stored with the logs of the current launch.
  ///
  /// It must be a ULID: 26 characters of uppercase Crockford base32. Any other
  /// value is ignored, so the end of the launch is reported without its logs.
  String get launchId;
}
