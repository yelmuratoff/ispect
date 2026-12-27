import 'dart:math';

import 'package:ispectify/ispectify.dart';
import 'package:test/test.dart';

final class _ZeroRandom implements Random {
  @override
  int nextInt(int max) => 0;

  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0;
}

final _format = RegExp(r'^00-[0-9a-f]{32}-[0-9a-f]{16}-01$');

void main() {
  group('TraceContextPolicy', () {
    const policy = TraceContextPolicy(
      hosts: [
        'API.example.com',
        '*.internal.test',
        'localhost',
        '127.0.0.1',
        '::1',
        '127.example.com',
      ],
    );
    bool allows(String url) => policy.allows(Uri.parse(url));

    test('allows listed hosts over https', () {
      expect(allows('https://api.example.com/users'), isTrue);
      expect(allows('https://eu.internal.test'), isTrue);
    });

    test('rejects hosts that are not listed', () {
      expect(allows('https://other.example.com'), isFalse);
      expect(allows('https://internal.test'), isFalse);
      expect(allows('https://evil-internal.test'), isFalse);
      expect(allows('https://api.example.com.evil.test'), isFalse);
    });

    test('allows http for listed loopback hosts only', () {
      expect(allows('http://localhost:8080'), isTrue);
      expect(allows('http://127.0.0.1'), isTrue);
      expect(allows('http://[::1]:3000'), isTrue);
      expect(allows('http://api.example.com'), isFalse);
      expect(allows('http://127.example.com'), isFalse);
    });

    test('rejects other schemes', () {
      expect(allows('wss://api.example.com'), isFalse);
      expect(allows('ftp://api.example.com'), isFalse);
    });

    test('an empty list allows nothing', () {
      expect(
        const TraceContextPolicy().allows(Uri.parse('https://example.com')),
        isFalse,
      );
    });
  });

  group('generateTraceparent', () {
    test('has version 00, lowercase ids and the sampled flag', () {
      expect(generateTraceparent(), matches(_format));
      expect(generateTraceparent(Random(1)), matches(_format));
    });

    test('returns a new value on each call', () {
      expect(generateTraceparent(), isNot(generateTraceparent()));
    });

    test('never returns an all-zero id', () {
      final parts = generateTraceparent(_ZeroRandom()).split('-');

      expect(parts[1], '${'0' * 31}1');
      expect(parts[2], '${'0' * 15}1');
    });
  });
}
