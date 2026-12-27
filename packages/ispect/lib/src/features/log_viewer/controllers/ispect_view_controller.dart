import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/managers/filter_manager.dart';
import 'package:ispect/src/common/managers/settings_manager.dart';
import 'package:ispect/src/common/utils/resource_limits.dart';
import 'package:ispect/src/common/utils/severity_bar.dart';
import 'package:ispect/src/features/log_viewer/controllers/display_controller.dart';
import 'package:ispect/src/features/log_viewer/controllers/search_highlight_controller.dart';
import 'package:ispect/src/features/log_viewer/controllers/selection_controller.dart';
import 'package:ispect/src/features/log_viewer/controllers/sorting_controller.dart';

/// Column used for sorting desktop log table.
enum LogSortColumn { type, time, message }

/// Direction for sorting desktop log table.
enum LogSortDirection { ascending, descending }

/// How the log viewer lays out its entries.
enum LogsViewMode { list, timeline }

/// Search behavior mode.
enum SearchMode {
  /// Highlights matching cards and scrolls to them, keeping all logs visible.
  highlight,

  /// Filters out non-matching logs (legacy behavior).
  filter,
}

/// Visual state of a log card relative to the current search.
enum SearchMatchState {
  /// Not a search match.
  none,

  /// Matches the search query but is not the currently focused result.
  match,

  /// The currently focused search result (navigated to via ↑/↓).
  focused,
}

/// Facade over focused controllers, unified via [Listenable.merge].
///
/// Each domain concern lives in its own [ChangeNotifier]:
/// - [SelectionController] - active/detail log selection
/// - [SearchHighlightController] - search match state and navigation
/// - [SortingController] - column sort state
/// - [DisplayController] - expand/collapse, order, grouping, timestamps
///
/// Consumers that need all updates use the facade directly as a [Listenable].
/// Consumers that care about a single concern can listen to the specific
/// sub-controller via [selection], [search], [sorting], or [display].
class ISpectViewController implements Listenable {
  ISpectViewController({
    ISpectSettingsState? initialSettings,
    ISpectSettingsChangedCallback? onSettingsChanged,
    bool groupHttpLogs = true,
    DiagnosticResourceLimits? resourceLimits,
    DiagnosticProcessingPolicy? processingPolicy,
  }) {
    final resolvedResourceLimits =
        resourceLimits ??
        initialSettings?.resourceLimits ??
        ISpectResourceLimits.current;
    final resolvedProcessingPolicy =
        processingPolicy ??
        initialSettings?.processingPolicy ??
        ISpect.loggerIfInitialized?.options.processingPolicy ??
        DiagnosticProcessingPolicy.balanced;
    resolvedResourceLimits.validate();
    resolvedProcessingPolicy.validate();
    _resourceLimits = resolvedResourceLimits;
    _processingPolicy = resolvedProcessingPolicy;

    _display = DisplayController(initialSettings: initialSettings);
    if (initialSettings == null) {
      _display.setInitialGroupHttpLogs(value: groupHttpLogs);
    }

    _filterManager = FilterManager(
      initialFilter: ISpectFilter(resourceLimits: resolvedResourceLimits),
      excludedLogTypeKeys:
          initialSettings?.disabledLogTypes ?? const <String>{},
      resourceLimits: resolvedResourceLimits,
      processingPolicy: resolvedProcessingPolicy,
      onChanged: _onSubNotify,
    );
    _settingsManager = SettingsManager(
      initialSettings: initialSettings,
      onChanged: _onSubNotify,
      onUserSettingsChanged: onSettingsChanged,
    );

    _selection = SelectionController();
    _search = SearchHighlightController(filterManager: _filterManager);
    _sorting = SortingController(
      isLogOrderReversed: () => _display.isLogOrderReversed,
    );

    // Mirror display toggles back into settings so action-chip flips reach
    // `onSettingsChanged`. Equality guards in `SettingsManager` and
    // `DisplayController` prevent the bidirectional sync from looping.
    _display.addListener(_syncDisplayToSettings);

    _merged = Listenable.merge([
      _selection,
      _search,
      _sorting,
      _display,
      _pipelineNotifier,
    ]);
  }

  void _syncDisplayToSettings() {
    final current = _settingsManager.settings;
    final next = current.copyWith(
      expandedLogs: _display.expandedLogs,
      isLogOrderReversed: _display.isLogOrderReversed,
      groupHttpLogs: _display.groupHttpLogs,
      groupRepeatedLogs: _display.groupRepeatedLogs,
      useRelativeTime: _display.useRelativeTime,
      compactNetworkUrls: _display.compactNetworkUrls,
    );
    if (next != current) {
      _settingsManager.updateSettings(next);
    }
  }

