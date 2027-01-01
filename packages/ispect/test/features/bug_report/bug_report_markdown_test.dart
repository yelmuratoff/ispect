import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/bug_report/services/bug_report_markdown.dart';

void main() {
  final l10n = ISpectGeneratedLocalizationEn();
  final at = DateTime(2026, 3, 4, 12);

  SessionStep step(int number, {String? text}) => SessionStep(
    logId: '$number',
    time: at,
    kind: SessionStepKind.action,
    text: text ?? 'Step $number',
  );

  ISpectBugReport report({
    String whatHappened = 'It broke',
    String expected = '',
    List<SessionStep> steps = const [],
    List<String> activeChanges = const [],
    DateTime? from,
  }) => ISpectBugReport(
    whatHappened: whatHappened,
    expected: expected,
    createdAt: at,
    from: from,
    steps: steps,
    activeChanges: activeChanges,
  );

  String markdown(
    ISpectBugReport report, [
    Map<String, Object?> metadata = const {},
  ]) => bugReportMarkdown(report, metadata: metadata, l10n: l10n);

  group('bugReportMarkdown', () {
    test('writes every section in order', () {
      final text = markdown(
        report(
          expected: 'It works',
          steps: [step(1)],
          activeChanges: ['Theme: dark'],
          from: at.subtract(const Duration(minutes: 5)),
        ),
        {'appName': 'Shop', 'totalLogs': 3},
      );

      expect(
        text,
        '### What went wrong?\n\nIt broke\n\n'
        '### What did you expect?\n\nIt works\n\n'
        '### Steps\n\n1. 12:00:00 Step 1\n\n'
        '### When and where\n\n- App: Shop\n'
        '- 2026-03-04 11:55:00 – 2026-03-04 12:00:00\n\n'
        '### Changed with ISpect\n\n- Theme: dark',
      );
    });

    test('leaves out empty sections', () {
      expect(
        markdown(report()),
        '### What went wrong?\n\nIt broke\n\n'
        '### When and where\n\n- 2026-03-04 12:00:00',
      );
    });

    test('keeps the tester text and escapes what comes from the app', () {
      final text = markdown(
        report(
          whatHappened: '**bold** [link](x)',
          steps: [step(1, text: 'Opened *home*\n# title')],
          activeChanges: ['<b>|'],
        ),
        {'appName': '[x]_y_'},
      );

      expect(text, contains('**bold** [link](x)'));
      expect(text, contains(r'Opened \*home\* \# title'));
      expect(text, contains(r'- App: \[x\]\_y\_'));
      expect(text, contains(r'- \<b\>\|'));
    });

    test('lists the newest 30 steps and counts the earlier ones', () {
      final text = markdown(
        report(steps: [for (var i = 1; i <= 42; i++) step(i)]),
      );

      expect(text, contains('Earlier steps in the file: 12\n\n1. '));
      expect(text, contains('1. 12:00:00 Step 13\n'));
      expect(text, contains('30. 12:00:00 Step 42'));
      expect(text, isNot(contains('Step 12\n')));
    });

    test('has no line about earlier steps at 30', () {
      final text = markdown(
        report(steps: [for (var i = 1; i <= 30; i++) step(i)]),
      );

      expect(text, isNot(contains('Earlier steps')));
    });
  });
}
