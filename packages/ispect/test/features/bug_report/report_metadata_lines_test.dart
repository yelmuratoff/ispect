import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/bug_report/presentation/report_metadata_lines.dart';

void main() {
  final l10n = ISpectGeneratedLocalizationEn();

  test('joins the fields that belong together under readable names', () {
    expect(
      reportMetadataLines({
        'appName': 'Shop',
        'appVersion': '2.1.0',
        'buildNumber': '45',
        'environment': 'staging',
        'device': 'Pixel 9',
        'os': 'Android',
        'osVersion': '16',
        'locale': 'kk',
      }, l10n),
      [
        'App: Shop 2.1.0 (45)',
        'Environment: staging',
        'Device: Pixel 9',
        'System: Android 16',
        'Language: kk',
      ],
    );
  });

  test('skips empty fields and keeps the names of unknown ones', () {
    expect(
      reportMetadataLines({
        'appName': ' ',
        'osVersion': '16',
        'branch': 'main',
      }, l10n),
      ['System: 16', 'branch: main'],
    );
  });
}