  // --- Sub-controllers (exposed for targeted listening) ---

  late final SelectionController _selection;
  late final SearchHighlightController _search;
  late final SortingController _sorting;
  late final DisplayController _display;

  /// Active/detail log selection.
  SelectionController get selection => _selection;

  /// Search match state and navigation.
  SearchHighlightController get search => _search;

  /// Column sort state.
  SortingController get sorting => _sorting;

  /// Display toggles (expand, order, grouping, timestamps).
  DisplayController get display => _display;

  // --- Internal dependencies ---

  late final FilterManager _filterManager;
  late final SettingsManager _settingsManager;
  late DiagnosticResourceLimits _resourceLimits;
  late DiagnosticProcessingPolicy _processingPolicy;

  DiagnosticResourceLimits get resourceLimits => _resourceLimits;
  DiagnosticProcessingPolicy get processingPolicy => _processingPolicy;

  /// Notifier for filter/settings pipeline changes (no own state).
  final _pipelineNotifier = _SignalNotifier();
  late final Listenable _merged;

  void _onSubNotify() => _pipelineNotifier.notify();

  // --- Listenable (merged) ---

  @override
  void addListener(VoidCallback listener) => _merged.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _merged.removeListener(listener);

  // --- Current view ---

  LogsViewMode _viewMode = LogsViewMode.list;

  LogsViewMode get viewMode => _viewMode;

  void toggleViewMode() {
    _viewMode = _viewMode == LogsViewMode.list
        ? LogsViewMode.timeline
        : LogsViewMode.list;
    _pipelineNotifier.notify();
  }

  // --- Selection delegation ---

  ISpectLogData? get activeData => _selection.activeData;
  set activeData(ISpectLogData? data) => _selection.activeData = data;

  ISpectLogData? get detailData => _selection.detailData;
  set detailData(ISpectLogData? data) => _selection.detailData = data;

  void selectLog(ISpectLogData entry) => _selection.selectLog(entry);

  void openLogDetail(ISpectLogData entry) => _selection.openLogDetail(entry);

  void selectAndFollowDetail(ISpectLogData entry) =>
      _selection.selectAndFollowDetail(entry);

  void closeDetail() => _selection.closeDetail();

  void handleLogItemTap(ISpectLogData logEntry) =>
      _selection.handleLogItemTap(logEntry);

  // --- Search delegation ---

  TextEditingController get searchController => _search.searchController;
  SearchMode get searchMode => _search.searchMode;
  set searchMode(SearchMode mode) => _search.searchMode = mode;

  List<String> get searchMatchIds => _search.searchMatchIds;
  Set<String> get searchMatchIdSet => _search.searchMatchIdSet;
  int get focusedMatchIndex => _search.focusedMatchIndex;
  int get focusedMatchPosition => _search.focusedMatchPosition;
  int get searchMatchCount => _search.searchMatchCount;
  bool get hasSearchMatches => _search.hasSearchMatches;
  String? get focusedMatchId => _search.focusedMatchId;

  void updateSearchMatches(List<ISpectLogData> matches) =>
      _search.updateSearchMatches(matches);

  bool needsSearchMatchUpdate(List<ISpectLogData> matches) =>
      _search.needsMatchUpdate(matches);

  SearchMatchState matchStateForRow(Object row) =>
      _search.matchStateForRow(row);

  void focusNextMatch() => _search.focusNextMatch();
  void focusPreviousMatch() => _search.focusPreviousMatch();

  List<ISpectLogData> findSearchMatches(List<ISpectLogData> logsData) =>
      _search.findSearchMatches(logsData);

  // --- Sorting delegation ---

  LogSortColumn get sortColumn => _sorting.sortColumn;
  LogSortDirection get sortDirection => _sorting.sortDirection;
  bool get isLogOrderReversed => _display.isLogOrderReversed;

  bool get isNewestFirst =>
      sortColumn == LogSortColumn.time && isLogOrderReversed;

  void toggleSort(LogSortColumn column) => _sorting.toggleSort(column);

  List<ISpectLogData> applySorting(List<ISpectLogData> entries) =>
      _sorting.applySorting(entries);

  ({ISpectLogData entry, int actualIndex})? getLogEntryAtIndex(
    List<ISpectLogData> filteredEntries,
    int index,
  ) => _sorting.getLogEntryAtIndex(filteredEntries, index);

  // --- Display delegation ---

  bool get expandedLogs => _display.expandedLogs;
  set expandedLogs(bool value) => _display.expandedLogs = value;

  void toggleExpandedLogs() => _display.toggleExpandedLogs();
  void toggleLogOrder() => _display.toggleLogOrder();

