import 'dart:async';
import 'dart:convert';

import 'package:ispectify/src/network/rules/network_rule.dart';
import 'package:ispectify/src/network/rules/network_rule_codec.dart';
import 'package:ispectify/src/storage/ispect_storage.dart';

const int _version = 1;
const int _maxBytes = 256 * 1024;
const Duration _readTimeout = Duration(seconds: 2);

final class PinnedNetworkRules {
  PinnedNetworkRules({
    required this.storageKey,
    required Iterable<NetworkRule> Function() currentRules,
    required void Function() onChanged,
    Future<void>? after,
  })  : _currentRules = currentRules,
        _onChanged = onChanged,
        _queue = after;

  final String storageKey;
  Iterable<NetworkRule> Function() _currentRules;
  final void Function() _onChanged;

  final Set<String> _wanted = {};
  final Set<String> _saved = {};
  final Map<String, int> _revisions = {};
  ISpectStorage? _storage;
  String? _written;
  Future<void>? _queue;
  bool _unloaded = false;

  bool get canPin => _storage != null;

  bool isPinned(String id) => _saved.contains(id);

  Future<void>? get pendingWrites => _queue;

  void unload() {
    final rules = _currentRules().toList();
    _currentRules = () => rules;
    _unloaded = true;
  }

  Future<void> restore(
    ISpectStorage storage, {
    required void Function(NetworkRule) add,
  }) async {
    _storage = null;
    _written = null;
    _wanted.clear();
    _saved.clear();
    if (storage.hidesValues) return _onChanged();
    final previousWrites = _queue;
    Future<Object?> read() async {
      if (previousWrites != null) await previousWrites;
      return storage.read(storageKey);
    }

    final Object? value;
    try {
      value = await read().timeout(_readTimeout);
    } on Object {
      return _onChanged();
    }
    if (_unloaded) return;
    _storage = storage;
    for (final rule in _decode(value)) {
      if (!_saved.add(rule.id)) continue;
      _wanted.add(rule.id);
      add(rule);
    }
    _onChanged();
  }

  Future<bool> setPinned(String id, {required bool pinned}) {
    if (!canPin) return Future.value(false);
    final revision = _bump(id);
    return _enqueue(() async {
      if (_revisions[id] != revision) return _write();
      pinned ? _wanted.add(id) : _wanted.remove(id);
      final written = await _write();
      final superseded = _revisions[id] != revision;
      if (!written && !superseded) {
        _saved.contains(id) ? _wanted.add(id) : _wanted.remove(id);
      }
      return written && (superseded || _saved.contains(id) == pinned);
    });
  }

  void update(String id) {
    if (_wanted.contains(id)) unawaited(_enqueue(_write));
  }

  void unpin(String id) => _unpin([id]);

  void unpinAll() => _unpin({..._revisions.keys, ..._wanted, ..._saved});

  void _unpin(Iterable<String> ids) {
    var changed = false;
    for (final id in ids) {
      _bump(id);
      final wanted = _wanted.remove(id);
      changed = changed || wanted || _saved.contains(id);
    }
    if (changed) unawaited(_enqueue(_write));
  }

  int _bump(String id) => _revisions[id] = (_revisions[id] ?? 0) + 1;

  Future<T> _enqueue<T>(Future<T> Function() task) {
    final result = (_queue ?? Future<void>.value()).then((_) => task());
    _queue = result;
    return result;
  }

  Future<bool> _write() async {
    final storage = _storage;
    if (storage == null) return false;
    try {
      final rules = <NetworkRule>[];
      for (final rule in _currentRules()) {
        if (!_wanted.contains(rule.id)) continue;
        if (isPinnableNetworkRule(rule)) {
          rules.add(rule);
        } else {
          _wanted.remove(rule.id);
        }
      }
      final text = jsonEncode({
        'version': _version,
        'rules': [for (final rule in rules) encodeNetworkRule(rule)],
      });
      if (text == _written) return true;
      if (_isOversized(text)) return false;
      _written = null;
      await storage.write(storageKey, text);
      _written = text;
      final ids = {for (final rule in rules) rule.id};
      if (ids.length != _saved.length || !_saved.containsAll(ids)) {
        _saved
          ..clear()
          ..addAll(ids);
        _onChanged();
      }
      return true;
    } on Object {
      return false;
    }
  }

  List<NetworkRule> _decode(Object? value) {
    if (value is! String || _isOversized(value)) return const [];
    try {
      final decoded = jsonDecode(value);
      if (decoded
          case {'version': _version, 'rules': final List<Object?> rules}) {
        return [
          for (final rule in rules.map(decodeNetworkRule))
            if (rule != null) rule,
        ];
      }
    } on Object {
      return const [];
    }
    return const [];
  }

  bool _isOversized(String text) =>
      text.length > _maxBytes || utf8.encode(text).length > _maxBytes;
}
