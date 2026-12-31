import 'package:ispectify/ispectify.dart';
import 'package:test/test.dart';

const _fail = NetworkFailAction(NetworkFailureKind.timeout);

NetworkRule _rule(
  String id, {
  NetworkRuleMatch match = const NetworkRuleMatch(),
  NetworkRuleAction action = _fail,
  bool enabled = true,
}) =>
    NetworkRule(
      id: id,
      name: 'Rule $id',
      match: match,
      action: action,
      enabled: enabled,
    );

NetworkRuleRequest _request({
  String method = 'GET',
  String url = 'https://api.example.com/users/1',
  Object? Function()? readBody,
}) =>
    NetworkRuleRequest(
      method: method,
      uri: Uri.parse(url),
      readBody: readBody,
    );

void main() {
  late ISpectNetworkRules rules;

  setUp(() => rules = ISpectNetworkRules());

  List<String> ids() => [for (final rule in rules.rules) rule.id];

  String? takenBy(NetworkRuleRequest request) => rules.take(request)?.rule.id;

  group('pause', () {
    Future<PausedRequestDecision> hold({
      Duration timeout = const Duration(seconds: 30),
      Future<void>? cancelled,
    }) {
      rules.put(_rule('p', action: NetworkPauseAction(timeout: timeout)));
      return rules.pause(
        rules.take(_request())!,
        NetworkReplayRequest(
          method: 'GET',
          uri: Uri.parse('https://api.example.com/users/1'),
        ),
        cancelled: cancelled,
      );
    }

    final releases = <String, void Function(ISpectNetworkRules)>{
      'releaseAll': (rules) => rules.releaseAll(),
      'reset': (rules) => rules.reset(),
      'setEnabled false': (rules) => rules.setEnabled('p', enabled: false),
      'remove': (rules) => rules.remove('p'),
    };
    for (final MapEntry(:key, :value) in releases.entries) {
      test('$key lets the request continue unchanged', () async {
        final decision = hold();
        expect(rules.paused, hasLength(1));

        value(rules);

        expect(
          await decision,
          isA<ContinuePausedRequest>()
              .having((d) => d.edited, 'edited', isNull),
        );
        expect(rules.paused, isEmpty);
      });
    }

    test('the timeout lets the request continue', () async {
      final decision = hold(timeout: const Duration(milliseconds: 5));

      expect(await decision, isA<ContinuePausedRequest>());
      expect(rules.paused, isEmpty);
    });

    test('cancelling removes the request', () async {
      final decision = hold(cancelled: Future<void>.value());

      await decision;

      expect(rules.paused, isEmpty);
    });

    test('only the first decision counts', () async {
      final decision = hold();

      rules.paused.single
        ..complete(const FailPausedRequest(NetworkFailureKind.timeout))
        ..complete(const ContinuePausedRequest());

      expect(await decision, isA<FailPausedRequest>());
    });
  });

  group('put', () {
    test('replaces a rule with the same id in place', () {
      rules
        ..put(_rule('a'))
        ..put(_rule('b'))
        ..put(_rule('a', enabled: false));

      expect(ids(), ['a', 'b']);
      expect(rules.rules.first.enabled, isFalse);
    });

    test('adds presets at the front with offline first', () {
      rules
        ..put(_rule('a'))
        ..put(const NetworkRule.offline())
        ..put(NetworkRule.slowNetwork())
        ..put(_rule('b'));

      expect(ids(), ['offline', 'slow-network', 'a', 'b']);
    });

    test('puts a new rule at the given index within the list', () {
      rules
        ..put(_rule('a'))
        ..put(_rule('c'))
        ..put(_rule('b'), index: 1)
        ..put(_rule('d'), index: 99);

      expect(ids(), ['a', 'b', 'c', 'd']);
    });

    test('keeps the count of an unchanged rule', () {
      rules
        ..put(_rule('a'))
        ..take(_request())
        ..put(_rule('a'));

      expect(rules.callsOf('a'), 1);
    });

    test('restarts the count of a changed rule', () {
      const once = NetworkRuleMatch(maxCalls: 1);
      rules
        ..put(_rule('a', match: once))
        ..take(_request())
        ..put(
          _rule(
            'a',
            match: once,
            action: const NetworkDelayAction(Duration(seconds: 1)),
          ),
        );

      expect(rules.callsOf('a'), 0);
      expect(takenBy(_request()), 'a');
    });
  });

  test('exposes an unmodifiable rule list', () {
    expect(() => rules.rules.add(_rule('a')), throwsUnsupportedError);
  });

  test('is active only while a rule is enabled', () {
    expect(rules.isActive, isFalse);
    rules.put(_rule('a', enabled: false));
    expect(rules.isActive, isFalse);
    expect(rules.take(_request()), isNull);
    rules.setEnabled('a', enabled: true);
    expect(rules.isActive, isTrue);
  });

  test('uses the first enabled match', () {
    rules
      ..put(_rule('a', enabled: false))
      ..put(_rule('b'))
      ..put(_rule('c'));

    expect(takenBy(_request()), 'b');
    expect(rules.callsOf('b'), 1);
    expect(rules.callsOf('c'), 0);
  });

  group('maxCalls', () {
    test('stops matching once used up and falls through', () {
      rules
        ..put(_rule('a', match: const NetworkRuleMatch(maxCalls: 1)))
        ..put(_rule('b'));

      expect(takenBy(_request()), 'a');
      expect(takenBy(_request()), 'b');
      expect(rules.callsOf('a'), 1);
    });

    test('is shared by concurrent callers', () async {
      rules.put(_rule('a', match: const NetworkRuleMatch(maxCalls: 1)));

      final hits = await Future.wait([
        Future(() => rules.take(_request())),
        Future(() => rules.take(_request())),
      ]);

      expect(hits.nonNulls, hasLength(1));
    });

    test('restarts when the rule is enabled', () {
      rules
        ..put(_rule('a', match: const NetworkRuleMatch(maxCalls: 1)))
        ..take(_request())
        ..setEnabled('a', enabled: true);

      expect(takenBy(_request()), 'a');
    });
  });

  test('remove and reset drop rules and counts', () {
    rules
      ..put(_rule('a'))
      ..take(_request())
      ..remove('a');
    expect(rules.rules, isEmpty);
    expect(rules.callsOf('a'), 0);

    rules
      ..put(_rule('b'))
      ..take(_request())
      ..reset();
    expect(rules.rules, isEmpty);
    expect(rules.callsOf('b'), 0);
  });

  test('broadcasts changes', () async {
    var first = 0;
    var second = 0;
    rules.changes.listen((_) => first++);
    rules.changes.listen((_) => second++);

    rules
      ..put(_rule('a'))
      ..reset();
    await pumpEventQueue();

    expect(first, 2);
    expect(second, 2);
  });

  test('lists each attached client once', () {
    rules
      ..attach('dio')
      ..attach('http')
      ..attach('dio');

    expect(rules.clients, ['dio', 'http']);
  });

  group('match', () {
    void put(NetworkRuleMatch match) => rules.put(_rule('a', match: match));

    test('ignores the case of method and host', () {
      put(const NetworkRuleMatch(method: 'get', host: 'API.Example.com'));

      expect(takenBy(_request()), 'a');
      expect(takenBy(_request(method: 'POST')), isNull);
      expect(takenBy(_request(url: 'https://example.com')), isNull);
    });

    test('limits a wildcard host to subdomains', () {
      put(const NetworkRuleMatch(host: '*.example.com'));

      expect(takenBy(_request(url: 'https://api.example.com')), 'a');
      expect(takenBy(_request(url: 'https://a.b.Example.com')), 'a');
      expect(takenBy(_request(url: 'https://example.com')), isNull);
      expect(takenBy(_request(url: 'https://evil-example.com')), isNull);
    });

    test('compares the path pattern', () {
      put(const NetworkRuleMatch(pathPattern: '/users/{id}'));

      expect(takenBy(_request()), 'a');
      expect(takenBy(_request(url: 'https://a.com/users')), isNull);
    });

    test('compares the GraphQL operation name', () {
      put(const NetworkRuleMatch(graphqlOperation: 'GetUser'));

      expect(
        takenBy(_request(readBody: () => {'operationName': 'GetUser'})),
        'a',
      );
      expect(
        takenBy(_request(readBody: () => 'not graphql')),
        isNull,
      );
      expect(takenBy(_request()), isNull);
    });

    test('reads the body once for several GraphQL rules', () {
      var reads = 0;
      rules
        ..put(
          _rule('a', match: const NetworkRuleMatch(graphqlOperation: 'A')),
        )
        ..put(
          _rule('b', match: const NetworkRuleMatch(graphqlOperation: 'B')),
        );

      final hit = takenBy(
        _request(
          readBody: () {
            reads++;
            return {'operationName': 'B'};
          },
        ),
      );

      expect(hit, 'b');
      expect(reads, 1);
    });

    test('does not read the body unless an enabled rule needs it', () {
      var reads = 0;
      Object? read() {
        reads++;
        return null;
      }

      rules
        ..take(_request(readBody: read))
        ..put(
          _rule(
            'a',
            match: const NetworkRuleMatch(graphqlOperation: 'A'),
            enabled: false,
          ),
        )
        ..put(
          _rule(
            'b',
            match: const NetworkRuleMatch(
              method: 'POST',
              graphqlOperation: 'B',
            ),
          ),
        )
        ..put(_rule('c'))
        ..take(_request(readBody: read));

      expect(reads, 0);
    });

    test('returns null when matching throws', () {
      rules
        ..put(
          _rule('a', match: const NetworkRuleMatch(graphqlOperation: 'A')),
        )
        ..put(_rule('b'));

      final hit = rules.take(
        _request(readBody: () => throw StateError('unreadable')),
      );

      expect(hit, isNull);
      expect(rules.callsOf('b'), 0);
    });
  });

  test('describes a hit for log metadata', () {
    const actions = <String, NetworkRuleAction>{
      'delay': NetworkDelayAction(Duration(seconds: 1)),
      'fail': _fail,
      'respond': NetworkRespondAction(),
    };

    for (final MapEntry(key: name, value: action) in actions.entries) {
      rules
        ..reset()
        ..put(_rule('a', action: action));

      expect(rules.take(_request())?.toMeta(), {
        'id': 'a',
        'name': 'Rule a',
        'action': name,
      });
    }
  });

  test('builds the presets', () {
    const offline = NetworkRule.offline();
    final slow = NetworkRule.slowNetwork();

    expect(offline.id, 'offline');
    expect(
      offline.action,
      const NetworkFailAction(NetworkFailureKind.noConnection),
    );
    expect(slow.id, 'slow-network');
    expect(slow.action, const NetworkDelayAction(Duration(seconds: 2)));
  });
}
