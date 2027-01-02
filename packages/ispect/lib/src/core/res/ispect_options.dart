import 'dart:async';

import 'package:collection/collection.dart';
import 'package:draggable_panel/draggable_panel.dart';
import 'package:ispect/src/common/models/action_item.dart';
import 'package:ispect/src/common/models/ispect_control.dart';
import 'package:ispect/src/common/models/ispect_report_field.dart';
import 'package:ispect/src/common/plugins/inspector_plugin.dart';
import 'package:ispect/src/common/widgets/builder/data_builder.dart';
import 'package:ispect/src/core/res/ispect_callbacks.dart';
import 'package:ispect/src/core/res/ispect_panel.dart';
import 'package:ispect/src/features/bug_report/store/ispect_report_store.dart';
import 'package:ispectify/ispectify.dart';
import 'package:material_ui/material_ui.dart';

/// A configuration class for `ISpect`, defining various options including locale settings,
/// feature toggles, action items, and panel configurations.
///
/// This class allows customization of `ISpect` through parameters such as:
/// - Language settings (`locale`).
/// - Feature toggles (`isLogPageEnabled`, `isPerformanceEnabled`, etc.).
/// - Action items (`actionItems`).
/// - Custom panel items (`panelItems`).
/// - Additional panel buttons (`panelButtons`).
/// - Custom log card builder (`logBuilder`).
///
/// ### Example Usage:
/// ```dart
/// final options = ISpectOptions(
///   locale: const Locale('en'),
///   isLogPageEnabled: true,
///   isPerformanceEnabled: false,
///   actionItems: [
///     ISpectActionItem(
///       title: 'Clear Logs',
///       icon: Icons.clear_all,
///       onTap: (context) => clearLogs(),
///     ),
///   ],
///   panelItems: [
///     PanelAction(
///       icon: Icons.bug_report,
///       badge: PanelBadge.dot(),
///       onPressed: showBugReport,
///     ),
///   ],
///   panelButtons: [
///     PanelActionButton(
///       icon: Icons.settings,
///       label: 'Settings',
///       onPressed: openSettings,
///     ),
///   ],
/// );
/// ```
@immutable
final class ISpectOptions {
  const ISpectOptions({
    this.locale = const Locale('en'),
    this.observer,
    this.isLogPageEnabled = true,
    this.isPerformanceEnabled = true,
    this.enableJankLogging = false,
    this.severeJankFactor = 2.0,
    this.isInspectorEnabled = true,
    this.isColorPickerEnabled = true,
    this.actionItems = const [],
    this.panelItems = const [],
    this.panelButtons = const [],
    this.panelBuilder,
    this.plugins = const [],
    this.logBuilder,
    this.onShare,
    this.onSendReport,
    this.reportDestination,
    this.reportFields = const [],
    this.reportStore,
    this.onOpenFile,
    this.onLoadLogContent,
    this.onSettingsChanged,
    this.initialSettings,
    this.metadataProvider,
    this.onPickComposerFile,
    this.recordUserActions = false,
    this.recordScreen = false,
    this.displayOverrides = false,
    this.controls = const [],
    this.storages = const [],
    this.onOpenLink,
    this.launchEnds,
    this.nativeLogs,
  });

  /// The locale setting for `ISpect`, defining the language and region preferences.
  ///
  /// Defaults to `Locale('en')`.
  final Locale locale;

  /// A navigator observer to track navigation events within the app.
  final NavigatorObserver? observer;

  /// Controls visibility of the log viewer page.
  ///
  /// When `true`, the log page will be available in the ISpect interface.
  /// Defaults to `true`.
  final bool isLogPageEnabled;

  /// Controls visibility of performance monitoring tools.
  ///
  /// When `true`, performance monitoring features will be available.
  /// Defaults to `true`.
  final bool isPerformanceEnabled;

  /// Routes frames where `totalSpan > target × severeJankFactor` through
  /// [`ISpect.logger`](ISpect.logger) under [`performanceCategory`]. Off by
  /// default to avoid log spam; enable when you want jank entries in the log
  /// viewer.
  final bool enableJankLogging;

  /// Multiplier applied to the frame-time budget when deciding whether a
  /// frame counts as severe jank. `2.0` matches "visible hitch" on 60Hz.
  /// Ignored unless [enableJankLogging] is `true`.
  final double severeJankFactor;

