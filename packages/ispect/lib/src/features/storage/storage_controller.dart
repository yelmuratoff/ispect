import 'dart:async';
import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/tools/controllers/active_changes.dart';

/// The longest text of a value ISpect shows.
const int kStorageValueMaxLength = 20000;

const int _kScannedLength = kStorageValueMaxLength * 3;

enum StorageValueKind { boolean, integer, decimal, text, textList, other }

/// A value of a storage as the tester may see it.
final class StorageValue {
  const StorageValue({
    required this.kind,
    required this.text,
    required this.isMasked,
    required this.isTruncated,
    required this.flag,
  });

  final StorageValueKind kind;

  /// The masked and shortened text.
  final String text;

  final bool isMasked;
  final bool isTruncated;

  /// The boolean an editor starts with. False when the value is masked.
  final bool flag;

  bool get isEditable =>
      kind != StorageValueKind.other && (isMasked || !isTruncated);

  /// The text an editor starts with.
  String get editText => isMasked ? '' : text;
}

/// The outcome of a read. A null [value] without [failed] means no value.
final class StorageRead {
  const StorageRead({this.value, this.failed = false});

  final StorageValue? value;
  final bool failed;
}

/// The outcome of a delete.
final class StorageDeletion {
  const StorageDeletion({required this.done, this.undo});

  final bool done;

  /// Puts the deleted value back. Null when there is nothing to put back.
  final Future<bool> Function()? undo;
}

/// The value [text] stands for, or null when it is not of [kind].
Object? parseStorageValue(StorageValueKind kind, String text) {
  switch (kind) {
    case StorageValueKind.integer:
      return int.tryParse(text.trim());
    case StorageValueKind.decimal:
      final number = double.tryParse(text.trim().replaceAll(',', '.'));
      return number != null && number.isFinite ? number : null;
    case StorageValueKind.text:
      return text;
    case StorageValueKind.textList:
      try {
        final decoded = jsonDecode(text);
        if (decoded is! List || decoded.any((item) => item is! String)) {
          return null;
        }
        return List<String>.from(decoded);
      } on FormatException {
        return null;
      }
    case StorageValueKind.boolean:
    case StorageValueKind.other:
      return null;
  }
}

typedef _Slot = (String storageId, String key);

final class _Change {
  _Change(this.baseline);

  final Object baseline;

  /// What ISpect wrote last. Null after a delete.
  Object? written;

  /// What the storage held when ISpect looked last.
  Object? seen;

  bool get isListed => _same(seen, written) && !_same(written, baseline);
}

bool _same(Object? a, Object? b) => const DeepCollectionEquality().equals(a, b);

Object? _copy(Object? value) =>
    value is List<String> ? List<String>.of(value) : value;

String _cut(String text, int length) {
  if (text.length <= length) return text;
  final last = text.codeUnitAt(length - 1);
  final splitsPair = last >= 0xD800 && last <= 0xDBFF;
  return text.substring(0, splitsPair ? length - 1 : length);
}

Object? _mapStrings(Object? value, String Function(String) transform) =>
    switch (value) {
      String() => transform(value),
      List<Object?>() => [
        for (final item in value) _mapStrings(item, transform),
      ],
      Map<Object?, Object?>() => {
        for (final MapEntry(:key, value: item) in value.entries)
          (key is String ? transform(key) : key): _mapStrings(item, transform),
      },
      _ => value,
    };

