import 'package:flutter_test/flutter_test.dart';
import 'package:ispectify/ispectify.dart';

import 'support/fake_platform.dart';

void main() {
  test(
    'omitted flag calls no channel and knows no ends',
    () async {
      final platform = FakePlatform()..respond(pid: 1, exits: [anrExit]);
      final logger = platform.newLogger();
      final native = platform.nativeAt(anrTime);

      await native.start(logger);
      await native.clear();

      expect(await native.load(), isEmpty);
      expect(await native.lastLaunch(), isNull);
      expect(platform.calls, 0);
      expect(platform.journal.existsSync(), isFalse);
    },
    skip: kISpectEnabled
        ? 'This regression test must run without ISPECT_ENABLED.'
        : false,
  );
}