  bool get groupHttpLogs => _display.groupHttpLogs;
  void toggleGroupHttpLogs() => _display.toggleGroupHttpLogs();

  bool get groupRepeatedLogs => _display.groupRepeatedLogs;
  void toggleGroupRepeatedLogs() => _display.toggleGroupRepeatedLogs();

  bool get useRelativeTime => _display.useRelativeTime;
  void toggleTimestampFormat() => _display.toggleTimestampFormat();

  bool get compactNetworkUrls => _display.compactNetworkUrls;
  void toggleCompactNetworkUrls() => _display.toggleCompactNetworkUrls();

  // --- Settings ---

  ISpectSettingsState get settings => _settingsManager.settings;

  void updateSettings(ISpectSettingsState newSettings) {
    final excludedTypesChanged = !setEquals(
      settings.disabledLogTypes,
      newSettings.disabledLogTypes,
    );
    _settingsManager.updateSettings(newSettings);
    _updateDiagnosticPolicies(
      newSettings.resourceLimits,
      newSettings.processingPolicy,
    );
    if (excludedTypesChanged) {
      _filterManager.updateExcludedLogTypeKeys(newSettings.disabledLogTypes);
    }
    _display.applyFromSettings(newSettings);
  }

  void _updateDiagnosticPolicies(
    DiagnosticResourceLimits resourceLimits,
    DiagnosticProcessingPolicy processingPolicy,
  ) {
    resourceLimits.validate();
    processingPolicy.validate();
    if (_resourceLimits == resourceLimits &&
        _processingPolicy == processingPolicy) {
      return;
    }
    _resourceLimits = resourceLimits;
    _processingPolicy = processingPolicy;
    _filterManager.updatePolicies(resourceLimits, processingPolicy);
  }

  // --- Filter delegation ---

  ISpectFilter get filter => _filterManager.filter;
  set filter(ISpectFilter val) => _filterManager.filter = val;

  void updateFilterSearchQuery(String query) =>
      _filterManager.updateFilterSearchQuery(query);

  void searchByCorrelationId(String id) {
    searchController.text = id;
    _filterManager.updateFilterSearchQuery(id, immediate: true);
  }

  void addFilterType(Type type) => _filterManager.addFilterType(type);
  void removeFilterType(Type type) => _filterManager.removeFilterType(type);

  void addLogTypeKeyFilter(String key) =>
      _filterManager.addLogTypeKeyFilter(key);

  void removeLogTypeKeyFilter(String key) =>
      _filterManager.removeLogTypeKeyFilter(key);

  void setOnlyLogTypeKey(String key) => _filterManager.setOnlyLogTypeKey(key);

  void hideLogTypeKey(String key) => _filterManager.hideLogTypeKey(key);

  Set<String> get hiddenLogTypeKeys => _filterManager.hiddenLogTypeKeys;

  int get activeLogTypeFilterCount =>
      filter.logTypeKeys.length + hiddenLogTypeKeys.length;

  LogSeverity? get severityFilter => _filterManager.severity;

  void toggleSeverityFilter(LogSeverity severity) =>
      _filterManager.toggleSeverity(severity);

  void clearAllFilters() => _filterManager.clearAllFilters();

  bool get hasClearableFilters =>
      activeLogTypeFilterCount > 0 ||
      severityFilter != null ||
      (searchMode == SearchMode.filter &&
          (filter.searchQuery?.isNotEmpty ?? false));

  void clearSearchAndFilters() {
    _search.searchController.clear();
    _filterManager.clearAllFilters();
  }

  List<ISpectLogData> applyCurrentFilters(List<ISpectLogData> logsData) =>
      _filterManager.applyCurrentFilters(logsData);

  List<ISpectLogData> applyFiltersWithoutSearch(List<ISpectLogData> logsData) =>
      _filterManager.applyFiltersWithoutSearch(logsData);

  void onDataChanged() => _filterManager.onDataChanged();

  int get outputGeneration => _filterManager.outputGeneration;

  void handleLogTypeKeyFilterToggle(String key, {required bool isSelected}) =>
      _filterManager.handleLogTypeKeyFilterToggle(key, isSelected: isSelected);

  // --- History ---

  void clearLogsHistory(VoidCallback clearHistory) {
    clearHistory();
    _pipelineNotifier.notify();
  }

  // --- Lifecycle ---

  void update() => _pipelineNotifier.notify();

  void dispose() {
    _display.removeListener(_syncDisplayToSettings);
    _search.dispose();
    _selection.dispose();
    _sorting.dispose();
    _display.dispose();
    _pipelineNotifier.dispose();
    _filterManager.dispose();
  }
}

/// Lightweight notifier for pipeline events (filter/settings changes).
class _SignalNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}
