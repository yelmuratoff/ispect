import 'dart:convert';

import 'package:ispect/src/common/models/ispect_replay_frame.dart';
import 'package:ispect/src/common/models/ispect_report_field.dart';
import 'package:ispect/src/common/models/ispect_report_image.dart';
import 'package:ispect/src/common/services/logs_json_service.dart';
import 'package:ispect/src/common/utils/resource_limits.dart';
import 'package:ispectify/ispectify.dart';
import 'package:meta/meta.dart';

/// What a person says went wrong, stored in the `report` block of a session.
@immutable
final class ISpectBugReport {
  const ISpectBugReport({
    required this.whatHappened,
    required this.expected,
    required this.createdAt,
    this.from,
    this.until,
    this.steps = const [],
    this.screenshot,
    this.frames = const [],
    this.activeChanges = const [],
    this.about,
    this.errorCode,
    this.fields = const [],
  });

  /// The session JSON field that holds the report.
  static const exportKey = 'report';

  /// The most replay frames the block stores.
  @internal
  static const maxFrames = 300;

  /// The most active changes the block stores.
  @internal
  static const maxActiveChanges = 50;

  /// The most values of custom fields the block stores.
  @internal
  static const maxFields = 20;

  /// The longest active change or value of a custom field.
  @internal
  static const maxLineLength = 200;

  static final _errorCode = RegExp(r'^[0-9a-f]{8}$');
  static const _version = 1;
  static const _maxTextLength = 4000;
  static const _maxSteps = 200;

  final String whatHappened;
  final String expected;
  final DateTime createdAt;

  /// The start of the reported time window, or null for the whole session.
  final DateTime? from;

  /// The end of the period when it is not [createdAt], as in a report about an
  /// earlier launch.
  final DateTime? until;

  /// The steps of the window, oldest first.
  final List<SessionStep> steps;

  /// The picture of the screen, or null when none was added.
  final ISpectReportImage? screenshot;

  /// The replay, oldest first.
  final List<ISpectReplayFrame> frames;

  /// What ISpect had changed in the app when the report was started.
  final List<String> activeChanges;

  /// The failed step the report is about, or null.
  final SessionStep? about;

  /// A code that is the same in reports about the same failure as [about], so
  /// that repeats can be found in a tracker.
  final String? errorCode;

  /// What the tester entered in the fields of the app.
  final List<ISpectReportFieldValue> fields;

  /// Texts are cut at 4,000 characters, [steps] to the newest 200 and [frames]
  /// to the newest 300. [activeChanges] keeps the first 50 and [fields] the
  /// first 20, each cut at 200 characters.
  Map<String, Object?> toJson() => {
    ...toTextJson(),
    if (screenshot case final image?) 'screenshot': screenshotJson(image),
    if (frames.isNotEmpty)
      'frames': [
        for (final frame in _newest(frames, maxFrames)) frameJson(frame),
      ],
  };

  /// [toJson] without the pictures.
  @internal
  Map<String, Object?> toTextJson() => {
    'version': _version,
    'createdAt': createdAt.toIso8601String(),
    'from': from?.toIso8601String(),
    if (until case final until?) 'until': until.toIso8601String(),
    'whatHappened': cutText(whatHappened),
    'expected': cutText(expected),
    if (about case final about?) 'about': about.toJson(),
    if (errorCode case final code?) 'errorCode': code,
    if (fields.isNotEmpty)
      'fields': [
        for (final field in fields.take(maxFields))
          {
            'id': cutLine(field.id),
            'label': cutLine(field.label),
            'value': cutLine(field.value),
          },
      ],
    if (activeChanges.isNotEmpty)
      'activeChanges': [
        for (final change in activeChanges.take(maxActiveChanges))
          cutLine(change),
      ],
    'steps': [for (final step in _newest(steps, _maxSteps)) step.toJson()],
  };

  @internal
  static Map<String, Object?> screenshotJson(ISpectReportImage image) => {
    'png': base64Encode(image.png),
  };

  @internal
  static Map<String, Object?> frameJson(ISpectReplayFrame frame) => {
    'time': frame.time.toIso8601String(),
    ...screenshotJson(frame.image),
  };

  /// Reads the output of [toJson]. Returns null for anything else, including a
  /// newer version of the block. Steps and pictures that cannot be read are
  /// left out.
  static ISpectBugReport? tryParse(Object? json) => read(
    json,
    maxImageLength: LogsJsonService.maxReportImageBytes(
      ISpectResourceLimits.current,
    ),
  ).report;

