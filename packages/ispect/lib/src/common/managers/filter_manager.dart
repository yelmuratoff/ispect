import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/cache/filter_cache.dart';
import 'package:ispect/src/common/utils/severity_bar.dart';

typedef LogTypeKeysResult = ({Map<String, int> counts, List<String> unique});

/// Handles all filtering-related state and operations.
class FilterManager {
  FilterManager({
    ISpectFilter? initialFilter,
    void Function()? onChanged,
    Duration? debounceDuration,
    Set<String> excludedLogTypeKeys = const {},
    DiagnosticResourceLimits resourceLimits = DiagnosticResourceLimits.balanced,
    DiagnosticProcessingPolicy processingPolicy =
        DiagnosticProcessingPolicy.balanced,
  }) : _filter = (initialFilter ?? ISpectFilter(resourceLimits: resourceLimits))
           .copyWith(excludedLogTypeKeys: excludedLogTypeKeys),
       _excludedLogTypeKeys = {...excludedLogTypeKeys},
       _onChanged = onChanged,
       _resourceLimits = resourceLimits,
       _processingPolicy = processingPolicy,
       _debounceDuration = debounceDuration ?? processingPolicy.searchDebounce {
    resourceLimits.validate();
    processingPolicy.validate();
  }

  ISpectFilter _filter;
  Set<String> _excludedLogTypeKeys;
  final void Function()? _onChanged;
  Duration _debounceDuration;
  DiagnosticResourceLimits _resourceLimits;
  DiagnosticProcessingPolicy _processingPolicy;

  DiagnosticResourceLimits get resourceLimits => _resourceLimits;
  DiagnosticProcessingPolicy get processingPolicy => _processingPolicy;

  Set<String> _hiddenLogTypeKeys = const {};

  Set<String> get hiddenLogTypeKeys => _hiddenLogTypeKeys;

  LogSeverity? _severity;

  LogSeverity? get severity => _severity;

  ({ISpectFilter base, Filter<ISpectLogData> scoped})? _scopedFilterCache;

  Set<String> get _vetoedLogTypeKeys => _hiddenLogTypeKeys.isEmpty
      ? _excludedLogTypeKeys
      : {..._excludedLogTypeKeys, ..._hiddenLogTypeKeys};

  final _filterCache = FilterCache();
  int _dataGeneration = 0;

  int get outputGeneration => _outputGeneration;
  int _outputGeneration = 0;

  Timer? _filterDebounce;
  bool _isDisposed = false;

  List<String>? _cachedLogTypeKeys;
  Set<Type>? _cachedTypesSet;
  String? _cachedSearchQuery;
  bool _filterCacheValid = false;

  // Cannot use FilterCache here because ISpectFilter uses identity equality.
  List<ISpectLogData>? _cachedNoSearchResult;
  int _noSearchResultGeneration = -1;
  Filter<ISpectLogData>? _cachedNoSearchFilter;

  List<ISpectLogData> _cachedSearchMatches = const [];
  int _searchMatchesGeneration = -1;
  String? _lastSearchMatchQuery;
  List<ISpectLogData>? _lastSearchMatchInput;

  ISpectFilter get filter => _filter;

  set filter(ISpectFilter val) {
    final merged = val.copyWith(excludedLogTypeKeys: _vetoedLogTypeKeys);
    if (_filter == merged) return;
    _filter = merged;
    _invalidateFilterCache();
    _notify();
  }

  bool isExcluded(String? logTypeKey) =>
      logTypeKey != null && _excludedLogTypeKeys.contains(logTypeKey);

  /// Applies the settings-level veto and drops newly excluded keys from the
  /// transient chip selection.
  void updateExcludedLogTypeKeys(Set<String> keys) {
    if (setEquals(_excludedLogTypeKeys, keys)) return;
    _excludedLogTypeKeys = {...keys};
    _filter = _filter.copyWith(
      logTypeKeys: _getCurrentLogTypeKeys()
          .where((k) => !keys.contains(k))
          .toList(growable: false),
      excludedLogTypeKeys: _vetoedLogTypeKeys,
    );
    _invalidateFilterCache();
    _notify();
  }

  void updatePolicies(
    DiagnosticResourceLimits resourceLimits,
    DiagnosticProcessingPolicy processingPolicy,
  ) {
    resourceLimits.validate();
    processingPolicy.validate();
    if (_resourceLimits == resourceLimits &&
        _processingPolicy == processingPolicy) {
      return;
    }

    _filterDebounce?.cancel();
    _resourceLimits = resourceLimits;
    _processingPolicy = processingPolicy;
    _debounceDuration = processingPolicy.searchDebounce;
    _filter = _filter.copyWith(resourceLimits: resourceLimits);
    _invalidateFilterCache();
    _notify();
  }

