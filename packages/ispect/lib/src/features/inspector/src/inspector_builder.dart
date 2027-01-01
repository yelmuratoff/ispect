import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/logger_settings.dart';
import 'package:ispect/src/common/utils/resource_limits.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/error_boundary.dart';
import 'package:ispect/src/common/widgets/ispect_modal_tracker.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/ispect_default_palette.dart';
import 'package:ispect/src/features/bug_report/controllers/bug_report_controller.dart';
import 'package:ispect/src/features/bug_report/presentation/screens/bug_report_screen.dart';
import 'package:ispect/src/features/bug_report/services/bug_report_hosts.dart';
import 'package:ispect/src/features/display/display_overrides_host.dart';
import 'package:ispect/src/features/http_composer/presentation/screens/http_composer_screen.dart';
import 'package:ispect/src/features/inspector/src/layout_aware_traversal_policy.dart';
import 'package:ispect/src/features/inspector/src/themed_inspector.dart';
import 'package:ispect/src/features/log_viewer/controllers/log_page_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/logs_screen.dart';
import 'package:ispect/src/features/network_rules/presentation/screens/paused_request_screen.dart';
import 'package:ispect/src/features/performance/src/builder.dart';
import 'package:ispect/src/features/replay/screen_recorder.dart';
import 'package:ispect/src/features/screen_capture/screen_capture.dart';
import 'package:ispect/src/features/steps/recorder/app_lifecycle_recorder.dart';
import 'package:ispect/src/features/steps/recorder/user_action_recorder.dart';
import 'package:ispect/src/features/tools/presentation/screens/tools_screen.dart';
import 'package:ispect_layout/ispect_layout.dart' as pkg_inspector;
import 'package:material_ui/material_ui.dart';

/// A widget that wraps your app with ISpect debugging tools.
///
/// **Warning: Never include in production builds - contains sensitive debug data.**
///
/// This widget adds debugging capabilities around your main app widget:
/// - Inspector panel for UI debugging
/// - Performance monitoring overlay
/// - Navigation tracking
///
/// ## Safe Usage
///
/// Create it through the [ISpectBuilder.wrap] factory. It short-circuits
/// before constructing the widget when `kISpectEnabled` is `false`, which
/// lets the Dart compiler tree-shake the ISpect widget tree out of release
/// builds.
///
/// ```dart
/// MaterialApp(
///   builder: (_, child) => ISpectBuilder.wrap(child: child!),
///   home: MyApp(),
/// )
/// ```
///
/// Build commands:
/// ```bash
/// # Development
/// flutter run --dart-define=ISPECT_ENABLED=true
///
/// # Production (ISpect removed)
/// flutter build apk
/// ```
class ISpectBuilder extends StatefulWidget {
  const ISpectBuilder._({
    required this.child,
    required this.options,
    required this.isISpectEnabled,
    this.theme,
    this.controller,
  });

  /// Wraps [child] with ISpect debugging tools when enabled.
  ///
  /// This is the recommended way to use ISpect - no conditional logic needed
  /// in your code. When `kISpectEnabled` is `false`, simply returns [child].
  ///
  /// [isISpectEnabled] sets whether the panel is visible. The ISpect scope
  /// stays mounted either way, so the host can show the panel later through
  /// `ISpect.read(context).toggleISpect()`, and changing the value never
  /// remounts [child]. To mount nothing for some users, return [child]
  /// yourself instead of calling `wrap`.
  /// The global `kISpectEnabled` controls tree-shaking at compile time.
  static Widget wrap({
    required Widget child,
    bool isISpectEnabled = kISpectEnabled,
    ISpectOptions? options,
    ISpectTheme? theme,
    DraggablePanelController? controller,
  }) {
    if (!kISpectEnabled) return child;

    return ISpectBuilder._(
      options: options,
      theme: theme,
      controller: controller,
      isISpectEnabled: isISpectEnabled,
      child: child,
    );
  }

