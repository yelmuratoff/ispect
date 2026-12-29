import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';

void main() {
  final rules = ISpectNetworkRules.shared;
  const offline = NetworkRule.offline();

  setUp(() {
    ISpect.initialize(
      ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false)),
      force: true,
    );
  });

  tearDown(() async {
    rules.reset();
    await pumpEventQueue();
    await ISpect.dispose();
  });

  test('dispose keeps the pinned rules in the storage', () async {
    final storage = _Storage();
    await rules.restorePinned(storage);
    rules.put(offline);
    expect(await rules.setPinned(offline.id, pinned: true), isTrue);

    await ISpect.dispose();
    await pumpEventQueue();

    expect(storage.savedIds, [offline.id]);
    expect(rules.rules, isEmpty);
    expect(rules.canPin, isFalse);

    await rules.restorePinned(storage);

    expect(rules.rules.single.id, offline.id);
    expect(rules.rules.single.enabled, isTrue);
    expect(rules.isPinned(offline.id), isTrue);
  });

  test('a pin write pending during dispose saves the pinned rules', () async {
    final storage = _Storage();
    await rules.restorePinned(storage);
    final gate = Completer<void>();
    storage.onWrite = () => gate.future;
    final slow = NetworkRule.slowNetwork();
    rules
      ..put(offline)
      ..put(slow);
    final first = rules.setPinned(offline.id, pinned: true);
    final second = rules.setPinned(slow.id, pinned: true);

    await ISpect.dispose();
    final restored = rules.restorePinned(storage);
    gate.complete();

    expect(await first, isTrue);
    expect(await second, isTrue);
    await restored;
    expect(storage.savedIds, [offline.id, slow.id]);
    expect(rules.rules.map((rule) => rule.id), [offline.id, slow.id]);
  });
}

final class _Storage extends ISpectStorage {
  _Storage() : super(id: 'pins', name: 'Pins', allowsChanges: true);

  final Map<String, Object> values = {};
  Future<void> Function()? onWrite;

  List<Object?> get savedIds {
    final text = values[ISpectNetworkRules.pinnedRulesKey]! as String;
    final saved = jsonDecode(text) as Map<String, Object?>;
    return [
      for (final rule in saved['rules']! as List<Object?>)
        (rule! as Map<String, Object?>)['id'],
    ];
  }

  @override
  Future<List<String>> keys() async => values.keys.toList();

  @override
  Future<Object?> read(String key) async => values[key];

  @override
  Future<void> write(String key, Object value) async {
    await onWrite?.call();
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async => values.remove(key);
}