  void updateFilterSearchQuery(String query, {bool immediate = false}) {
    _filterDebounce?.cancel();
    if (immediate) {
      _filter = _filter.copyWith(searchQuery: query);
      _invalidateSearchOnly();
      _notify();
      return;
    }
    _filterDebounce = Timer(_debounceDuration, () {
      if (_isDisposed) return;
      _filter = _filter.copyWith(searchQuery: query);
      _invalidateSearchOnly();
      _notify();
    });
  }

  void addFilterType(Type type) {
    final currentTypesSet = _getCurrentTypesSet();
    if (currentTypesSet.contains(type)) return;
    _updateFilter(types: [...currentTypesSet, type]);
  }

  void removeFilterType(Type type) {
    final currentTypes = _getCurrentTypes();
    final updatedTypes = currentTypes
        .where((t) => t != type)
        .toList(growable: false);
    if (updatedTypes.length == currentTypes.length) return;
    _updateFilter(types: updatedTypes);
  }

  void addLogTypeKeyFilter(String key) {
    if (_hiddenLogTypeKeys.contains(key)) {
      _hiddenLogTypeKeys = {..._hiddenLogTypeKeys}..remove(key);
      _updateFilter();
      return;
    }
    final currentKeys = _getCurrentLogTypeKeys();
    if (currentKeys.contains(key)) return;
    _updateFilter(logTypeKeys: [...currentKeys, key]);
  }

  void removeLogTypeKeyFilter(String key) {
    final currentKeys = _getCurrentLogTypeKeys();
    final updatedKeys = currentKeys
        .where((k) => k != key)
        .toList(growable: false);
    if (updatedKeys.length == currentKeys.length) return;
    _updateFilter(logTypeKeys: updatedKeys);
  }

  void handleLogTypeKeyFilterToggle(String key, {required bool isSelected}) {
    if (isSelected) {
      addLogTypeKeyFilter(key);
    } else {
      removeLogTypeKeyFilter(key);
    }
  }

  /// Clear all log type key filters and set only the given key.
  void setOnlyLogTypeKey(String key) {
    _hiddenLogTypeKeys = const {};
    _updateFilter(logTypeKeys: [key]);
  }

  void toggleSeverity(LogSeverity severity) {
    _severity = _severity == severity ? null : severity;
    _invalidateFilterCache();
    _notify();
  }

  /// Clear all filters (log type keys, types, search query, severity).
  void clearAllFilters() {
    _filterDebounce?.cancel();
    _hiddenLogTypeKeys = const {};
    _severity = null;
    _updateFilter(logTypeKeys: <String>[], types: <Type>[], searchQuery: '');
  }

  void clearLogTypeKeyFilters() {
    if (_getCurrentLogTypeKeys().isEmpty && _hiddenLogTypeKeys.isEmpty) return;
    _hiddenLogTypeKeys = const {};
    _updateFilter(logTypeKeys: <String>[]);
  }

  void hideLogTypeKey(String key) {
    if (_hiddenLogTypeKeys.contains(key)) return;
    _hiddenLogTypeKeys = {..._hiddenLogTypeKeys, key};
    _updateFilter(
      logTypeKeys: _getCurrentLogTypeKeys()
          .where((k) => k != key)
          .toList(growable: false),
    );
  }

  void _updateFilter({
    List<String>? logTypeKeys,
    List<Type>? types,
    String? searchQuery,
  }) {
    final newFilter = ISpectFilter(
      logTypeKeys: logTypeKeys ?? _getCurrentLogTypeKeys(),
      excludedLogTypeKeys: _vetoedLogTypeKeys,
      types: types ?? _getCurrentTypes(),
      searchQuery: searchQuery ?? _getCurrentSearchQuery(),
      resourceLimits: resourceLimits,
    );
    if (newFilter == _filter) return;
    _filter = newFilter;
    _invalidateFilterCache();
    _notify();
  }

  List<ISpectLogData> applyCurrentFilters(List<ISpectLogData> logsData) {
    if (logsData.isEmpty) return <ISpectLogData>[];
    return _filterCache.getFiltered(logsData, _scopedFilter, _dataGeneration);
  }

  Filter<ISpectLogData> get _scopedFilter {
    final cached = _scopedFilterCache;
    if (cached != null && identical(cached.base, _filter)) return cached.scoped;
    final scoped = _withSeverity(_filter);
    _scopedFilterCache = (base: _filter, scoped: scoped);
    return scoped;
  }

  Filter<ISpectLogData> _withSeverity(ISpectFilter base) {
    final severity = _severity;
    return severity == null ? base : _SeverityScopedFilter(base, severity);
  }

