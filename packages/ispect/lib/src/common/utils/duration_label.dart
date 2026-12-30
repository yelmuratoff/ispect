import 'package:intl/intl.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations.dart';

extension ISpectDurationLabel on ISpectGeneratedLocalization {
  /// [duration] in its two largest units, with tenths under ten seconds.
  ///
  /// Under a second it is in milliseconds, or in tenths of a second when
  /// [inSeconds] is set.
  String durationLabel(Duration duration, {bool inSeconds = false}) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes % Duration.minutesPerHour;
    final seconds = duration.inSeconds % Duration.secondsPerMinute;
    return switch (duration) {
      Duration(inHours: > 0) =>
        minutes == 0
            ? durationHours(hours)
            : durationHoursMinutes(hours, minutes),
      Duration(inMinutes: > 0) =>
        seconds == 0
            ? durationMinutes(minutes)
            : durationMinutesSeconds(minutes, seconds),
      Duration(inSeconds: 0) when !inSeconds => durationMilliseconds(
        duration.inMilliseconds,
      ),
      _ => durationSeconds(_secondsOf(duration)),
    };
  }

  String _secondsOf(Duration duration) {
    if (duration.inSeconds >= 10) return '${duration.inSeconds}';
    final locale = NumberFormat.localeExists(localeName) ? localeName : 'en';
    return NumberFormat(
      '0.#',
      locale,
    ).format(duration.inMilliseconds ~/ 100 / 10);
  }
}