/// The storages of the app, and what ISpect changed in them.
final class StorageController extends ChangeNotifier
    implements ActiveChangesSource {
  StorageController({this.unifiedNumbers = kIsWeb});

  /// Whether whole and decimal numbers are one type, as they are on the web.
  final bool unifiedNumbers;

  final Map<_Slot, _Change> _changes = {};
  final Map<_Slot, Future<void>> _queue = {};
  final Map<String, int> _storageRevisions = {};
  final Map<_Slot, int> _keyRevisions = {};
  final Set<String> _duplicates = {};
  List<ISpectStorage> _storages = const [];
  bool _disposed = false;

  List<ISpectStorage> get storages => _storages;

  set storages(List<ISpectStorage> value) {
    if (!kISpectEnabled) return;
    final unique = <String, ISpectStorage>{};
    for (final storage in value) {
      if (unique.containsKey(storage.id)) {
        _warnDuplicate(storage.id);
      } else {
        unique[storage.id] = storage;
      }
    }
    final next = List<ISpectStorage>.unmodifiable(unique.values);
    if (listEquals(next, _storages)) return;
    _storages = next;
    _notify();
  }

  ISpectStorage? storageOf(String id) {
    for (final storage in _storages) {
      if (storage.id == id) return storage;
    }
    return null;
  }

  /// Grows each time ISpect changes something in the storage, or in [key].
  int revisionOf(String storageId, [String? key]) =>
      (key == null
          ? _storageRevisions[storageId]
          : _keyRevisions[(storageId, key)]) ??
      0;

  /// The sorted keys, or null when the storage could not list them.
  Future<List<String>?> keys(String storageId) async {
    final storage = storageOf(storageId);
    if (!kISpectEnabled || storage == null) return const [];
    try {
      final keys = (await storage.keys()).toSet()
        ..remove(ISpectNetworkRules.pinnedRulesKey);
      return keys.toList()..sort();
    } on Object catch (error, stackTrace) {
      _report('list the keys of', storage, null, error, stackTrace);
      return null;
    }
  }

  StorageValueKind _kindOf(Object value) => switch (value) {
    bool() => StorageValueKind.boolean,
    num() when unifiedNumbers => StorageValueKind.decimal,
    int() => StorageValueKind.integer,
    double() => StorageValueKind.decimal,
    String() => StorageValueKind.text,
    List<String>() => StorageValueKind.textList,
    _ => StorageValueKind.other,
  };

  Future<StorageRead> read(String storageId, String key) {
    final storage = storageOf(storageId);
    if (!kISpectEnabled || storage == null || storage.hidesValues) {
      return Future.value(const StorageRead());
    }
    final slot = (storageId, key);
    return _serial(slot, () async {
      final (value, failed) = await _read(storage, key);
      if (failed) return const StorageRead(failed: true);
      _see(slot, value);
      return StorageRead(value: value == null ? null : _present(key, value));
    });
  }

  /// Completes with false when the value could not be saved.
  Future<bool> write(String storageId, String key, Object value) {
    final storage = storageOf(storageId);
    if (!kISpectEnabled ||
        storage == null ||
        storage.hidesValues ||
        !storage.allowsChanges) {
      return Future.value(false);
    }
    final slot = (storageId, key);
    return _serial(slot, () async {
      final (current, failed) = await _read(storage, key);
      if (failed || current == null || _kindOf(current) != _kindOf(value)) {
        return false;
      }
      if (_same(current, value)) return true;
      final before = _copy(current)!;
      try {
        await storage.write(key, value);
      } on Object catch (error, stackTrace) {
        _report('write to', storage, key, error, stackTrace);
        return false;
      }
      final (actual, unreadable) = await _read(storage, key);
      final saved = unreadable ? value : actual;
      if (_same(saved, before)) return true;
      final change = _changes.putIfAbsent(slot, () => _Change(before));
      change.written = change.seen = _copy(saved);
      _log('changed', storage, key);
      _touch(slot);
      return true;
    });
  }

  Future<StorageDeletion> delete(String storageId, String key) {
    const failure = StorageDeletion(done: false);
    final storage = storageOf(storageId);
    if (!kISpectEnabled || storage == null || !storage.allowsChanges) {
      return Future.value(failure);
    }
    final slot = (storageId, key);
    return _serial(slot, () async {
      Object? value;
      if (!storage.hidesValues) {
        final (current, failed) = await _read(storage, key);
        if (failed || current == null) return failure;
        value = current;
      }
      final before = _copy(value);
      try {
        await storage.delete(key);
      } on Object catch (error, stackTrace) {
        _report('delete from', storage, key, error, stackTrace);
        return failure;
      }
      if (before == null) {
        _changes.remove(slot);
      } else {
        _changes.putIfAbsent(slot, () => _Change(before))
          ..written = null
          ..seen = null;
      }
      _log('deleted', storage, key);
      _touch(slot);
      return StorageDeletion(
        done: true,
        undo: value == null ? null : () => _undo(slot, value!),
      );
    });
  }

  @override
  List<ActiveChange> get activeChanges => [
    for (final MapEntry(key: (storageId, key), value: change)
        in _changes.entries)
      if (storageOf(storageId) case final storage?
          when !storage.hidesValues && change.isListed)
        _activeChange(storage, key, deleted: change.written == null),
  ];

  @override
  Future<bool> resetChanges() async {
    if (!kISpectEnabled) return true;
    final results = await Future.wait([
      for (final slot in {..._changes.keys, ..._queue.keys}) _reset(slot),
    ]);
    return !results.contains(false);
  }

  Future<bool> _reset(_Slot slot) => _serial(slot, () async {
    final (storageId, key) = slot;
    final change = _changes[slot];
    final storage = storageOf(storageId);
    if (change == null || storage == null || storage.hidesValues) return true;
    final (current, failed) = await _read(storage, key);
    if (failed) return false;
    if (!_same(current, change.written) ||
        _same(change.written, change.baseline)) {
      _changes.remove(slot);
      _notify();
      return true;
    }
    if (!storage.allowsChanges) return false;
    try {
      await storage.write(key, _copy(change.baseline)!);
    } on Object catch (error, stackTrace) {
      _report('write to', storage, key, error, stackTrace);
      return false;
    }
    _changes.remove(slot);
    _log('restored', storage, key);
    _touch(slot);
    return true;
  });

  Future<bool> _undo(_Slot slot, Object value) => _serial(slot, () async {
    final (storageId, key) = slot;
    final storage = storageOf(storageId);
    if (storage == null || storage.hidesValues || !storage.allowsChanges) {
      return false;
    }
    final (current, failed) = await _read(storage, key);
    if (failed) return false;
    if (current != null) {
      _see(slot, current);
      return true;
    }
    try {
      await storage.write(key, value);
    } on Object catch (error, stackTrace) {
      _report('write to', storage, key, error, stackTrace);
      return false;
    }
    final change = _changes[slot];
    if (change != null) change.written = change.seen = _copy(value);
    _log('restored', storage, key);
    _touch(slot);
    return true;
  });

  Future<T> _serial<T>(_Slot slot, Future<T> Function() body) {
    final previous = _queue[slot];
    final result = previous == null
        ? Future.microtask(body)
        : previous.then((_) => body());
    late final Future<void> tail;
    void release() {
      if (identical(_queue[slot], tail)) unawaited(_queue.remove(slot));
    }

    tail = result.then<void>(
      (_) => release(),
      onError: (Object _) => release(),
    );
    _queue[slot] = tail;
    return result;
  }

  Future<(Object?, bool failed)> _read(
    ISpectStorage storage,
    String key,
  ) async {
    try {
      return (await storage.read(key), false);
    } on Object catch (error, stackTrace) {
      _report('read', storage, key, error, stackTrace);
      return (null, true);
    }
  }

  void _see(_Slot slot, Object? value) {
    final change = _changes[slot];
    if (change == null) return;
    change.seen = _copy(value);
    _notify();
  }

  void _touch(_Slot slot) {
    final (storageId, _) = slot;
    _storageRevisions[storageId] = revisionOf(storageId) + 1;
    _keyRevisions[slot] = (_keyRevisions[slot] ?? 0) + 1;
    _notify();
  }

  StorageValue _present(String key, Object value) {
    Object? masked;
    var isMasked = true;
    var isCut = false;
    var text = defaultPlaceholder;
    try {
      final source = switch (value) {
        String() || num() || bool() || List<Object?>() || Map() => value,
        _ => '$value',
      };
      final service = ISpectRedaction.resolveService();
      masked = service.redact(source, keyName: key);
      if (masked != null) {
        final bounded = _mapStrings(
          masked,
          (string) => _cut(string, _kScannedLength),
        );
        final scrubbed = ISpectRedaction.enabled
            ? _mapStrings(bounded, (string) {
                final result = service.redactForExport(string);
                return result is String ? result : defaultPlaceholder;
              })!
            : bounded!;
        isCut = !_same(bounded, masked);
        isMasked = !_same(masked, source) || !_same(scrubbed, bounded);
        text = scrubbed is String ? scrubbed : _encoded(scrubbed);
      }
    } on Object {
      isMasked = true;
      text = defaultPlaceholder;
    }
    final isTruncated = isCut || text.length > kStorageValueMaxLength;
    return StorageValue(
      kind: _kindOf(value),
      text: _cut(text, kStorageValueMaxLength),
      isMasked: isMasked,
      isTruncated: isTruncated,
      flag: !isMasked && value == true,
    );
  }

  static String _encoded(Object value) {
    try {
      return jsonEncode(value);
    } on Object {
      return '$value';
    }
  }

  ActiveChange _activeChange(
    ISpectStorage storage,
    String key, {
    required bool deleted,
  }) => ActiveChange(
    id: 'storage:${storage.id}:$key',
    summary:
        '${_redacted('${storage.name} $key')} '
        '${deleted ? 'deleted' : 'changed'}',
    label: (l10n) => deleted
        ? l10n.storageEntryDeleted(storage.name, key)
        : l10n.storageEntryChanged(storage.name, key),
  );

  String _redacted(String text) {
    if (!ISpectRedaction.enabled) return text;
    try {
      final redacted = ISpectRedaction.resolveService().redactForExport(text);
      return redacted is String ? redacted : defaultPlaceholder;
    } on Object {
      return defaultPlaceholder;
    }
  }

  void _log(String action, ISpectStorage storage, String key) =>
      ISpect.loggerIfInitialized?.appChange(
        'ISpect $action ${storage.name} $key',
        source: AppChangeSource.storage,
      );

  void _report(
    String action,
    ISpectStorage storage,
    String? key,
    Object error,
    StackTrace stackTrace,
  ) {
    final target = key == null ? storage.name : '${storage.name} $key';
    ISpect.loggerIfInitialized?.handle(
      exception: StateError(
        'ISpect could not $action $target (${error.runtimeType})',
      ),
      stackTrace: stackTrace,
    );
  }

  void _warnDuplicate(String id) {
    assert(() {
      if (_duplicates.add(id)) {
        debugPrint(
          '[ISpect] ⚠️ Two storages have the id "$id"; the first one is used.',
        );
      }
      return true;
    }());
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// The keys of one storage as a screen lists them.
final class StorageKeysController extends ChangeNotifier {
  StorageKeysController({required this.storages, required this.storageId}) {
    _revision = storages.revisionOf(storageId);
    storages.addListener(_onStorageChanged);
  }

  final StorageController storages;
  final String storageId;

  List<String>? _keys;
  List<String> _visible = const [];
  String _query = '';
  bool _failed = false;
  bool _disposed = false;
  int _revision = 0;
  int _load = 0;

  /// The keys that match the search.
  List<String> get visible => _visible;

  bool get isLoading => _keys == null && !_failed;

  bool get failed => _failed;

  String get query => _query;

  set query(String value) {
    final next = value.trim().toLowerCase();
    if (next == _query) return;
    _query = next;
    _filter();
    notifyListeners();
  }

  Future<void> load() async {
    final load = ++_load;
    if (_failed) {
      _failed = false;
      notifyListeners();
    }
    final keys = await storages.keys(storageId);
    if (_disposed || load != _load) return;
    _keys = keys;
    _failed = keys == null;
    _filter();
    notifyListeners();
  }

  void _filter() {
    final keys = _keys ?? const <String>[];
    _visible = _query.isEmpty
        ? keys
        : [
            for (final key in keys)
              if (key.toLowerCase().contains(_query)) key,
          ];
  }

  void _onStorageChanged() {
    final revision = storages.revisionOf(storageId);
    if (revision == _revision) return;
    _revision = revision;
    unawaited(load());
  }

  @override
  void dispose() {
    _disposed = true;
    storages.removeListener(_onStorageChanged);
    super.dispose();
  }
}
