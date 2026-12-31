import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/debug_report.dart';
import 'package:ispect/src/common/utils/json_input_preflight.dart';
import 'package:ispect/src/common/utils/resource_limits.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/features/json_viewer/breadcrumb_bar.dart';
import 'package:ispect/src/features/json_viewer/models/json_outline.dart';
import 'package:ispect/src/features/json_viewer/models/node_view_model.dart';
import 'package:ispect/src/features/json_viewer/theme.dart';
import 'package:ispect/src/features/json_viewer/widgets/controller/store.dart';
import 'package:ispect/src/features/json_viewer/widgets/explorer.dart';
import 'package:ispect/src/features/json_viewer/widgets/json_screen_banner.dart';
import 'package:ispect/src/features/json_viewer/widgets/landmark_bar.dart';
import 'package:ispect/src/features/json_viewer/widgets/store_selector.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/app_bar/search_bar.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_helpers.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/network_log_outline.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/share_log_bottom_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:super_sliver_list/super_sliver_list.dart';

class JsonScreen extends StatefulWidget {
  /// Creates a viewer after eagerly detaching and bounding caller-owned data.
  ///
  /// This constructor is intentionally non-const so no caller-owned graph is
  /// retained by the widget. Existing call sites should remove `const`.
  factory JsonScreen({
    required Map<String, dynamic> data,
    Map<String, dynamic>? truncatedData,
    Map<String, dynamic> Function()? truncatedDataBuilder,
    VoidCallback? onClose,
    List<Widget> actions = const [],
    Map<String, dynamic>? correlatedLogData,
    String? correlatedLogLabel,
    Duration? correlationDuration,
    DiagnosticResourceLimits? resourceLimits,
    DiagnosticProcessingPolicy? processingPolicy,
    Key? key,
  }) {
    final limits = (resourceLimits ?? ISpectResourceLimits.current)..validate();
    final scheduling =
        (processingPolicy ??
              ISpect.loggerIfInitialized?.options.processingPolicy ??
              DiagnosticProcessingPolicy.balanced)
          ..validate();
    JsonInputSnapshot snapshot(Object? value) =>
        JsonInputPreflight.snapshotForViewer(
          value,
          nestingDepthLimit: limits.maxTraversalDepth,
          nodeLimit: limits.maxViewerNodes,
          encodedByteLimit: limits.maxViewerBytes,
        );

    final dataSnapshot = snapshot(data);
    final truncatedDataSnapshot = truncatedData == null
        ? null
        : identical(truncatedData, data)
        ? dataSnapshot
        : snapshot(truncatedData);
    final correlatedLogDataSnapshot = correlatedLogData == null
        ? null
        : identical(correlatedLogData, data)
        ? dataSnapshot
        : identical(correlatedLogData, truncatedData)
        ? truncatedDataSnapshot
        : snapshot(correlatedLogData);

    return JsonScreen._(
      dataSnapshot: dataSnapshot,
      truncatedDataSnapshot: truncatedDataSnapshot,
      truncatedSnapshotBuilder: truncatedDataBuilder == null
          ? null
          : () => snapshot(truncatedDataBuilder()),
      onClose: onClose,
      correlatedLogDataSnapshot: correlatedLogDataSnapshot,
      correlatedLogLabel: correlatedLogLabel,
      correlationDuration: correlationDuration,
      actions: actions,
      processingPolicy: scheduling,
      key: key,
    );
  }

  const JsonScreen._({
    required JsonInputSnapshot dataSnapshot,
    required JsonInputSnapshot? truncatedDataSnapshot,
    required JsonInputSnapshot Function()? truncatedSnapshotBuilder,
    required JsonInputSnapshot? correlatedLogDataSnapshot,
    required this.onClose,
    required this.correlatedLogLabel,
    required this.correlationDuration,
    required this.actions,
    required this.processingPolicy,
    super.key,
  }) : _dataSnapshot = dataSnapshot,
       _truncatedDataSnapshot = truncatedDataSnapshot,
       _truncatedSnapshotBuilder = truncatedSnapshotBuilder,
       _correlatedLogDataSnapshot = correlatedLogDataSnapshot;