  /// Your main app widget.
  final Widget child;

  /// ISpect configuration options.
  final ISpectOptions? options;

  /// Custom theme for ISpect interface.
  final ISpectTheme? theme;

  /// Whether debugging tools are enabled. Set to false in production.
  final bool isISpectEnabled;

  /// Controller for the draggable debug panel.
  final DraggablePanelController? controller;

  @override
  State<ISpectBuilder> createState() => _ISpectBuilderState();
}

class _ISpectBuilderState extends State<ISpectBuilder>
    implements BugReportHost {
  late ISpectScopeModel model;
  late final ISpectLogPageController _logPageController;
  late final DraggablePanelController _panelController;

  /// Navigator that hosts ISpect's own screens, decoupled from the host router.
  late final GlobalKey<NavigatorState> _navigatorKey;

  /// Drives pointer passthrough: `false` keeps the navigator transparent and
  /// non-interactive so the app below stays usable while no ISpect route is open.
  late final ValueNotifier<bool> _hasOverlayRoute;
  late final _OverlayRouteObserver _overlayRouteObserver;
  final _traversalPolicy = LayoutAwareTraversalPolicy();
  late final ISpectModalTracker _modalTracker;
  late final ValueNotifier<bool> _isPanelVisible;
  late final AppLifecycleRecorder _lifecycleRecorder;
  late final BugReportController _bugReportController;
  late final ScreenRecorder _screenRecorder;
  Route<void>? _bugReportRoute;
  final GlobalKey _hostKey = GlobalKey(debugLabel: 'ISpect host');
  StreamSubscription<ISpectLogData>? _logSubscription;
  ISpectLogger? _subscribedLogger;
  bool _isInitialized = false;
  List<InspectorPlugin> _activePlugins = const [];

  @override
  void initState() {
    super.initState();
    if (!kISpectEnabled) return;

    model = ISpectScopeModel();
    _logPageController = ISpectLogPageController();
    _syncLogSubscription();
    _panelController =
        widget.controller ??
        DraggablePanelController(
          initialPlacement: const PanelPlacement.stashed(PanelEdge.end),
        );
    _navigatorKey = GlobalKey<NavigatorState>();
    _hasOverlayRoute = ValueNotifier<bool>(false);
    _overlayRouteObserver = _OverlayRouteObserver(_hasOverlayRoute);
    _modalTracker = ISpectModalTracker()..addListener(_onModalsChanged);
    _isPanelVisible = ValueNotifier<bool>(true);
    _lifecycleRecorder = AppLifecycleRecorder();
    _screenRecorder = ScreenRecorder(
      capture: ScreenCapture(
        root: () => _screenRecorder.canRecord ? _hostBox() : null,
      ),
      isHostVisible: () =>
          !_hasOverlayRoute.value && !_modalTracker.hasOpenModal,
      maxBytes: ISpectResourceLimits.current.maxExportDocumentBytes ~/ 8,
    );
    _bugReportController = BugReportController(
      capture: ScreenCapture(root: _hostBox),
      recorder: _screenRecorder,
    );
    _isInitialized = true;

    _syncPlugins();
    model
      ..isISpectEnabled = widget.isISpectEnabled
      ..options = _resolveOptions()
      ..theme = widget.theme ?? model.theme;

    final initialSettings = widget.options?.initialSettings;
    if (initialSettings != null) {
      model.settings = initialSettings;
    }

    _applyInitialSettings();
    model
      ..addListener(_syncLifecycleRecorder)
      ..addListener(_syncScreenRecorder)
      ..addListener(_checkLastLaunch)
      ..addListener(_syncReportStore);
    _syncLifecycleRecorder();
    _syncScreenRecorder();
    _checkLastLaunch();
    _syncReportStore();
    BugReportHosts.register(this);
  }

  RenderBox? _hostBox() {
    final renderObject = _hostKey.currentContext?.findRenderObject();
    return renderObject is RenderBox ? renderObject : null;
  }

  void _syncLifecycleRecorder() => model.options.recordUserActions
      ? _lifecycleRecorder.attach()
      : _lifecycleRecorder.detach();

  void _checkLastLaunch() =>
      unawaited(_bugReportController.checkLastLaunch(model.options.launchEnds));

  void _syncReportStore() =>
      unawaited(_bugReportController.useStore(model.options.reportStore));

  void _syncScreenRecorder() => model.options.recordScreen
      ? _screenRecorder.start()
      : _screenRecorder.stop();

  @override
  void didUpdateWidget(covariant ISpectBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isInitialized) return;

    _syncPlugins();
    if (widget.isISpectEnabled != oldWidget.isISpectEnabled) {
      model.isISpectEnabled = widget.isISpectEnabled;
    }
    if (widget.options != oldWidget.options) {
      model.options = _resolveOptions();
    }
    if (widget.theme != oldWidget.theme) {
      model.theme = widget.theme ?? model.theme;
    }
  }

  ISpectOptions _resolveOptions() => (widget.options ?? model.options).copyWith(
    observer: widget.options?.observer ?? ISpectNavigatorObserver.current,
    onShare: widget.options?.onShare,
    onOpenFile: widget.options?.onOpenFile,
    plugins: _activePlugins,
  );

  void _syncPlugins() {
    final activeById = {for (final plugin in _activePlugins) plugin.id: plugin};
    final next = <String, InspectorPlugin>{};
    for (final plugin in widget.options?.plugins ?? const <InspectorPlugin>[]) {
      next.putIfAbsent(plugin.id, () => activeById[plugin.id] ?? plugin);
    }
    for (final plugin in _activePlugins) {
      if (!next.containsKey(plugin.id)) plugin.onDispose();
    }
    for (final plugin in next.values) {
      if (!activeById.containsKey(plugin.id)) plugin.onInit();
    }
    _activePlugins = List<InspectorPlugin>.unmodifiable(next.values);
  }

  void _syncLogSubscription() {
    final logger = ISpect.loggerIfInitialized;
    if (identical(logger, _subscribedLogger)) return;
    unawaited(_logSubscription?.cancel());
    _logSubscription = null;
    _subscribedLogger = logger;
    _logPageController.resetUnseenErrors();
    if (logger == null) return;
    logger.history.forEach(_logPageController.recordLog);
    _logSubscription = logger.stream.listen(
      _logPageController.recordLog,
      onDone: _onLoggerStreamDone,
    );
  }

  void _onLoggerStreamDone() {
    if (mounted) _syncLogSubscription();
  }

  void _resyncLogSubscriptionAfterFrame() {
    if (identical(ISpect.loggerIfInitialized, _subscribedLogger)) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncLogSubscription();
    });
  }

  void _onModalsChanged() =>
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _isPanelVisible.value = !_modalTracker.hasOpenModal;
      });

  void _applyInitialSettings() {
    final initialSettings = widget.options?.initialSettings;
    if (initialSettings == null) return;
    applySettingsToLogger(ISpect.logger, initialSettings);
  }

  @override
  void dispose() {
    if (!_isInitialized) {
      super.dispose();
      return;
    }

    BugReportHosts.unregister(this);
    for (final plugin in _activePlugins) {
      plugin.onDispose();
    }

    unawaited(_logSubscription?.cancel());
    _logPageController.dispose();
    model.tools.rules.releaseAll();
    if (widget.controller == null) {
      _panelController.dispose();
    }
    _hasOverlayRoute.dispose();
    _modalTracker
      ..removeListener(_onModalsChanged)
      ..dispose();
    _isPanelVisible.dispose();
    _lifecycleRecorder.detach();
    _screenRecorder.stop();
    _bugReportController.dispose();
    model
      ..removeListener(_syncLifecycleRecorder)
      ..removeListener(_syncScreenRecorder)
      ..removeListener(_checkLastLaunch)
      ..removeListener(_syncReportStore)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Early return when ISpect is disabled - enables tree-shaking
    if (!kISpectEnabled) {
      return widget.child;
    }

    _resyncLogSubscriptionAfterFrame();
    return ListenableBuilder(
      listenable: model,
      builder: (context, _) {
        var currentChild = widget.child;

        // Host ISpect's own screens so its navigation never touches the host router.
        currentChild = ISpectModalTrackerScope(
          tracker: _modalTracker,
          child: _ISpectNavigationHost(
            navigatorKey: _navigatorKey,
            hasOverlayRoute: _hasOverlayRoute,
            routeObserver: _overlayRouteObserver,
            child: DisplayOverridesHost(
              controller: model.tools.display,
              child: RepaintBoundary(
                key: _hostKey,
                child: UserActionRecorder(
                  enabled: model.options.recordUserActions,
                  child: currentChild,
                ),
              ),
            ),
          ),
        );

        // Add inspector from the inspector package.
        currentChild = ThemedInspector(
          isEnabled: model.isISpectEnabled,
          panelBuilder: _buildPanel,
          underlay: ISpectPerformanceOverlayBuilder(
            isPerformanceTrackingEnabled: model.isPerformanceTrackingEnabled,
            enableJankLogging: model.options.enableJankLogging,
            severeJankFactor: model.options.severeJankFactor,
            child: const SizedBox.expand(),
          ),
          child: currentChild,
        );

        return ISpectScopeController(
          model: model,
          child: FocusTraversalGroup(
            policy: _traversalPolicy,
            child: currentChild,
          ),
        );
      },
    );
  }

  Widget _buildPanel(
    BuildContext context,
    pkg_inspector.InspectorController controller,
    Widget child,
  ) {
    final iSpect = ISpect.read(context);
    final options = iSpect.options;
    final theme = context.ispectTheme;
    final settings = iSpect.settings;

    return ListenableBuilder(
      listenable: Listenable.merge([
        controller.modeNotifier,
        _logPageController,
        _bugReportController,
        _isPanelVisible,
        iSpect.tools,
      ]),
      child: child,
      builder: (context, child) {
        final tools = iSpect.tools;
        final pausedCount = tools.rules.pausedCount;
        final changeCount = tools.activeChanges.length;
        final markCount = _bugReportController.marks.moments.length;
        final unsentCount = _bugReportController.unsent.reports.length;
        final inLoggerPage = _logPageController.inLoggerPage;
        final unseenErrorCount = settings.isLogPageEnabled
            ? _logPageController.unseenErrorCount
            : 0;
        final errorColor = _errorColor(context);
        final panelTheme = theme.panelTheme ?? _buildDefaultPanelTheme(context);
        final data = ISpectPanelData(
          controller: _panelController,
          isVisible: _isPanelVisible.value,
          theme: unseenErrorCount > 0
              ? panelTheme.copyWith(handleColor: errorColor)
              : panelTheme,
          actionTheme:
              theme.panelActionTheme ?? _buildDefaultActionTheme(context),
          buttons: options.panelButtons,
          unseenErrorCount: unseenErrorCount,
          child: child,
          actions: [
            if (settings.isLogPageEnabled)
              PanelAction(
                icon: inLoggerPage ? Icons.undo_rounded : Icons.reorder_rounded,
                badge: inLoggerPage
                    ? const PanelBadge.dot()
                    : unseenErrorCount > 0
                    ? PanelBadge(
                        label: _unseenErrorLabel(unseenErrorCount),
                        color: errorColor,
                      )
                    : null,
                onPressed: () => _launchInfospect(context, options),
                label: inLoggerPage
                    ? context.ispectL10n.back
                    : context.ispectL10n.logs,
                tooltip: inLoggerPage
                    ? context.ispectL10n.backToMainScreen
                    : unseenErrorCount > 0
                    ? context.ispectL10n.openLogViewerWithNewErrors(
                        unseenErrorCount,
                      )
                    : context.ispectL10n.openLogViewer,
              ),
            if (settings.isPerformanceEnabled)
              PanelAction(
                icon: Icons.monitor_heart_outlined,
                badge: iSpect.isPerformanceTrackingEnabled
                    ? const PanelBadge.dot()
                    : null,
                onPressed: iSpect.togglePerformanceTracking,
                label: context.ispectL10n.performance,
                tooltip: context.ispectL10n.togglePerformanceTracking,
              ),
            if (settings.isInspectorEnabled)
              PanelAction(
                icon: Icons.format_shapes_rounded,
                badge:
                    controller.modeNotifier.value ==
                        pkg_inspector.InspectorMode.inspector
                    ? const PanelBadge.dot()
                    : null,
                onPressed: () => controller.setMode(
                  controller.modeNotifier.value ==
                          pkg_inspector.InspectorMode.inspector
                      ? pkg_inspector.InspectorMode.none
                      : pkg_inspector.InspectorMode.inspector,
                ),
                label: context.ispectL10n.inspector,
                tooltip: context.ispectL10n.inspectWidgets,
              ),
            if (settings.isColorPickerEnabled)
              PanelAction(
                icon: Icons.colorize_rounded,
                badge:
                    controller.modeNotifier.value ==
                        pkg_inspector.InspectorMode.colorPicker
                    ? const PanelBadge.dot()
                    : null,
                onPressed: () => controller.setMode(
                  controller.modeNotifier.value ==
                          pkg_inspector.InspectorMode.colorPicker
                      ? pkg_inspector.InspectorMode.none
                      : pkg_inspector.InspectorMode.colorPicker,
                  context: context,
                ),
                label: context.ispectL10n.colorPicker,
                tooltip: context.ispectL10n.zoomPickColor,
              ),
            if (ISpect.senders.isNotEmpty)
              PanelAction(
                icon: Icons.api_rounded,
                onPressed: _launchComposer,
                label: context.ispectL10n.composer,
                tooltip: context.ispectL10n.composerTitle,
              ),
            if (tools.isConfigured)
              PanelAction(
                icon: Icons.tune_rounded,
                badge: pausedCount > 0 || changeCount > 0
                    ? PanelBadge(
                        label: pausedCount > 0
                            ? '$pausedCount'
                            : '$changeCount',
                        color: errorColor,
                      )
                    : null,
                onPressed: _launchTools,
                label: context.ispectL10n.tools,
                tooltip: pausedCount > 0
                    ? context.ispectL10n.pausedRequestsCount(pausedCount)
                    : context.ispectL10n.tools,
              ),
            if (settings.isLogPageEnabled) ...[
              PanelAction(
                icon: Icons.bookmark_add_outlined,
                badge: markCount > 0 ? PanelBadge(label: '$markCount') : null,
                onPressed: () => _markFromPanel(context),
                label: context.ispectL10n.markMoment,
                tooltip: context.ispectL10n.markMoment,
              ),
              PanelAction(
                icon: Icons.bug_report_outlined,
                badge: _bugReportController.hasNewCrash
                    ? PanelBadge.dot(color: errorColor)
                    : unsentCount > 0
                    ? PanelBadge(label: '$unsentCount')
                    : null,
                onPressed: () => _showBugReport(null),
                label: context.ispectL10n.bugReport,
                tooltip: _bugReportController.hasNewCrash
                    ? context.ispectL10n.bugReportLastLaunch
                    : unsentCount > 0
                    ? context.ispectL10n.bugReportUnsent(unsentCount)
                    : context.ispectL10n.bugReport,
              ),
            ],
            ...options.panelItems,
            // Plugin-generated panel items
            for (final plugin in options.plugins)
              PanelAction(
                icon: plugin.icon,
                badge: plugin.enableBadge ? const PanelBadge.dot() : null,
                label: plugin.title,
                tooltip: plugin.description ?? plugin.title,
                onPressed: () => _launchPluginScreen(context, plugin, options),
              ),
          ],
        );

        final panelBuilder = options.panelBuilder;
        if (panelBuilder != null) return panelBuilder(context, data);

        return DraggableActionPanel(
          theme: data.theme,
          actionTheme: data.actionTheme,
          controller: data.controller,
          visible: data.isVisible,
          actions: data.actions,
          buttons: data.buttons,
          title: iSpect.theme.pageTitle,
          onClose: data.controller.stash,
          behavior: const PanelBehavior(collapsible: false),
          collapsedBuilder: unseenErrorCount > 0
              ? (context, status) => _UnseenErrorsCollapsedIcon(
                  count: unseenErrorCount,
                  label: _unseenErrorLabel(unseenErrorCount),
                  color: errorColor,
                  actionTheme: data.actionTheme,
                )
              : null,
          child: data.child,
        );
      },
    );
  }

  DraggablePanelThemeData _buildDefaultPanelTheme(BuildContext context) {
    final theme = context.ispectTheme;

    // draggable_panel resolves a null token from the ambient ColorScheme.
    if (theme.useHostColors) {
      return _panelShell(theme.divider?.resolve(context)).copyWith(
        surfaceColor: theme.background?.resolve(context),
        handleColor: theme.foreground?.resolve(context),
      );
    }

    return _panelShell(
      context.ispectOwnedColor(theme.divider, ISpectDefaultPalette.divider),
    ).copyWith(
      surfaceColor: context.ispectOwnedColor(
        theme.background,
        ISpectDefaultPalette.background,
      ),
      handleColor: context.ispectOwnedColor(
        theme.foreground,
        ISpectDefaultPalette.foreground,
      ),
    );
  }

  DraggableActionPanelThemeData _buildDefaultActionTheme(BuildContext context) {
    final theme = context.ispectTheme;
    final materialTheme = Theme.of(context);
    final useHost = theme.useHostColors;

    final background = useHost
        ? theme.card?.resolve(context)
        : context.ispectOwnedColor(theme.card, ISpectDefaultPalette.card);
    final foreground = useHost
        ? theme.foreground?.resolve(context)
        : context.ispectOwnedColor(
            theme.foreground,
            ISpectDefaultPalette.foreground,
          );

    return _actionShapes.copyWith(
      actionBackgroundColor: background,
      actionForegroundColor: foreground,
      collapsedIconColor: foreground,
      headerStyle: materialTheme.textTheme.titleSmall?.copyWith(
        color: foreground,
      ),
      closeButtonStyle:
          DraggableActionPanelThemeData.defaults(
            materialTheme.colorScheme,
          ).closeButtonStyle?.copyWith(
            foregroundColor: foreground == null
                ? null
                : WidgetStatePropertyAll(foreground),
            shape: WidgetStatePropertyAll(_gridShape),
          ),
    );
  }

  /// The panel shell ISpect owns regardless of palette: squircle corners on
  /// every face, and a parked panel that recedes.
  ///
  DraggablePanelThemeData _panelShell(Color? border) {
    final shape = _panelShape(border, ISpectConstants.panelBorderRadius);
    return DraggablePanelThemeData(
      collapsedShape: shape,
      stashedShape: shape,
      shape: shape,
      stashedOpacity: ISpectConstants.stashedPanelOpacity,
      stashedElevation: 0,
    );
  }

  /// The grid's own corners, a step down from the panel's.
  OutlinedBorder get _gridShape => ISpectSquircle.border();

  DraggableActionPanelThemeData get _actionShapes =>
      DraggableActionPanelThemeData(
        actionShape: _gridShape,
        buttonStyle: ButtonStyle(shape: WidgetStatePropertyAll(_gridShape)),
      );

  Color _errorColor(BuildContext context) => context.ispectTheme.useHostColors
      ? Theme.of(context).colorScheme.error
      : ISpectDefaultPalette.error.pick(isDark: context.ispectIsDark)!;

  String _unseenErrorLabel(int count) =>
      count > _maxUnseenErrorLabel ? '$_maxUnseenErrorLabel+' : '$count';

  static const _maxUnseenErrorLabel = 99;

  static const _collapsedPanelIcon = Icons.zoom_out_map_rounded;

  ShapeBorder _panelShape(Color? border, double radius) =>
      ISpectSquircle.border(
        radius: radius,
        side: border == null ? BorderSide.none : BorderSide(color: border),
      );

  Future<void> _launchComposer() async {
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;

    _panelController.collapse();
    await navigator.push(HttpComposerScreen.route(model: model));
  }

  Future<void> _launchTools() async {
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;

    _panelController.collapse();
    await navigator.push(
      model.tools.rules.pausedCount > 0
          ? PausedRequestScreen.route(model: model)
          : ToolsScreen.route(model: model),
    );
  }

  @override
  bool get canOpenBugReport =>
      model.isISpectEnabled && !_bugReportController.isSending;

  @override
  bool openBugReport(ISpectLogData? about) => _showBugReport(about);

  @override
  bool markMoment(String? note) =>
      model.isISpectEnabled && _bugReportController.marks.mark(note: note);

  void _markFromPanel(BuildContext context) {
    _panelController.collapse();
    if (!markMoment(null)) return;
    unawaited(HapticFeedback.selectionClick());
    unawaited(
      ISpectToaster.showSuccessToast(
        null,
        title: context.ispectL10n.momentMarked,
        messenger: ScaffoldMessenger.maybeOf(context),
      ),
    );
  }

  bool _showBugReport(ISpectLogData? about) {
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return false;

    _panelController.collapse();
    final previous = _bugReportRoute;
    if (previous != null &&
        previous.isActive &&
        previous.navigator == navigator) {
      if (previous.isCurrent) {
        if (about != null) _bugReportController.attachAbout(about);
        return true;
      }
      navigator.removeRoute(previous);
    }
    final route = BugReportScreen.route(
      model: model,
      controller: _bugReportController,
      pixelRatio: View.of(navigator.context).devicePixelRatio,
      about: about,
    );
    _bugReportRoute = route;
    unawaited(navigator.push(route));
    return true;
  }

  Future<void> _launchPluginScreen(
    BuildContext context,
    InspectorPlugin plugin,
    ISpectOptions options,
  ) async {
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;

    final route = MaterialPageRoute<void>(
      builder: (_) => ISpectScopeController(
        model: model,
        // Use Builder so that buildScreen receives a context
        // that has ISpectScopeController as an ancestor,
        // giving plugins access to context.iSpect, context.ispectTheme, etc.
        child: Builder(
          builder: (scopeContext) => SafePluginScreen(
            pluginBuilder: (ctx) => plugin.buildScreen(ctx),
            pluginId: plugin.id,
          ),
        ),
      ),
      settings: RouteSettings(name: 'ISpect Plugin: ${plugin.id}'),
    );

    _panelController.collapse();
    await navigator.push(route);
  }

  Future<void> _launchInfospect(
    BuildContext context,
    ISpectOptions options,
  ) async {
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;

    if (_logPageController.inLoggerPage) {
      await navigator.maybePop();
      return;
    }

    final iSpect = ISpect.read(context);
    final iSpectScreen = MaterialPageRoute<dynamic>(
      builder: (_) =>
          LogsScreen(options: options, appBarTitle: iSpect.theme.pageTitle),
      settings: const RouteSettings(name: 'ISpect Screen'),
    );

    _logPageController.setInLoggerPage(isLoggerPage: true);
    _panelController.collapse();
    try {
      await navigator.push(iSpectScreen);
    } finally {
      if (mounted) {
        _logPageController.setInLoggerPage(isLoggerPage: false);
      }
    }
  }
}

