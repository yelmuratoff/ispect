import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' show User, UserInfo;
import 'package:flutter_test/flutter_test.dart';
import 'package:integrations_example/firebase_auth.dart';
import 'package:ispect/ispect.dart';

const _uid = 'raw-user-id';
const _email = 'person@example.com';
const _token = 'raw-refresh-token';

class _Info extends Fake implements UserInfo {
  @override
  String get providerId => 'google.com';
}

class _User extends Fake implements User {
  _User(this.uid);

  @override
  final String uid;

  @override
  String? get email => _email;

  @override
  String? get refreshToken => _token;

  @override
  bool get isAnonymous => false;

  @override
  List<UserInfo> get providerData => [_Info()];
}

void main() {
  late ISpectLogger logger;
  late StreamController<User?> users;

  setUp(() {
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    users = StreamController<User?>(sync: true);
    ISpectAuthObserver(logger: logger).observe(users.stream);
  });

  tearDown(() async {
    await users.close();
    await logger.dispose();
  });

  test('logs sign in, user changes and sign out with the provider', () {
    users
      ..add(null)
      ..add(_User(_uid))
      ..add(_User(_uid))
      ..add(null);

    final entries = logger.history;
    expect(
      [for (final entry in entries) entry.additionalData?[TraceKeys.operation]],
      ['sign-in', 'user-change', 'sign-out'],
    );
    for (final entry in entries) {
      final text = '${entry.message} ${entry.additionalData}';
      expect(text, contains('google.com'));
      for (final secret in [_uid, _email, _token]) {
        expect(text, isNot(contains(secret)));
      }
    }
  });

  test('logs a stream error without its text', () {
    users.addError(StateError('failed for $_email'));

    final entry = logger.history.single;
    expect(entry.key, ISpectLogType.authError.key);
    expect('${entry.message} ${entry.additionalData}', isNot(contains(_email)));
  });
}