  /// Applies only log type key/type filters (no search query).
  /// Returns a stable reference on cache hits for [identical] checks.
  List<ISpectLogData> applyFiltersWithoutSearch(List<ISpectLogData> logsData) {
    if (logsData.isEmpty) return <ISpectLogData>[];
    if (_filter.types.isEmpty &&
        _filter.logTypeKeys.isEmpty &&
        _filter.excludedLogTypeKeys.isEmpty &&
        _severity == null) {
      return logsData;
    }
    if (_noSearchResultGeneration == _outputGeneration &&
        _cachedNoSearchResult != null) {
      return _cachedNoSearchResult!;
    }
    final noSearchFilter = _cachedNoSearchFilter ??= _withSeverity(
      ISpectFilter(
        types: _filter.types.toList(),
        logTypeKeys: _filter.logTypeKeys.toList(),
        excludedLogTypeKeys: _filter.excludedLogTypeKeys,
        resourceLimits: resourceLimits,
      ),
    );
    final result = logsData.where(noSearchFilter.apply).toList(growable: false);
    _cachedNoSearchResult = UnmodifiableListView(result);
    _noSearchResultGeneration = _outputGeneration;
    return _cachedNoSearchResult!;
  }

  /// Returns log entries matching the current search query.
  /// Cached by generation + query + input list identity.
  List<ISpectLogData> findSearchMatches(List<ISpectLogData> logsData) {
    final query = _filter.searchQuery;
    // searchQuery is already trimmed in ISpectFilter constructor.
    if (query == null || query.isEmpty || logsData.isEmpty) {
      return const [];
    }
    if (_searchMatchesGeneration == _outputGeneration &&
        _lastSearchMatchQuery == query &&
        identical(logsData, _lastSearchMatchInput)) {
      return _cachedSearchMatches;
    }
    final searchFilter = SearchFilter(query, resourceLimits: resourceLimits);
    _cachedSearchMatches = logsData
        .where(searchFilter.apply)
        .toList(growable: false);
    _searchMatchesGeneration = _outputGeneration;
    _lastSearchMatchQuery = query;
    _lastSearchMatchInput = logsData;
    return _cachedSearchMatches;
  }

  void onDataChanged() {
    _dataGeneration++;
    _outputGeneration++;
    _filterCache.invalidate();
    _noSearchResultGeneration = -1;
    _cachedNoSearchResult = null;
    _searchMatchesGeneration = -1;
    _lastSearchMatchInput = null;
  }

  void dispose() {
    _filterDebounce?.cancel();
    _filterDebounce = null;
    _isDisposed = true;
  }

  /// Targeted invalidation when only the search query changed.
  /// Keeps noSearch results valid (types/logTypeKeys unchanged).
  void _invalidateSearchOnly() {
    _outputGeneration++;
    _cachedSearchQuery = null;
    _searchMatchesGeneration = -1;
    _lastSearchMatchInput = null;
    // Bump noSearchResult generation to match so its cache stays valid.
    if (_cachedNoSearchResult != null) {
      _noSearchResultGeneration = _outputGeneration;
    }
  }

  void _invalidateFilterCache() {
    _outputGeneration++;
    _filterCacheValid = false;
    _cachedLogTypeKeys = null;
    _cachedTypesSet = null;
    _cachedSearchQuery = null;
    _noSearchResultGeneration = -1;
    _cachedNoSearchResult = null;
    _cachedNoSearchFilter = null;
    _scopedFilterCache = null;
    _searchMatchesGeneration = -1;
    _lastSearchMatchInput = null;
  }

  List<String> _getCurrentLogTypeKeys() {
    final cached = _cachedLogTypeKeys;
    if (_filterCacheValid && cached != null) return cached;
    final keys = _filter.logTypeKeys.toList(growable: false);
    _cachedLogTypeKeys = keys;
    _filterCacheValid = true;
    return keys;
  }

  Set<Type> _getCurrentTypesSet() {
    final cached = _cachedTypesSet;
    if (_filterCacheValid && cached != null) return cached;
    final types = _filter.types.toSet();
    _cachedTypesSet = types;
    _filterCacheValid = true;
    return types;
  }

  List<Type> _getCurrentTypes() =>
      _getCurrentTypesSet().toList(growable: false);

  String? _getCurrentSearchQuery() {
    if (!_filterCacheValid || _cachedSearchQuery == null) {
      final query = _filter.searchQuery;
      _cachedSearchQuery = (query == null || query.isEmpty) ? null : query;
      _filterCacheValid = true;
    }
    return _cachedSearchQuery;
  }

  void _notify() {
    if (_isDisposed) return;
    final cb = _onChanged;
    if (cb != null) cb();
  }
}

final class _SeverityScopedFilter implements Filter<ISpectLogData> {
  const _SeverityScopedFilter(this._base, this._severity);

  final Filter<ISpectLogData> _base;
  final LogSeverity _severity;

  @override
  bool apply(ISpectLogData item) =>
      _base.apply(item) && classifySeverity(item) == _severity;
}