class _UnseenErrorsCollapsedIcon extends StatelessWidget {
  const _UnseenErrorsCollapsedIcon({
    required this.count,
    required this.label,
    required this.color,
    required this.actionTheme,
  });

  final int count;
  final String label;
  final Color color;
  final DraggableActionPanelThemeData actionTheme;

  @override
  Widget build(BuildContext context) {
    final theme = DraggableActionPanelThemeData.resolve(context, actionTheme);
    return Center(
      child: Semantics(
        label: context.ispectL10n.errorCount(count),
        child: ExcludeSemantics(
          child: Badge(
            label: Text(label),
            backgroundColor: color,
            child: Icon(
              _ISpectBuilderState._collapsedPanelIcon,
              color: theme.collapsedIconColor,
              size: theme.collapsedIconSize,
            ),
          ),
        ),
      ),
    );
  }
}

/// Hosts ISpect's screens in a dedicated [Navigator] layered over the app.
///
/// ISpect renders its own screens (log viewer, plugins, JSON drill-downs) on
/// this navigator instead of the host app's, so its imperative push/pop never
/// depends on the host router's navigation contract. Declarative routers such
/// as `yx_navigation` override [NavigatorState.pop] in a way that rejects
/// imperatively pushed routes; isolating ISpect on its own navigator keeps it
/// working regardless of the host router and leaves the host untouched.
///
/// While no ISpect route is open the navigator holds only a transparent
/// placeholder and ignores pointers, so the app below stays fully interactive.
/// It also stays out of the semantics tree then: the placeholder route's
/// [ModalBarrier] would otherwise block the semantics of the whole app below,
/// hiding it from screen readers and UI automation such as Appium.
class _ISpectNavigationHost extends StatelessWidget {
  const _ISpectNavigationHost({
    required this.navigatorKey,
    required this.hasOverlayRoute,
    required this.routeObserver,
    required this.child,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final ValueListenable<bool> hasOverlayRoute;
  final NavigatorObserver routeObserver;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // A fresh hero scope avoids sharing the host navigator's HeroController,
    // which Flutter forbids across two navigators.
    Widget overlay = HeroControllerScope.none(
      child: ValueListenableBuilder<bool>(
        valueListenable: hasOverlayRoute,
        builder: (context, hasRoute, navigator) => ExcludeSemantics(
          excluding: !hasRoute,
          child: IgnorePointer(ignoring: !hasRoute, child: navigator),
        ),
        child: Navigator(
          key: navigatorKey,
          observers: [routeObserver],
          onGenerateInitialRoutes: (_, __) => [_PlaceholderRoute()],
        ),
      ),
    );

    // Route the system back button to the ISpect navigator, but only when a
    // Router owns it: BackButtonListener resolves Router.of and throws under a
    // plain (non-router) MaterialApp.
    if (Router.maybeOf(context) != null) {
      overlay = BackButtonListener(
        onBackButtonPressed: () async {
          final navigator = navigatorKey.currentState;
          if (navigator != null && navigator.canPop()) {
            await navigator.maybePop();
            return true;
          }
          return false;
        },
        child: overlay,
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        Positioned.fill(child: overlay),
      ],
    );
  }
}

final class _PlaceholderRoute extends PageRouteBuilder<void> {
  _PlaceholderRoute()
    : super(
        opaque: false,
        pageBuilder: (_, __, ___) => const SizedBox.shrink(),
      );
}

final class _OverlayRouteObserver extends NavigatorObserver {
  _OverlayRouteObserver(this._hasOverlayRoute);

  final ValueNotifier<bool> _hasOverlayRoute;
  int _overlayRouteCount = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _updateCount(_weight(route));

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _updateCount(-_weight(route));

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _updateCount(-_weight(route));

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _updateCount(_weight(newRoute) - _weight(oldRoute));

  int _weight(Route<dynamic>? route) =>
      route == null || route is _PlaceholderRoute ? 0 : 1;

  void _updateCount(int delta) {
    _overlayRouteCount += delta;
    _hasOverlayRoute.value = _overlayRouteCount > 0;
  }
}