  /// [tryParse] that also counts the pictures it left out. A picture whose
  /// encoded text is longer than [maxImageLength] is not decoded.
  @internal
  static ({ISpectBugReport? report, int skippedImages}) read(
    Object? json, {
    required int maxImageLength,
  }) {
    const unreadable = (report: null, skippedImages: 0);
    if (json is! Map || json['version'] != _version) return unreadable;
    final createdAt = json['createdAt'];
    final from = json['from'];
    final whatHappened = json['whatHappened'];
    final expected = json['expected'];
    final steps = json['steps'];
    if (createdAt is! String ||
        from is! String? ||
        whatHappened is! String ||
        expected is! String ||
        steps is! List) {
      return unreadable;
    }
    final parsedCreatedAt = DateTime.tryParse(createdAt);
    final parsedFrom = from == null ? null : DateTime.tryParse(from);
    if (parsedCreatedAt == null || (from != null && parsedFrom == null)) {
      return unreadable;
    }

    var skippedImages = 0;
    final rawScreenshot = json['screenshot'];
    final screenshot = _parseImage(rawScreenshot, maxImageLength);
    if (rawScreenshot != null && screenshot == null) skippedImages++;

    final rawFrames = json['frames'];
    final frames = <ISpectReplayFrame>[];
    if (rawFrames is List) {
      final excess = rawFrames.length > maxFrames
          ? rawFrames.length - maxFrames
          : 0;
      skippedImages += excess;
      for (var index = excess; index < rawFrames.length; index++) {
        final frame = _parseFrame(rawFrames[index], maxImageLength);
        if (frame == null) {
          skippedImages++;
        } else {
          frames.add(frame);
        }
      }
    } else if (rawFrames != null) {
      skippedImages++;
    }

    final rawChanges = json['activeChanges'];
    final rawFields = json['fields'];
    final until = json['until'];
    final errorCode = json['errorCode'];

    return (
      report: ISpectBugReport(
        whatHappened: cutText(whatHappened),
        expected: cutText(expected),
        createdAt: parsedCreatedAt,
        from: parsedFrom,
        until: until is String ? DateTime.tryParse(until) : null,
        steps: List.unmodifiable(
          _newest([
            for (final step in steps)
              if (SessionStep.tryParse(step) case final parsed?) parsed,
          ], _maxSteps),
        ),
        about: SessionStep.tryParse(json['about']),
        errorCode: errorCode is String && _errorCode.hasMatch(errorCode)
            ? errorCode
            : null,
        fields: rawFields is List
            ? List.unmodifiable([
                for (final field in rawFields.take(maxFields))
                  if (_parseField(field) case final parsed?) parsed,
              ])
            : const [],
        screenshot: screenshot,
        frames: List.unmodifiable(frames),
        activeChanges: rawChanges is List
            ? List.unmodifiable(
                rawChanges
                    .whereType<String>()
                    .take(maxActiveChanges)
                    .map(cutLine),
              )
            : const [],
      ),
      skippedImages: skippedImages,
    );
  }

  /// Cuts a report text to the length the block stores.
  @internal
  static String cutText(String text) => _cut(text, _maxTextLength);

  /// Cuts an active change or a custom field to the length the block stores.
  @internal
  static String cutLine(String line) => _cut(line, maxLineLength);

  static String _cut(String text, int length) => text.length <= length
      ? text
      : String.fromCharCodes(text.runes.take(length));

  static ISpectReportFieldValue? _parseField(Object? json) => switch (json) {
    {
      'id': final String id,
      'label': final String label,
      'value': final String value,
    } =>
      ISpectReportFieldValue(
        id: cutLine(id),
        label: cutLine(label),
        value: cutLine(value),
      ),
    _ => null,
  };

  static ISpectReplayFrame? _parseFrame(Object? json, int maxImageLength) {
    if (json is! Map) return null;
    final time = json['time'];
    if (time is! String) return null;
    final parsedTime = DateTime.tryParse(time);
    if (parsedTime == null) return null;
    final image = _parseImage(json, maxImageLength);
    return image == null
        ? null
        : ISpectReplayFrame(time: parsedTime, image: image);
  }

  static ISpectReportImage? _parseImage(Object? json, int maxImageLength) {
    if (json is! Map) return null;
    final png = json['png'];
    if (png is! String || png.length > maxImageLength) return null;
    try {
      return ISpectReportImage.tryParse(base64Decode(png));
    } on FormatException {
      return null;
    }
  }

  static List<T> _newest<T>(List<T> items, int count) =>
      items.length <= count ? items : items.sublist(items.length - count);
}