  /// Controls visibility of the widget inspector.
  ///
  /// When `true`, the widget inspector will be available for debugging UI.
  /// Defaults to `true`.
  final bool isInspectorEnabled;

  /// Controls visibility of the color picker tool.
  ///
  /// When `true`, the color picker utility will be available.
  /// Defaults to `true`.
  final bool isColorPickerEnabled;

  /// A list of custom action items that can be triggered in `ISpect`.
  ///
  /// Each action item contains:
  /// - `title`: The display name of the action
  /// - `icon`: The icon representing the action
  /// - `onTap`: A callback function triggered when the action is executed
  ///
  /// This typically includes debugging, logging, or inspection actions.
  final List<ISpectActionItem> actionItems;

  /// A list of panel items displayed in the `ISpect` interface.
  ///
  /// Each panel item is a `PanelAction` with the following properties:
  /// - `icon`: The icon representing the panel item
  /// - `label`: An optional caption shown under the icon
  /// - `badge`: An optional `PanelBadge` drawn over the icon
  /// - `onPressed`: A callback function triggered when the item is tapped
  final List<PanelAction> panelItems;

  /// A list of panel buttons for additional controls in the `ISpect` interface.
  ///
  /// Each panel button is a `PanelActionButton` with the following properties:
  /// - `icon`: The button's icon
  /// - `label`: The text label displayed for the button
  /// - `onPressed`: A callback function triggered when the button is tapped
  final List<PanelActionButton> panelButtons;

  /// Builds the entire draggable diagnostics panel, replacing ISpect's default
  /// `DraggableActionPanel`.
  ///
  /// ISpect still assembles the actions (built-in tools + [panelItems] +
  /// plugins), [panelButtons], the controller, and the default themes, and
  /// hands them to the builder via [ISpectPanelData]. Return any panel you
  /// like - every `draggable_panel` parameter (builders, motion, behavior
  /// flags, placement, sizing) is available here, including ones added in
  /// future `draggable_panel` releases, without ISpect forwarding each one.
  ///
  /// ```dart
  /// ISpectOptions(
  ///   panelBuilder: (context, data) => DraggableActionPanel(
  ///     controller: data.controller,
  ///     visible: data.isVisible,
  ///     actions: data.actions,
  ///     buttons: data.buttons,
  ///     theme: data.theme.copyWith(
  ///       expandedExtent: const PanelExtent.fixed(Size(280, 320)),
  ///     ),
  ///     actionTheme: data.actionTheme,
  ///     child: data.child,
  ///   ),
  /// )
  /// ```
  final ISpectPanelBuilder? panelBuilder;

  /// A list of plugins that extend the inspector panel with custom screens.
  ///
  /// Each plugin provides an icon, title, and screen that will be added
  /// to the draggable panel. Plugins also support lifecycle hooks
  /// ([InspectorPlugin.onInit] and [InspectorPlugin.onDispose]).
  final List<InspectorPlugin> plugins;

  /// Custom builder for log card widget. If null, uses default card.
  ///
  /// When provided, completely replaces the default log card rendering
  /// in both mobile and desktop layouts.
  ///
  /// Example:
  /// ```dart
  /// ISpectOptions(
  ///   logBuilder: (context, log) => MyCustomLogCard(log: log),
  /// )
  /// ```
  final ISpectLogDataBuilder? logBuilder;

  /// Custom handler for share actions triggered inside ISpect.
  ///
  /// When provided, built-in share buttons delegate to this callback instead of
  /// relying on external packages. If omitted, share-related UI is hidden.
  final ISpectShareCallback? onShare;

  /// Sends a bug report from its form, for example to GitLab or Jira.
  ///
  /// The form offers it next to [onShare], on a button that names
  /// [reportDestination].
  final ISpectSendReportCallback? onSendReport;

  /// Where [onSendReport] sends a report, for example `Jira`.
  ///
  /// The button reads "Send to Jira" then, and "Send to tracker" without it.
  final String? reportDestination;

  /// The fields that the bug report form asks for besides its own, for example
  /// the severity or a ticket number.
  ///
  /// The first 20 with different ids are shown.
  final List<ISpectReportField> reportFields;

