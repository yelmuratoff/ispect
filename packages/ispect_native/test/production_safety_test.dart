import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispectify/ispectify.dart';

import 'support/fake_platform.dart';

void main() {
  for (final target in [TargetPlatform.android, TargetPlatform.iOS]) {
    test(
      'omitted flag calls no channel and knows no ends on ${target.name}',
      () async {
        debugDefaultTargetPlatformOverride = target;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final platform = FakePlatform()..respond(pid: 1, exits: [anrExit]);
        final logger = platform.newLogger();
        final native = platform.nativeAt(anrTime);

        await native.start(logger);
        await native.clear();

        expect(await native.load(), isEmpty);
        expect(await native.lastLaunch(), isNull);
        await native.setLogCapture(enabled: true);
        await native.setLogCapture(enabled: false);
        expect(await native.readSystemLog(), 0);
        expect(native.isCapturingLogs, isFalse);
        expect(native.canReadSystemLog, isFalse);
        expect(platform.logCalls, isEmpty);
        expect(platform.calls, 0);
        expect(platform.requestCalls, isEmpty);
        expect(platform.journal.existsSync(), isFalse);
      },
      skip: kISpectEnabled
          ? 'This regression test must run without ISPECT_ENABLED.'
          : false,
    );
  }
}
