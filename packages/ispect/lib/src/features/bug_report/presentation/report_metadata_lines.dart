import 'package:ispect/ispect.dart';

/// The [fields] of an exported [ISpectMetadata] as lines a person can read.
///
/// Fields that ISpect does not know keep their own names.
List<String> reportMetadataLines(
  Map<String, Object?> fields,
  ISpectGeneratedLocalization l10n,
) {
  final rest = {...fields};
  String take(String key) => '${rest.remove(key) ?? ''}'.trim();
  String joined(Iterable<String> parts) =>
      parts.where((part) => part.isNotEmpty).join(' ');

  final name = take('appName');
  final version = take('appVersion');
  final build = take('buildNumber');
  final known = [
    (
      l10n.metadataApp,
      joined([name, version, if (build.isNotEmpty) '($build)']),
    ),
    (l10n.metadataEnvironment, take('environment')),
    (l10n.metadataDevice, take('device')),
    (l10n.metadataSystem, joined([take('os'), take('osVersion')])),
    (l10n.metadataLanguage, take('locale')),
  ];
  return [
    for (final (label, value) in known)
      if (value.isNotEmpty) '$label: $value',
    for (final MapEntry(:key, :value) in rest.entries) '$key: $value',
  ];
}
