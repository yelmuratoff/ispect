import 'dart:io';

import 'package:ispectify/ispectify.dart';
import 'package:ispectify_io/ispectify_io.dart';
import 'package:ispectify_io/src/client.dart';
import 'package:test/test.dart';

void main() {
  test(
    'omitted flag installs nothing and returns plain clients',
    () {
      final before = HttpOverrides.current;

      ISpectHttpOverrides.install();
      final client = ISpectHttpOverrides().createHttpClient(null);
      addTearDown(() => client.close(force: true));

      expect(HttpOverrides.current, same(before));
      expect(client, isNot(isA<ISpectIoClient>()));
    },
    skip: kISpectEnabled
        ? 'This regression test must run without ISPECT_ENABLED.'
        : false,
  );
}