  final JsonInputSnapshot _dataSnapshot;
  final JsonInputSnapshot? _truncatedDataSnapshot;
  final JsonInputSnapshot Function()? _truncatedSnapshotBuilder;
  final JsonInputSnapshot? _correlatedLogDataSnapshot;
  final DiagnosticProcessingPolicy processingPolicy;

  /// Bounded JSON-compatible snapshot owned by this viewer.
  Map<String, dynamic> get data => _mapFromSnapshot(_dataSnapshot);

  /// Bounded snapshot used by sharing when provided.
  ///
  /// A builder-backed snapshot is produced on demand, so a viewer that is
  /// never shared never pays for the truncated export.
  Map<String, dynamic>? get truncatedData {
    final snapshot =
        _truncatedDataSnapshot ?? _truncatedSnapshotBuilder?.call();
    return snapshot == null ? null : _mapFromSnapshot(snapshot);
  }

  final VoidCallback? onClose;

  /// App bar actions shown before the expand and share actions.
  final List<Widget> actions;

  /// Optional correlated log data for cross-navigation (e.g. request ↔ response).
  Map<String, dynamic>? get correlatedLogData =>
      _correlatedLogDataSnapshot == null
      ? null
      : _mapFromSnapshot(_correlatedLogDataSnapshot);

  /// Label for the navigation chip (e.g. "Request" or "Response").
  final String? correlatedLogLabel;

  /// Duration between request and response/error.
  final Duration? correlationDuration;

  static Map<String, dynamic> _mapFromSnapshot(JsonInputSnapshot? snapshot) {
    final value = snapshot?.value;
    return value is Map<String, dynamic>
        ? value
        : Map<String, dynamic>.unmodifiable(<String, dynamic>{'data': value});
  }

  void push(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => this,
        settings: const RouteSettings(name: 'ISpect Log Screen'),
      ),
    );
  }

  @override
  State<JsonScreen> createState() => _JsonScreenState();
}

class _JsonScreenState extends State<JsonScreen> {
  late final JsonExplorerStore _store;
  final _searchController = TextEditingController();
  final _hasSearchText = ValueNotifier(false);

  final _scrollController = ScrollController();
  final _listController = ListController();

  Timer? _searchDebounceTimer;

  String? _titleMeta;

  void _toggleTreeExpansion() {
    if (_store.isFullyExpanded) {
      _store.collapseAll();
    } else {
      _store.expandAll();
    }
  }

  @override
  void initState() {
    super.initState();
    _store = JsonExplorerStore(processingPolicy: widget.processingPolicy);
    _store.buildNodes(
      widget._dataSnapshot,
      outline: NetworkLogOutline.forLogKey(widget.data['key']),
    );
    _titleMeta = _logTitleMeta(widget.data);
  }

