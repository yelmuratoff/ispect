import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/tools/controllers/active_changes.dart';
import 'package:ispect/src/features/tools/controllers/app_tools.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = ISpectGeneratedLocalizationEn();
  late ISpectLogger logger;
  late ISpectNetworkRules rules;

  setUp(() {
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    ISpect.initialize(logger);
    rules = ISpectNetworkRules();
  });

  tearDown(() async {
    rules.reset();
    await ISpect.dispose();
  });

  AppTools tools([List<ActiveChangesSource> sources = const []]) {
    final tools = AppTools(rules: rules, sources: sources);
    addTearDown(tools.dispose);
    return tools;
  }

  test('is configured once a client applies rules', () {
    final subject = tools();
    expect(subject.isConfigured, isFalse);

    rules.attach('dio');

    expect(subject.isConfigured, isTrue);
  });

  test('lists each enabled rule as one change', () {
    final subject = tools();
    rules
      ..put(const NetworkRule.offline())
      ..put(NetworkRule.slowNetwork())
      ..setEnabled(NetworkRule.slowNetwork().id, enabled: false);

    final change = subject.activeChanges.single;

    expect(change.label(l10n), l10n.networkRuleOffline);
    expect(change.summary, startsWith('Network rule: '));
  });

  for (final name in const [
    'Login token=hunter2secret',
    'Mock https://api.example.com/?access_token=hunter2secret',
  ]) {
    test('masks a credential inside the rule name "$name"', () {
      final subject = tools();
      rules.put(
        NetworkRule(
          id: 'mock',
          name: name,
          match: const NetworkRuleMatch(),
          action: const NetworkRespondAction(),
        ),
      );

      final summary = subject.activeChanges.single.summary;

      expect(summary, startsWith('Network rule: '));
      expect(summary, isNot(contains('hunter2secret')));
    });
  }

  for (final count in [0, 1, 2, 5]) {
    test('names at most two of $count changes', () {
      final subject = tools([_Source(count)]);

      expect(subject.activeChanges, hasLength(count));
      expect(subject.namedChanges, hasLength(count > 2 ? 2 : count));
      expect(subject.unnamedCount, count > 2 ? count - 2 : 0);
    });
  }

  test('notifies when a source changes', () {
    final source = _Source(0);
    final subject = tools([source]);
    var calls = 0;
    subject.addListener(() => calls++);

    source.add();

    expect(calls, 1);
  });

  test('resets the other sources when one fails or throws', () async {
    final failing = _Source(1, fails: true);
    final throwing = _Source(1, throws: true);
    final working = _Source(1);
    rules.put(const NetworkRule.offline());
    final subject = tools([failing, throwing, working]);

    final reset = await subject.resetAll();

    expect(reset, isFalse);
    expect(rules.rules, isEmpty);
    expect(working.activeChanges, isEmpty);
    expect(subject.activeChanges, hasLength(2));
    expect(
      logger.history.map((log) => log.textMessage).join(),
      isNot(contains('secret-value')),
    );
  });

  test('reset all unpins the pinned rules', () async {
    final storage = _Storage();
    await rules.restorePinned(storage);
    rules.put(const NetworkRule.offline());
    await rules.setPinned(const NetworkRule.offline().id, pinned: true);

    final reset = await tools().resetAll();

    expect(reset, isTrue);
    expect(rules.isPinned(const NetworkRule.offline().id), isFalse);
  });

  test('reset all says when a pin could not be removed', () async {
    final storage = _Storage();
    await rules.restorePinned(storage);
    rules.put(const NetworkRule.offline());
    await rules.setPinned(const NetworkRule.offline().id, pinned: true);
    storage.failsToWrite = true;

    final reset = await tools().resetAll();

    expect(reset, isFalse);
    expect(rules.rules, isEmpty);
  });
}

final class _Source extends ChangeNotifier implements ActiveChangesSource {
  _Source(this._count, {this.fails = false, this.throws = false});

  int _count;
  final bool fails;
  final bool throws;

  void add() {
    _count++;
    notifyListeners();
  }

  @override
  List<ActiveChange> get activeChanges => [
    for (var i = 0; i < _count; i++)
      ActiveChange(id: '$i', summary: 'Change $i', label: (_) => 'Change $i'),
  ];

  @override
  Future<bool> resetChanges() async {
    if (throws) throw StateError('secret-value');
    if (fails) return false;
    _count = 0;
    notifyListeners();
    return true;
  }
}

final class _Storage extends ISpectStorage {
  _Storage() : super(id: 'memory', name: 'Memory', allowsChanges: true);

  final Map<String, Object> _values = {};
  bool failsToWrite = false;

  @override
  Future<List<String>> keys() async => _values.keys.toList();

  @override
  Future<Object?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, Object value) async {
    if (failsToWrite) throw StateError('write failed');
    _values[key] = value;
  }

  @override
  Future<void> delete(String key) async => _values.remove(key);
}