  /// Keeps the draft of a bug report over a restart, and the reports that
  /// [onSendReport] could not send, until the tester sends them again.
  ///
  /// Without it, which is the default, nothing of a draft or an unsent report
  /// is written to disk. The entries are redacted, hold at most five reports
  /// and are deleted after seven days, when ISpect starts or the form opens.
  /// [ISpectFileReportStore] keeps them in files:
  /// ```dart
  /// final reportStore = ISpectFileReportStore();
  ///
  /// ISpectOptions(reportStore: reportStore)
  /// ```
  ///
  /// Create the store once and not in a `build` method, since another store is
  /// loaded again.
  ///
  /// Not called without `ISPECT_ENABLED`.
  final ISpectReportStore? reportStore;

  /// Custom handler for file opening actions triggered inside ISpect.
  ///
  /// When provided, locations that previously relied on external packages will
  /// call this callback with a file system path. UI that requires it is hidden
  /// when no callback is supplied.
  final ISpectOpenFileCallback? onOpenFile;

  /// Custom loader invoked when the log viewer needs raw content from a file.
  ///
  /// When omitted, ISpect relies solely on the paste flow. Return `null` to
  /// cancel the loading operation without showing an error.
  final ISpectLoadLogContentCallback? onLoadLogContent;

  /// Called when ISpect settings change (logger options, enabled log types, etc.).
  ///
  /// Use this callback to persist settings to local storage and restore them
  /// on next app launch.
  ///
  /// Example:
  /// ```dart
  /// onSettingsChanged: (settings) async {
  ///   final prefs = await SharedPreferences.getInstance();
  ///   await prefs.setString('ispect_settings', jsonEncode(settings.toJson()));
  /// },
  /// ```
  final ISpectSettingsChangedCallback? onSettingsChanged;

  /// Initial settings state to restore from local storage.
  ///
  /// Use this to restore previously saved settings when initializing ISpect.
  ///
  /// Example:
  /// ```dart
  /// final prefs = await SharedPreferences.getInstance();
  /// final settingsJson = prefs.getString('ispect_settings');
  /// final initialSettings = settingsJson != null
  ///     ? ISpectSettingsState.fromJson(jsonDecode(settingsJson))
  ///     : null;
  ///
  /// ISpect.init(
  ///   options: ISpectOptions(
  ///     initialSettings: initialSettings,
  ///     onSettingsChanged: (settings) async {
  ///       await prefs.setString('ispect_settings', jsonEncode(settings.toJson()));
  ///     },
  ///   ),
  /// );
  /// ```
  final ISpectSettingsState? initialSettings;

  /// Supplies environment metadata (app version, device, OS, …) embedded into
  /// the header of exported/shared log files.
  ///
  /// When omitted, exports carry no environment metadata. ISpect never
  /// collects these values itself - the host app provides them, keeping
  /// `package_info_plus`/`device_info_plus` out of ISpect's dependencies.
  final ISpectMetadataProvider? metadataProvider;

  /// Supplies files for multipart bodies in the HTTP composer.
  ///
  /// When omitted, the composer still supports multipart text fields but hides
  /// the "attach file" control, so no file-picker dependency is required.
  final ISpectComposerFilePicker? onPickComposerFile;

  /// Records the host app's taps, long presses, moves to the background and
  /// back to the foreground, and memory pressure as log entries.
  ///
  /// A tap entry names the widget type, the route and a string `ValueKey` or
  /// `Semantics.identifier` that looks written by a developer. Labels, entered
  /// text and coordinates are never recorded. Off by default.
  final bool recordUserActions;

  /// Keeps a short replay of the host screen in memory for bug reports.
  ///
  /// Text, images and custom painting are masked while a frame is recorded. At
  /// most one frame per second is taken, only when the app draws, and recording
  /// slows down or stops on a device where a frame is expensive. Off by
  /// default.
  final bool recordScreen;

  /// Lets ISpect change the app's text size, theme, text direction, bold text
  /// and reduced motion from the Tools screen.
  ///
  /// The ISpect screens are not affected, and turning this off drops every
  /// override. Off by default.
  final bool displayOverrides;

  /// The flags, values and actions of the app that the Tools screen offers.
  ///
  /// The callbacks are not called without `ISPECT_ENABLED`.
  final List<ISpectControl> controls;

  /// The key-value storages of the app that the Tools screen lets a tester
  /// browse.
  ///
  /// Their methods are not called without `ISPECT_ENABLED`.
  final List<ISpectStorage> storages;

  /// Opens a link that a tester enters on the Tools screen, which offers links
  /// only when this is set.
  ///
  /// The ISpect screens are closed first. Not called without `ISPECT_ENABLED`.
  final FutureOr<void> Function(Uri link)? onOpenLink;

