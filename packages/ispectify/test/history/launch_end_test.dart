import 'package:ispectify/ispectify.dart';
import 'package:test/test.dart';

const _launchId = '01JAAAAAAAAAAAAAAAAAAAAAAA';

void main() {
  group('LaunchEnd', () {
    final endedAt = DateTime(2026, 3, 2, 10, 30, 0, 250);
    final startedAt = DateTime(2026, 3, 2, 9);

    test('survives a JSON round trip with every field', () {
      final end = LaunchEnd(
        kind: LaunchEndKind.nativeCrash,
        endedAt: endedAt,
        launchId: _launchId,
        startedAt: startedAt,
        detail: 'signal 11',
      );

      final json = end.toJson();
      final parsed = LaunchEnd.tryParse(json)!;

      expect(json, {
        'kind': 'native-crash',
        'endedAt': endedAt.millisecondsSinceEpoch,
        'launchId': _launchId,
        'startedAt': startedAt.millisecondsSinceEpoch,
        'detail': 'signal 11',
      });
      expect(parsed.kind, LaunchEndKind.nativeCrash);
      expect(parsed.endedAt, endedAt);
      expect(parsed.launchId, _launchId);
      expect(parsed.startedAt, startedAt);
      expect(parsed.detail, 'signal 11');
    });

    test('survives a JSON round trip without the optional fields', () {
      for (final kind in LaunchEndKind.values) {
        final json = LaunchEnd(kind: kind, endedAt: endedAt).toJson();
        final parsed = LaunchEnd.tryParse(json)!;

        expect(json.keys, ['kind', 'endedAt']);
        expect(parsed.kind, kind);
        expect(parsed.endedAt, endedAt);
        expect(parsed.launchId, isNull);
        expect(parsed.startedAt, isNull);
        expect(parsed.detail, isNull);
      }
    });

    test('rejects values that are not a launch end', () {
      final time = endedAt.millisecondsSinceEpoch;
      final invalid = <Object?>[
        null,
        'crash',
        <Object?>[],
        {'endedAt': time},
        {'kind': 'exit', 'endedAt': time},
        {'kind': 'crash'},
        {'kind': 'crash', 'endedAt': '$time'},
        {'kind': 'crash', 'endedAt': double.nan},
        {'kind': 'crash', 'endedAt': 1e300},
        {'kind': 'crash', 'endedAt': time, 'startedAt': 'today'},
        {'kind': 'crash', 'endedAt': time, 'launchId': 'Bearer x'},
        {'kind': 'crash', 'endedAt': time, 'launchId': 7},
        {'kind': 'crash', 'endedAt': time, 'detail': 7},
      ];

      for (final json in invalid) {
        expect(LaunchEnd.tryParse(json), isNull, reason: '$json');
      }
    });
  });
}
