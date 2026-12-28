import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:ispectify/ispectify.dart';
import 'package:test/test.dart';

const _key = ISpectNetworkRules.pinnedRulesKey;

final class _Storage extends ISpectStorage {
  _Storage({Object? saved, super.hidesValues})
      : super(id: 'pins', name: 'Pins', allowsChanges: true) {
    if (saved != null) values[_key] = saved;
  }

  final Map<String, Object> values = {};
  final List<String> writes = [];
  Future<Object?> Function()? onRead;
  Future<void> Function()? onWrite;
  int reads = 0;

  String get text => values[_key]! as String;

  List<Object?> get savedIds => [
        for (final rule in (jsonDecode(text) as Map)['rules'] as List)
          (rule as Map)['id'],
      ];

  @override
  Future<List<String>> keys() async => values.keys.toList();

  @override
  Future<Object?> read(String key) {
    reads++;
    return onRead?.call() ?? Future.value(values[key]);
  }

  @override
  Future<void> write(String key, Object value) async {
    await onWrite?.call();
    writes.add(value as String);
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

final class _ManualTimer implements Timer {
  _ManualTimer(this.duration, this._callback);

  final Duration duration;
  final void Function() _callback;

  @override
  bool isActive = true;

  @override
  int get tick => 0;

  @override
  void cancel() => isActive = false;

  void fire() {
    if (!isActive) return;
    isActive = false;
    _callback();
  }
}

NetworkRule _rule(
  String id, {
  NetworkRuleAction action = const NetworkFailAction(
    NetworkFailureKind.timeout,
  ),
  NetworkRuleMatch match = const NetworkRuleMatch(),
  String? name,
  bool enabled = true,
}) =>
    NetworkRule(
      id: id,
      name: name ?? id,
      match: match,
      action: action,
      enabled: enabled,
    );

Future<ISpectNetworkRules> _restored(_Storage storage) async {
  final rules = ISpectNetworkRules();
  await rules.restorePinned(storage);
  return rules;
}

Future<void> _pin(ISpectNetworkRules rules, NetworkRule rule) async {
  rules.put(rule);
  expect(await rules.setPinned(rule.id, pinned: true), isTrue);
}

void main() {
  test('every action and match field survives a restart', () async {
    final storage = _Storage();
    final rules = await _restored(storage);
    final pinned = [
      _rule(
        'delay',
        action: const NetworkDelayAction(Duration(milliseconds: 1500)),
        match: const NetworkRuleMatch(
          method: 'POST',
          host: '*.example.com',
          pathPattern: '/users/*',
          graphqlOperation: 'GetUser',
          maxCalls: 3,
        ),
      ),
      _rule(
        'no-connection',
        action: const NetworkFailAction(NetworkFailureKind.noConnection),
      ),
      _rule('timeout', enabled: false),
      _rule(
        'respond',
        action: const NetworkRespondAction(
          statusCode: 503,
          headers: {'content-type': 'application/json'},
          body: {
            'items': [1, 2.5, true, null, 'text'],
          },
          delay: Duration(seconds: 1),
        ),
      ),
      _rule('text', action: const NetworkRespondAction(body: 'plain')),
      _rule('empty', action: const NetworkRespondAction()),
      _rule(
        'pause',
        action: const NetworkPauseAction(timeout: Duration(seconds: 7)),
      ),
    ];
    for (final rule in pinned) {
      await _pin(rules, rule);
    }

    final next = await _restored(storage);

    expect(next.rules, pinned);
    expect(next.canPin, isTrue);
    expect(pinned.every((rule) => next.isPinned(rule.id)), isTrue);
  });

  test('saves a versioned text of pinned rules without call counts', () async {
    final storage = _Storage();
    final rules = await _restored(storage)
      ..put(_rule('loose'));
    await _pin(rules, _rule('kept'));
    rules.take(
      NetworkRuleRequest(method: 'GET', uri: Uri.parse('https://a.dev')),
    );

    expect((jsonDecode(storage.text) as Map)['version'], 1);
    expect(storage.savedIds, ['kept']);
    expect((await _restored(storage)).callsOf('kept'), 0);
  });

  test('a storage that hides values is never read or written', () async {
    final storage = _Storage(hidesValues: true);
    final rules = await _restored(storage)
      ..put(_rule('a'));

    expect(rules.canPin, isFalse);
    expect(await rules.setPinned('a', pinned: true), isFalse);
    expect(storage.reads, 0);
    expect(storage.writes, isEmpty);
  });

  test('pinning is off before the storage is read', () async {
    final rules = ISpectNetworkRules()..put(_rule('a'));

    expect(rules.canPin, isFalse);
    expect(await rules.setPinned('a', pinned: true), isFalse);
  });

  test('gives up on a slow read after two seconds', () async {
    final storage = _Storage();
    final read = Completer<Object?>();
    storage.onRead = () => read.future;
    final rules = ISpectNetworkRules();
    final timers = <_ManualTimer>[];
    var done = false;

    final restore = runZoned(
      () => rules.restorePinned(storage).then((_) => done = true),
      zoneSpecification: ZoneSpecification(
        createTimer: (self, parent, zone, duration, callback) {
          final timer = _ManualTimer(duration, callback);
          timers.add(timer);
          return timer;
        },
      ),
    );
    expect(timers.single.duration, const Duration(seconds: 2));
    expect(done, isFalse);
    timers.single.fire();
    await restore;
    read.complete(null);

    expect(rules.canPin, isFalse);
    rules.put(_rule('a'));
    expect(await rules.setPinned('a', pinned: true), isFalse);
    expect(storage.writes, isEmpty);
  });

  test('a failing read leaves the saved rules alone', () async {
    final storage = _Storage(saved: 'saved')
      ..onRead = () => throw StateError('broken');

    final rules = await _restored(storage)
      ..put(_rule('a'));

    expect(rules.canPin, isFalse);
    expect(await rules.setPinned('a', pinned: true), isFalse);
    rules.reset();
    await pumpEventQueue();
    expect(storage.text, 'saved');
  });

  for (final MapEntry(key: name, value: saved) in <String, Object>{
    'broken text': '{',
    'a newer version': '{"version":2,"rules":[]}',
    'an oversized text': '{"version":1,"rules":[]}${' ' * 256 * 1024}',
    'a value that is not text': 42,
    'another shape': '[]',
  }.entries) {
    test('restores nothing from $name and can pin again', () async {
      final storage = _Storage(saved: saved);

      final rules = await _restored(storage);

      expect(rules.rules, isEmpty);
      expect(rules.canPin, isTrue);
      await _pin(rules, _rule('a'));
      expect(storage.savedIds, ['a']);
    });
  }

  test('skips a broken rule and restores the others', () async {
    final storage = _Storage();
    final rules = await _restored(storage);
    await _pin(rules, _rule('first'));
    await _pin(rules, _rule('second'));
    final saved = jsonDecode(storage.text) as Map<String, dynamic>;
    (saved['rules'] as List).insert(1, {
      'id': 'broken',
      'name': 'broken',
      'enabled': true,
      'match': <String, Object?>{},
      'action': {'type': 'unknown'},
    });
    storage.values[_key] = jsonEncode(saved);

    final next = await _restored(storage);

    expect(next.rules.map((rule) => rule.id), ['first', 'second']);
  });

  test('a rule the app added first wins', () async {
    final storage = _Storage();
    await _pin(await _restored(storage), _rule('a', name: 'saved'));
    final rules = ISpectNetworkRules()..put(_rule('a', name: 'app'));

    await rules.restorePinned(storage);

    expect(rules.rules.single.name, 'app');
    expect(rules.isPinned('a'), isTrue);
  });

  test('a restored offline rule is active at once', () async {
    final storage = _Storage();
    await _pin(await _restored(storage), const NetworkRule.offline());

    final rules = await _restored(storage);

    expect(rules.isActive, isTrue);
  });

  test('changing and switching a pinned rule saves it', () async {
    final storage = _Storage();
    final rules = await _restored(storage);
    await _pin(rules, _rule('a'));

    rules.put(_rule('a', name: 'renamed'));
    await pumpEventQueue();
    expect((await _restored(storage)).rules.single.name, 'renamed');

    rules.setEnabled('a', enabled: false);
    await pumpEventQueue();
    expect((await _restored(storage)).rules.single.enabled, isFalse);

    rules.setEnabled('a', enabled: true);
    await pumpEventQueue();
    expect((await _restored(storage)).rules.single.enabled, isTrue);
  });

  test('unpinning, removing and resetting forget the rules', () async {
    final storage = _Storage();
    final rules = await _restored(storage);
    for (final id in ['a', 'b', 'c']) {
      await _pin(rules, _rule(id));
    }

    expect(await rules.setPinned('a', pinned: false), isTrue);
    expect(storage.savedIds, ['b', 'c']);
    expect(rules.rules, hasLength(3));

    rules.remove('b');
    await pumpEventQueue();
    expect(storage.savedIds, ['c']);
    expect(rules.isPinned('b'), isFalse);

    rules.reset();
    await pumpEventQueue();
    expect(storage.savedIds, isEmpty);
    expect(rules.isPinned('c'), isFalse);
  });

  test('ten quick changes are written one by one and the last wins', () async {
    final storage = _Storage();
    var running = 0;
    var overlapped = false;
    storage.onWrite = () async {
      overlapped = overlapped || running > 0;
      running++;
      await pumpEventQueue(times: 3);
      running--;
    };
    final rules = await _restored(storage)
      ..put(_rule('a'));

    final pinned = rules.setPinned('a', pinned: true);
    for (var i = 0; i < 10; i++) {
      rules.put(_rule('a', name: 'name $i'));
      await pumpEventQueue(times: 1);
    }

    expect(await pinned, isTrue);
    await pumpEventQueue(times: 100);
    expect(overlapped, isFalse);
    expect((await _restored(storage)).rules.single.name, 'name 9');
  });

  test('a failed write is reported and is not pinned later', () async {
    final storage = _Storage();
    final rules = await _restored(storage)
      ..put(_rule('a'));
    storage.onWrite = () => throw StateError('full');

    expect(await rules.setPinned('a', pinned: true), isFalse);
    expect(rules.isPinned('a'), isFalse);

    storage.onWrite = null;
    await _pin(rules, _rule('b'));
    expect(storage.savedIds, ['b']);
  });

  test('a failed unpin keeps the rule pinned', () async {
    final storage = _Storage();
    final rules = await _restored(storage);
    await _pin(rules, _rule('a'));
    storage.onWrite = () => throw StateError('full');

    expect(await rules.setPinned('a', pinned: false), isFalse);
    expect(rules.isPinned('a'), isTrue);
  });

  test('an oversized rule is not saved', () async {
    final storage = _Storage();
    final rules = await _restored(storage);
    await _pin(rules, _rule('small'));
    rules.put(
      _rule('big', action: NetworkRespondAction(body: 'я' * 140 * 1024)),
    );

    expect(await rules.setPinned('big', pinned: true), isFalse);
    expect(rules.isPinned('big'), isFalse);
    expect(storage.savedIds, ['small']);
  });

  for (final MapEntry(key: name, value: change)
      in <String, (void Function(ISpectNetworkRules), List<String>)>{
    'removing': ((rules) => rules.remove('a'), []),
    'changing': ((rules) => rules.put(_rule('a', name: 'new')), ['new']),
  }.entries) {
    test('$name a pinned rule survives a failed pin queued after it', () async {
      final storage = _Storage();
      final rules = await _restored(storage);
      await _pin(rules, _rule('a'));
      rules.put(
        _rule('big', action: NetworkRespondAction(body: 'x' * 256 * 1024)),
      );
      final (apply, saved) = change;

      apply(rules);
      expect(await rules.setPinned('big', pinned: true), isFalse);

      final next = await _restored(storage);
      expect(next.rules.map((rule) => rule.name), saved);
    });
  }

  test('a failed pin does not fail the one queued before it', () async {
    final storage = _Storage();
    final rules = await _restored(storage)
      ..put(_rule('small'))
      ..put(
        _rule('big', action: NetworkRespondAction(body: 'x' * 256 * 1024)),
      );

    final small = rules.setPinned('small', pinned: true);
    final big = rules.setPinned('big', pinned: true);

    expect(await small, isTrue);
    expect(await big, isFalse);
    expect(storage.savedIds, ['small']);
  });

  test('resetting cancels a pin that is still queued', () async {
    final storage = _Storage();
    final rules = await _restored(storage)
      ..put(_rule('a'));

    final pinned = rules.setPinned('a', pinned: true);
    rules.reset();
    await pinned;
    rules.put(_rule('a'));
    await pumpEventQueue();

    expect(rules.isPinned('a'), isFalse);
    expect(storage.savedIds, isEmpty);
  });

  test('only null, text and JSON bodies are pinnable', () async {
    final cycle = <Object?>[];
    cycle.add(cycle);
    bool pinnable(Object? body) => ISpectNetworkRules.isPinnable(
          _rule('a', action: NetworkRespondAction(body: body)),
        );

    for (final body in <Object?>[
      null,
      'text',
      1,
      false,
      <Object?>[1],
      {
        'a': [1],
      },
      {'a': null},
    ]) {
      expect(pinnable(body), isTrue, reason: '$body');
    }
    for (final body in <Object?>[
      Uint8List(1),
      <int>[1],
      'hi'.codeUnits,
      DateTime(2026),
      double.nan,
      {1: 'a'},
      {'set': <int>{}},
      cycle,
    ]) {
      expect(pinnable(body), isFalse);
    }

    final rules = await _restored(_Storage())
      ..put(_rule('a', action: NetworkRespondAction(body: Uint8List(1))));
    expect(await rules.setPinned('a', pinned: true), isFalse);
    expect(await rules.setPinned('missing', pinned: true), isFalse);
  });
}