  /// Knows how earlier launches ended, so that the Sessions screen can show
  /// why the last one did, and the bug report form can report it when it
  /// crashed or hung.
  ///
  /// Create it once and not in a `build` method, since another source is asked
  /// again. Not called without `ISPECT_ENABLED`.
  final LaunchEndSource? launchEnds;

  /// Captures what native code of the app writes to its log. The Tools screen
  /// lets a tester turn it on.
  ///
  /// Not called without `ISPECT_ENABLED`.
  final NativeLogSource? nativeLogs;

  /// Creates a new `ISpectOptions` instance with updated values while retaining
  /// existing ones where not specified.
  ///
  /// All parameters are optional and when provided will override the corresponding
  /// values in the current instance.
  ///
  /// ### Example Usage:
  /// ```dart
  /// final updatedOptions = options.copyWith(
  ///   locale: const Locale('es'),
  ///   isLogPageEnabled: false,
  /// );
  /// ```
  ISpectOptions copyWith({
    Locale? locale,
    NavigatorObserver? observer,
    bool? isLogPageEnabled,
    bool? isPerformanceEnabled,
    bool? enableJankLogging,
    double? severeJankFactor,
    bool? isInspectorEnabled,
    bool? isColorPickerEnabled,
    List<ISpectActionItem>? actionItems,
    List<PanelAction>? panelItems,
    List<PanelActionButton>? panelButtons,
    ISpectPanelBuilder? panelBuilder,
    List<InspectorPlugin>? plugins,
    ISpectLogDataBuilder? logBuilder,
    ISpectShareCallback? onShare,
    ISpectSendReportCallback? onSendReport,
    String? reportDestination,
    List<ISpectReportField>? reportFields,
    ISpectReportStore? reportStore,
    ISpectOpenFileCallback? onOpenFile,
    ISpectLoadLogContentCallback? onLoadLogContent,
    ISpectSettingsChangedCallback? onSettingsChanged,
    ISpectSettingsState? initialSettings,
    ISpectMetadataProvider? metadataProvider,
    ISpectComposerFilePicker? onPickComposerFile,
    bool? recordUserActions,
    bool? recordScreen,
    bool? displayOverrides,
    List<ISpectControl>? controls,
    List<ISpectStorage>? storages,
    FutureOr<void> Function(Uri link)? onOpenLink,
    LaunchEndSource? launchEnds,
    NativeLogSource? nativeLogs,
  }) => ISpectOptions(
    locale: locale ?? this.locale,
    observer: observer ?? this.observer,
    isLogPageEnabled: isLogPageEnabled ?? this.isLogPageEnabled,
    isPerformanceEnabled: isPerformanceEnabled ?? this.isPerformanceEnabled,
    enableJankLogging: enableJankLogging ?? this.enableJankLogging,
    severeJankFactor: severeJankFactor ?? this.severeJankFactor,
    isInspectorEnabled: isInspectorEnabled ?? this.isInspectorEnabled,
    isColorPickerEnabled: isColorPickerEnabled ?? this.isColorPickerEnabled,
    actionItems: actionItems ?? this.actionItems,
    panelItems: panelItems ?? this.panelItems,
    panelButtons: panelButtons ?? this.panelButtons,
    panelBuilder: panelBuilder ?? this.panelBuilder,
    plugins: plugins ?? this.plugins,
    logBuilder: logBuilder ?? this.logBuilder,
    onShare: onShare ?? this.onShare,
    onSendReport: onSendReport ?? this.onSendReport,
    reportDestination: reportDestination ?? this.reportDestination,
    reportFields: reportFields ?? this.reportFields,
    reportStore: reportStore ?? this.reportStore,
    onOpenFile: onOpenFile ?? this.onOpenFile,
    onLoadLogContent: onLoadLogContent ?? this.onLoadLogContent,
    onSettingsChanged: onSettingsChanged ?? this.onSettingsChanged,
    initialSettings: initialSettings ?? this.initialSettings,
    metadataProvider: metadataProvider ?? this.metadataProvider,
    onPickComposerFile: onPickComposerFile ?? this.onPickComposerFile,
    recordUserActions: recordUserActions ?? this.recordUserActions,
    recordScreen: recordScreen ?? this.recordScreen,
    displayOverrides: displayOverrides ?? this.displayOverrides,
    controls: controls ?? this.controls,
    storages: storages ?? this.storages,
    onOpenLink: onOpenLink ?? this.onOpenLink,
    launchEnds: launchEnds ?? this.launchEnds,
    nativeLogs: nativeLogs ?? this.nativeLogs,
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final listEquals = const DeepCollectionEquality().equals;

    return other is ISpectOptions &&
        other.locale == locale &&
        other.observer == observer &&
        other.isLogPageEnabled == isLogPageEnabled &&
        other.isPerformanceEnabled == isPerformanceEnabled &&
        other.enableJankLogging == enableJankLogging &&
        other.severeJankFactor == severeJankFactor &&
        other.isInspectorEnabled == isInspectorEnabled &&
        other.isColorPickerEnabled == isColorPickerEnabled &&
        listEquals(other.actionItems, actionItems) &&
        listEquals(other.panelItems, panelItems) &&
        listEquals(other.panelButtons, panelButtons) &&
        other.panelBuilder == panelBuilder &&
        listEquals(other.plugins, plugins) &&
        other.logBuilder == logBuilder &&
        other.onShare == onShare &&
        other.onSendReport == onSendReport &&
        other.reportDestination == reportDestination &&
        listEquals(other.reportFields, reportFields) &&
        other.reportStore == reportStore &&
        other.onOpenFile == onOpenFile &&
        other.onLoadLogContent == onLoadLogContent &&
        other.onSettingsChanged == onSettingsChanged &&
        other.initialSettings == initialSettings &&
        other.metadataProvider == metadataProvider &&
        other.onPickComposerFile == onPickComposerFile &&
        other.recordUserActions == recordUserActions &&
        other.recordScreen == recordScreen &&
        other.displayOverrides == displayOverrides &&
        listEquals(other.controls, controls) &&
        listEquals(other.storages, storages) &&
        other.onOpenLink == onOpenLink &&
        other.launchEnds == launchEnds &&
        other.nativeLogs == nativeLogs;
  }