  @override
  void didUpdateWidget(covariant JsonScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.data['id'] != widget.data['id']) {
      _store.buildNodes(
        widget._dataSnapshot,
        outline: NetworkLogOutline.forLogKey(widget.data['key']),
      );
      _titleMeta = _logTitleMeta(widget.data);
    }
  }

  void _revealLandmark(NodeViewModelState node) {
    _store.revealNode(node);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scrollToNode(node, alignment: 0),
    );
  }

  void _scrollToNode(NodeViewModelState node, {double alignment = 0.3}) {
    if (!mounted) return;
    final index = _store.displayNodes.indexOf(node);
    if (index >= 0) _scrollToIndex(index, alignment: alignment);
  }

  static String? _logTitleMeta(Map<String, dynamic> data) {
    final key = data['key']?.toString();
    if (key == null) return null;
    final time = DateTime.tryParse(data['time']?.toString() ?? '');
    final levelIndex = int.tryParse(data['log-level']?.toString() ?? '');
    final level =
        levelIndex != null &&
            levelIndex >= 0 &&
            levelIndex < LogLevel.values.length
        ? LogLevel.values[levelIndex].name
        : null;
    final parts = [
      if (level != null && level.toLowerCase() != key.toLowerCase())
        level.toUpperCase(),
      if (time != null) ISpectDateTimeFormatter(time).timeAndSeconds,
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  @override
  void dispose() {
    _searchController.dispose();
    _hasSearchText.dispose();
    _scrollController.dispose();
    _searchDebounceTimer?.cancel();
    _listController.dispose();
    _store.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _hasSearchText.value = value.isNotEmpty;
    _searchDebounceTimer?.cancel();
    _searchDebounceTimer = Timer(widget.processingPolicy.searchDebounce, () {
      if (mounted && _store.mounted) {
        _store.search(value);
      }
    });
  }

  void _onSearchClear() {
    _searchController.clear();
    _hasSearchText.value = false;
    _store.search('');
  }

  @override
  Widget build(BuildContext context) =>
      ISpectThemeScope(child: Builder(builder: _buildScaffold));

  Widget _buildScaffold(BuildContext context) {
    final iSpect = ISpect.read(context);
    final bgColor = context.ispectThemeBackground;
    final logKey = widget.data['key']?.toString();
    final logColor = iSpect.theme.getTypeColor(context, key: logKey);
    final logIcon = iSpect.theme.getTypeIcon(context, key: logKey);
    final logTitle = iSpect.theme.getTypeTitle(context, key: logKey);
    final jsonTheme = JsonExplorerTheme.defaultThemeByContext(context);
    return Scaffold(
      backgroundColor: bgColor,
      appBar: ISpectFlatAppBar(
        backgroundColor: bgColor,
        leading: ISpectAppBarBackButton(onPressed: widget.onClose),
        title: ISpectAppBarTitle(
          child: logKey == null
              ? Text(context.ispectL10n.jsonViewer)
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (logColor != null)
                      Container(
                        width: 28,
                        height: 28,
                        decoration: ISpectSquircle.decoration(
                          color: logColor.withValues(alpha: 0.12),
                          radius: ISpectConstants.standardBorderRadius,
                        ),
                        child: Icon(logIcon, size: 16, color: logColor),
                      ),
                    const Gap(10),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            logTitle ?? context.ispectL10n.jsonViewer,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: logColor,
                            ),
                          ),
                          if (_titleMeta case final meta?)
                            Text(
                              meta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                height: 1.2,
                                color: context.appTheme.textColor.withValues(
                                  alpha: 0.7,
                                ),
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
        actions: [
          ...widget.actions,
          JsonStoreSelector<({bool hasExpandable, bool isFullyExpanded})>(
            store: _store,
            selector: (s) => (
              hasExpandable: s.hasExpandableNodes,
              isFullyExpanded: s.isFullyExpanded,
            ),
            builder: (context, tree) {
              if (!tree.hasExpandable) return const SizedBox.shrink();
              return ISpectAppBarIconButton(
                icon: tree.isFullyExpanded
                    ? Icons.unfold_less_rounded
                    : Icons.unfold_more_rounded,
                tooltip: tree.isFullyExpanded
                    ? context.ispectL10n.collapseLogs
                    : context.ispectL10n.expandLogs,
                onPressed: _toggleTreeExpansion,
              );
            },
          ),
          ISpectAppBarIconButton(
            icon: Icons.share_rounded,
            tooltip: context.iSpect.options.onShare != null
                ? context.ispectL10n.shareLogsFile
                : context.ispectL10n.exportLogs,
            onPressed: () async {
              await ISpectShareLogBottomSheet(
                data: widget.data,
                truncatedData: widget.truncatedData ?? widget.data,
              ).show(context);
            },
          ),
          const Gap(4),
        ],
      ),
      body: Column(
        children: [
          ?JsonScreenBanner.maybeOf(context),
          if (widget.correlatedLogData != null)
            _JsonScreenCorrelationBanner(
              data: widget.data,
              correlatedLogData: widget.correlatedLogData!,
              correlatedLogLabel: widget.correlatedLogLabel,
              correlationDuration: widget.correlationDuration,
            ),
          // Search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: ValueListenableBuilder(
              valueListenable: _hasSearchText,
              builder: (context, hasText, _) => Row(
                children: [
                  Expanded(
                    child: ISpectSearchField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      trailing: [
                        if (hasText)
                          ISpectSearchClearButton(onPressed: _onSearchClear),
                      ],
                    ),
                  ),
                  JsonStoreSelector<
                    ({
                      int count,
                      int focusedIndex,
                      bool hasSearchTerm,
                      bool isSearching,
                    })
                  >(
                    store: _store,
                    selector: (s) => (
                      count: s.searchResults.length,
                      focusedIndex: s.focusedSearchResultIndex,
                      hasSearchTerm: s.searchTerm.isNotEmpty,
                      isSearching: s.isSearching,
                    ),
                    builder: (context, searchData) {
                      if (!searchData.hasSearchTerm) {
                        return const SizedBox.shrink();
                      }
                      if (searchData.isSearching) {
                        return const _SearchLoadingIndicator();
                      }
                      final count = searchData.count;
                      final focusedIndex = searchData.focusedIndex;
                      return switch (count) {
                        0 => _NoResultsLabel(),
                        _ => _SearchNavigation(
                          store: _store,
                          scrollToSearchMatch: _scrollToSearchMatch,
                          focusedIndex: focusedIndex + 1,
                          totalCount: count,
                        ),
                      };
                    },
                  ),
                ],
              ),
            ),
          ),
          JsonStoreSelector<
            ({List<ResolvedJsonLandmark> landmarks, JsonLandmark? active})
          >(
            store: _store,
            selector: (s) => (landmarks: s.landmarks, active: s.activeLandmark),
            builder: (context, outline) => outline.landmarks.isEmpty
                ? const Gap(12)
                : JsonLandmarkBar(
                    landmarks: outline.landmarks,
                    active: outline.active,
                    activeColor: logColor ?? context.ispectPrimaryColor,
                    onSelected: _revealLandmark,
                  ),
          ),
          // Breadcrumb path: hidden for root-level selection (no path to show).
          AnimatedBuilder(
            animation: _store,
            builder: (context, _) {
              final selectedNode = _store.selectedNode;
              if (selectedNode == null || selectedNode.parent == null) {
                return const SizedBox.shrink();
              }
              return BreadcrumbBar(
                node: selectedNode,
                onSegmentTap: (node) {
                  _store.selectNode(node);
                  _scrollToNode(node);
                },
              );
            },
          ),
          // JSON viewer
          Expanded(
            child: AnimatedBuilder(
              animation: _store,
              builder: (context, _) => Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: ClipPath(
                  clipper: ShapeBorderClipper(shape: ISpectSquircle.border()),
                  child: ColoredBox(
                    color: context.ispectCardColor,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                      child: JsonExplorer(
                        store: _store,
                        nodes: _store.displayNodes,
                        listController: _listController,
                        scrollController: _scrollController,
                        theme: jsonTheme,
                        onNodeTap: _store.selectNode,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _scrollToSearchMatch(JsonExplorerStore store) async {
    final searchResult = store.focusedSearchResult;
    if (searchResult == null || !mounted) return;

    _store
      ..selectNode(searchResult.node)
      ..expandParentNodes(searchResult.node);

    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (!mounted) return;

    final displayNodes = _store.displayNodes;

    final nodeIndex = displayNodes.indexOf(searchResult.node);
    switch (nodeIndex) {
      case -1:
        break;
      default:
        _scrollToIndex(nodeIndex);
        return;
    }

    for (
      var currentNode = searchResult.node.parent;
      currentNode != null;
      currentNode = currentNode.parent
    ) {
      final parentIndex = displayNodes.indexOf(currentNode);
      switch (parentIndex) {
        case -1:
          break;
        default:
          _scrollToIndex(parentIndex);
          return;
      }
    }

    switch (displayNodes.isEmpty) {
      case false:
        _scrollToIndex(0);
      case true:
        break;
    }
  }

  void _scrollToIndex(int index, {double alignment = 0.5}) {
    _listController.animateToItem(
      index: index,
      duration: (estimatedDistance) => const Duration(milliseconds: 250),
      curve: (estimatedDistance) => Curves.easeOutCubic,
      scrollController: _scrollController,
      alignment: alignment,
    );
  }
}

/// Inline search navigation: [▲] 1/5 [▼]
class _SearchNavigation extends StatelessWidget {
  const _SearchNavigation({
    required this.store,
    required this.scrollToSearchMatch,
    required this.focusedIndex,
    required this.totalCount,
  });

  final JsonExplorerStore store;
  final Future<void> Function(JsonExplorerStore) scrollToSearchMatch;
  final int focusedIndex;
  final int totalCount;

  @override
  Widget build(BuildContext context) {
    final mutedColor = context.appTheme.colorScheme.onSurface.withValues(
      alpha: 0.7,
    );

    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _NavButton(
            icon: Icons.keyboard_arrow_up_rounded,
            onPressed: () {
              store.focusPreviousSearchResult(loop: true);
              unawaited(
                scrollToSearchMatch(store).catchError(
                  (Object error) =>
                      debugReportFailure('scrollToSearchMatch failed', error),
                ),
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              '$focusedIndex/$totalCount',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: mutedColor,
              ),
            ),
          ),
          _NavButton(
            icon: Icons.keyboard_arrow_down_rounded,
            onPressed: () {
              store.focusNextSearchResult(loop: true);
              unawaited(
                scrollToSearchMatch(store).catchError(
                  (Object error) =>
                      debugReportFailure('scrollToSearchMatch failed', error),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SearchLoadingIndicator extends StatelessWidget {
  const _SearchLoadingIndicator();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 12),
    child: SizedBox(
      width: 16,
      height: 16,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        color: context.appTheme.colorScheme.onSurface.withValues(alpha: 0.4),
      ),
    ),
  );
}

class _NoResultsLabel extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 8),
    child: Text(
      '0/0',
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: context.appTheme.colorScheme.error.withValues(alpha: 0.7),
      ),
    ),
  );
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 28,
    height: 28,
    child: IconButton(
      icon: Icon(icon, size: 20),
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      color: context.appTheme.colorScheme.onSurface.withValues(alpha: 0.7),
    ),
  );
}

/// Banner for navigating to a correlated request/response log.
class _JsonScreenCorrelationBanner extends StatelessWidget {
  const _JsonScreenCorrelationBanner({
    required this.data,
    required this.correlatedLogData,
    this.correlatedLogLabel,
    this.correlationDuration,
  });

  final Map<String, dynamic> data;
  final Map<String, dynamic> correlatedLogData;
  final String? correlatedLogLabel;
  final Duration? correlationDuration;

  @override
  Widget build(BuildContext context) {
    final iSpect = ISpect.read(context);
    final correlatedKey = correlatedLogData['key']?.toString();
    final targetColor =
        iSpect.theme.getTypeColor(context, key: correlatedKey) ??
        context.ispectPrimaryColor;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: targetColor.withValues(alpha: 0.06),
        border: Border(
          bottom: BorderSide(color: targetColor.withValues(alpha: 0.15)),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: [
            Icon(
              Icons.link_rounded,
              size: 14,
              color: targetColor.withValues(alpha: 0.7),
            ),
            const Gap(6),
            if (correlationDuration case final d?) ...[
              DecoratedBox(
                decoration: ISpectSquircle.decoration(
                  color: context.appTheme.textColor.withValues(alpha: 0.08),
                  radius: ISpectConstants.smallBorderRadius,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  child: Text(
                    formatTransactionDuration(d),
                    style: TextStyle(
                      color: context.appTheme.textColor.withValues(alpha: 0.7),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const Gap(8),
            ],
            Expanded(
              child: Text(
                correlatedLogData['message']?.toString() ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.appTheme.textColor.withValues(alpha: 0.7),
                  fontSize: 11,
                ),
              ),
            ),
            const Gap(8),
            GestureDetector(
              onTap: () {
                // Replace current screen with the correlated log.
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(
                    builder: (_) => JsonScreen(
                      data: correlatedLogData,
                      correlatedLogData: data,
                      correlatedLogLabel: _reverseLabel(
                        context,
                        correlatedLogLabel,
                      ),
                      correlationDuration: correlationDuration,
                    ),
                    settings: const RouteSettings(name: 'ISpect Log Screen'),
                  ),
                );
              },
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: DecoratedBox(
                  decoration: ISpectSquircle.decoration(
                    color: targetColor.withValues(alpha: 0.1),
                    radius: ISpectConstants.mediumBorderRadius,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          correlatedLogLabel ?? context.ispectL10n.detail,
                          style: TextStyle(
                            color: targetColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Gap(3),
                        Icon(
                          Icons.open_in_new_rounded,
                          size: 11,
                          color: targetColor.withValues(alpha: 0.7),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// When navigating to the correlated log, the "go back" label
  /// should point to the opposite direction.
  String? _reverseLabel(BuildContext context, String? label) {
    final l10n = context.ispectL10n;
    if (label == l10n.httpRequest) return l10n.httpResponse;
    if (label == l10n.httpResponse) return l10n.httpRequest;
    return label;
  }
}