  static const _deepEquality = DeepCollectionEquality();

  @override
  int get hashCode => Object.hashAll([
    locale,
    observer,
    isLogPageEnabled,
    isPerformanceEnabled,
    enableJankLogging,
    severeJankFactor,
    isInspectorEnabled,
    isColorPickerEnabled,
    _deepEquality.hash(actionItems),
    _deepEquality.hash(panelItems),
    _deepEquality.hash(panelButtons),
    panelBuilder,
    _deepEquality.hash(plugins),
    logBuilder,
    onShare,
    onSendReport,
    reportDestination,
    _deepEquality.hash(reportFields),
    reportStore,
    onOpenFile,
    onLoadLogContent,
    onSettingsChanged,
    initialSettings,
    metadataProvider,
    onPickComposerFile,
    recordUserActions,
    recordScreen,
    displayOverrides,
    _deepEquality.hash(controls),
    _deepEquality.hash(storages),
    onOpenLink,
    launchEnds,
    nativeLogs,
  ]);

  @override
  String toString() =>
      '''ISpectOptions(
      locale: $locale,
      observer: $observer,
      isLogPageEnabled: $isLogPageEnabled,
      isPerformanceEnabled: $isPerformanceEnabled,
      enableJankLogging: $enableJankLogging,
      severeJankFactor: $severeJankFactor,
      isInspectorEnabled: $isInspectorEnabled,
      isColorPickerEnabled: $isColorPickerEnabled,
      actionItems: $actionItems,
      panelItems: $panelItems,
      panelButtons: $panelButtons,
      panelBuilder: $panelBuilder,
      plugins: $plugins,
      logBuilder: $logBuilder,
      onShare: $onShare,
      onSendReport: $onSendReport,
      reportDestination: $reportDestination,
      reportFields: ${reportFields.length},
      reportStore: $reportStore,
      onOpenFile: $onOpenFile,
      onLoadLogContent: $onLoadLogContent,
      onSettingsChanged: $onSettingsChanged,
      initialSettings: $initialSettings,
      metadataProvider: $metadataProvider,
      onPickComposerFile: $onPickComposerFile,
      recordUserActions: $recordUserActions,
      recordScreen: $recordScreen,
      displayOverrides: $displayOverrides,
      controls: ${controls.length},
      storages: ${storages.length},
      onOpenLink: $onOpenLink,
      launchEnds: $launchEnds,
      nativeLogs: $nativeLogs,
      )''';
}
