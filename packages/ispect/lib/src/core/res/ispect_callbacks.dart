import 'dart:async';
import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter/widgets.dart';
import 'package:ispect/src/common/models/ispect_report_request.dart';
import 'package:ispectify/ispectify.dart';

/// Invoked when the user shares logs from the inspector panel.
///
/// Implementations typically hand [request] to `share_plus` or a platform
/// share sheet. A bug report comes with its session file first, followed by its
/// masked pictures as PNG files.
typedef ISpectShareCallback = Future<void> Function(ISpectShareRequest request);

/// Sends a bug report to a tracker or a server.
///
/// Called when a tester presses "Send to tracker" in the bug report form, which
/// `ISpectOptions.reportDestination` renames. Every field of
/// [request] is redacted. It works on web. Nothing is written to disk unless
/// `ISpectOptions.reportStore` is set and the tester presses "Send later".
///
/// Return a link to the ticket or its key to show it to the tester, or null.
/// Throw to report a failure: the tester is told that the report was not sent
/// and the draft is kept. A future that takes more than two minutes counts as
/// a failure, although the ticket may still be created. Write
/// [ISpectReportRequest.id] into the ticket and look for it first, so that
/// sending again does not create a second one.
typedef ISpectSendReportCallback =
    Future<String?> Function(ISpectReportRequest request);

/// Invoked when the user taps an exported log file path in the viewer.
///
/// Implementations typically open the file with `open_file` or similar.
typedef ISpectOpenFileCallback = Future<void> Function(String path);

/// Invoked when the log viewer needs to load log content from an external
/// source (file picker, clipboard, URL, etc.).
///
/// Return the raw log content as a string, or `null` if the user cancelled.
typedef ISpectLoadLogContentCallback =
    Future<String?> Function(BuildContext context);

/// Supplies environment metadata embedded into exported log files.
///
/// Called when the user exports/shares logs. The host app returns app/device
/// details it already has access to (e.g. from `package_info_plus`,
/// `device_info_plus`, or `--dart-define` constants); ISpect itself never
/// collects them. Resolution may be asynchronous.
///
/// Example:
/// ```dart
/// metadataProvider: () async {
///   final info = await PackageInfo.fromPlatform();
///   return ISpectMetadata(
///     appName: info.appName,
///     appVersion: info.version,
///     buildNumber: info.buildNumber,
///   );
/// },
/// ```
typedef ISpectMetadataProvider = FutureOr<ISpectMetadata> Function();

/// Called when ISpect settings change (logger options, enabled log types, etc.).
///
/// Use this callback to persist settings to local storage and restore them
/// on next app launch.
///
/// Example:
/// ```dart
/// onSettingsChanged: (settings) async {
///   await storage.write('ispect_settings', settings.toJson());
/// },
/// ```
typedef ISpectSettingsChangedCallback =
    void Function(ISpectSettingsState settings);

/// Supplies a file for a composed multipart request in the HTTP composer.
///
/// ISpect never touches the filesystem itself; the host app wires its own
/// picker (`file_picker`, `image_picker`, …) and returns the bytes, keeping
/// those plugins out of ISpect's dependencies. Returns `null` when the user
/// cancels. The composer's "attach file" control is hidden when this is unset.
typedef ISpectComposerFilePicker = Future<ComposerPickedFile?> Function();

/// Mirrors `ISpectLoggerOptions.maxHistoryItems` default.
const int kDefaultMaxHistoryItems = 10000;

/// Mirrors `ISpectLoggerOptions.logTruncateLength` default
/// (`kDefaultStringTruncateLimit`).
const int kDefaultLogTruncateLength = 10000;

/// Snapshot of every runtime-configurable ISpect setting exposed in the
/// Settings sheet. Serialized via [toJson] and restored on app restart
/// through `ISpectOptions.initialSettings`.
@immutable
final class ISpectSettingsState {
  const ISpectSettingsState({
    required this.enabled,
    required this.useConsoleLogs,
    required this.useHistory,
    this.forwardErrorToConsole = false,
    this.maxHistoryItems = kDefaultMaxHistoryItems,
    this.logTruncateLength = kDefaultLogTruncateLength,
    this.captureMode = DiagnosticCaptureMode.balanced,
    this.resourceLimits = DiagnosticResourceLimits.balanced,
    this.processingPolicy = DiagnosticProcessingPolicy.balanced,
    this.disabledLogTypes = const {},
    this.expandedLogs = false,
    this.isLogOrderReversed = true,
    this.groupHttpLogs = true,
    this.groupRepeatedLogs = true,
    this.useRelativeTime = false,
    this.compactNetworkUrls = true,
    this.isLogPageEnabled = true,
    this.isPerformanceEnabled = true,
    this.isInspectorEnabled = true,
    this.isColorPickerEnabled = true,
  }) : assert(maxHistoryItems >= 0, 'maxHistoryItems must be non-negative'),
       assert(logTruncateLength >= 0, 'logTruncateLength must be non-negative');

  factory ISpectSettingsState.fromMap(Map<String, dynamic> map) {
    T cast<T>(String k) => map[k] is T
        ? map[k] as T
        : throw ArgumentError('Invalid $k: expected $T.');
    const d = ISpectSettingsState(
      enabled: true,
      useConsoleLogs: true,
      useHistory: true,
    );
    return ISpectSettingsState(
      enabled: cast<bool?>('enabled') ?? d.enabled,
      useConsoleLogs: cast<bool?>('use_console_logs') ?? d.useConsoleLogs,
      useHistory: cast<bool?>('use_history') ?? d.useHistory,
      forwardErrorToConsole:
          cast<bool?>('forward_error_to_console') ?? d.forwardErrorToConsole,
      maxHistoryItems: _requireNonNegative(
        cast<int?>('max_history_items') ?? d.maxHistoryItems,
        'max_history_items',
      ),
      logTruncateLength: _requireNonNegative(
        cast<int?>('log_truncate_length') ?? d.logTruncateLength,
        'log_truncate_length',
      ),
      captureMode: _captureModeFromMap(map['capture_mode']),
      resourceLimits: _resourceLimitsFromMap(map['resource_limits']),
      processingPolicy: _processingPolicyFromMap(map['processing_policy']),
      disabledLogTypes: Set<String>.from(
        cast<Iterable<dynamic>?>('disabled_log_types') ?? const <String>{},
      ),
      expandedLogs: cast<bool?>('expanded_logs') ?? d.expandedLogs,
      isLogOrderReversed:
          cast<bool?>('is_log_order_reversed') ?? d.isLogOrderReversed,
      groupHttpLogs: cast<bool?>('group_http_logs') ?? d.groupHttpLogs,
      groupRepeatedLogs:
          cast<bool?>('group_repeated_logs') ?? d.groupRepeatedLogs,
      useRelativeTime: cast<bool?>('use_relative_time') ?? d.useRelativeTime,
      compactNetworkUrls:
          cast<bool?>('compact_network_urls') ?? d.compactNetworkUrls,
      isLogPageEnabled:
          cast<bool?>('is_log_page_enabled') ?? d.isLogPageEnabled,
      isPerformanceEnabled:
          cast<bool?>('is_performance_enabled') ?? d.isPerformanceEnabled,
      isInspectorEnabled:
          cast<bool?>('is_inspector_enabled') ?? d.isInspectorEnabled,
      isColorPickerEnabled:
          cast<bool?>('is_color_picker_enabled') ?? d.isColorPickerEnabled,
    )..validate();
  }

  factory ISpectSettingsState.fromJson(String source) =>
      ISpectSettingsState.fromMap(json.decode(source) as Map<String, dynamic>);

  final bool enabled;
  final bool useConsoleLogs;
  final bool useHistory;

  /// Forwards `error` and `stackTrace` to `dart:developer.log`, surfacing
  /// them separately in DevTools/IDE consoles at the cost of duplication
  /// in plain-text terminals.
  final bool forwardErrorToConsole;

  final int maxHistoryItems;
  final int logTruncateLength;

  /// Whether capture may invoke guarded application-defined formatters.
  final DiagnosticCaptureMode captureMode;

  /// Resource budgets used across capture, viewer, import, and export.
  final DiagnosticResourceLimits resourceLimits;

  /// Cooperative scheduling used by search, import, and export.
  final DiagnosticProcessingPolicy processingPolicy;

  /// Disabled [ISpectLogType.key] values. Empty set means "all enabled".
  final Set<String> disabledLogTypes;

  final bool expandedLogs;
  final bool isLogOrderReversed;
  final bool groupHttpLogs;

  /// Shows identical logs, or identical successful `GET` and `HEAD` requests,
  /// that follow each other as one row with a count.
  final bool groupRepeatedLogs;
  final bool useRelativeTime;

  /// Renders network transaction rows with only the path and query, dropping
  /// the shared scheme and host so the endpoint is visible without expanding.
  final bool compactNetworkUrls;

  final bool isLogPageEnabled;
  final bool isPerformanceEnabled;
  final bool isInspectorEnabled;
  final bool isColorPickerEnabled;

  bool isLogTypeEnabled(String logTypeKey) =>
      !disabledLogTypes.contains(logTypeKey);

  /// Throws [ArgumentError] when persisted settings are unsafe.
  void validate() {
    _requireNonNegative(maxHistoryItems, 'maxHistoryItems');
    _requireNonNegative(logTruncateLength, 'logTruncateLength');
    resourceLimits.validate();
    processingPolicy.validate();
  }

  ISpectSettingsState copyWith({
    bool? enabled,
    bool? useConsoleLogs,
    bool? useHistory,
    bool? forwardErrorToConsole,
    int? maxHistoryItems,
    int? logTruncateLength,
    DiagnosticCaptureMode? captureMode,
    DiagnosticResourceLimits? resourceLimits,
    DiagnosticProcessingPolicy? processingPolicy,
    Set<String>? disabledLogTypes,
    bool? expandedLogs,
    bool? isLogOrderReversed,
    bool? groupHttpLogs,
    bool? groupRepeatedLogs,
    bool? useRelativeTime,
    bool? compactNetworkUrls,
    bool? isLogPageEnabled,
    bool? isPerformanceEnabled,
    bool? isInspectorEnabled,
    bool? isColorPickerEnabled,
  }) => ISpectSettingsState(
    enabled: enabled ?? this.enabled,
    useConsoleLogs: useConsoleLogs ?? this.useConsoleLogs,
    useHistory: useHistory ?? this.useHistory,
    forwardErrorToConsole: forwardErrorToConsole ?? this.forwardErrorToConsole,
    maxHistoryItems: maxHistoryItems ?? this.maxHistoryItems,
    logTruncateLength: logTruncateLength ?? this.logTruncateLength,
    captureMode: captureMode ?? this.captureMode,
    resourceLimits: resourceLimits ?? this.resourceLimits,
    processingPolicy: processingPolicy ?? this.processingPolicy,
    disabledLogTypes: disabledLogTypes ?? this.disabledLogTypes,
    expandedLogs: expandedLogs ?? this.expandedLogs,
    isLogOrderReversed: isLogOrderReversed ?? this.isLogOrderReversed,
    groupHttpLogs: groupHttpLogs ?? this.groupHttpLogs,
    groupRepeatedLogs: groupRepeatedLogs ?? this.groupRepeatedLogs,
    useRelativeTime: useRelativeTime ?? this.useRelativeTime,
    compactNetworkUrls: compactNetworkUrls ?? this.compactNetworkUrls,
    isLogPageEnabled: isLogPageEnabled ?? this.isLogPageEnabled,
    isPerformanceEnabled: isPerformanceEnabled ?? this.isPerformanceEnabled,
    isInspectorEnabled: isInspectorEnabled ?? this.isInspectorEnabled,
    isColorPickerEnabled: isColorPickerEnabled ?? this.isColorPickerEnabled,
  );

  Map<String, dynamic> toMap() => {
    'enabled': enabled,
    'use_console_logs': useConsoleLogs,
    'use_history': useHistory,
    'forward_error_to_console': forwardErrorToConsole,
    'max_history_items': maxHistoryItems,
    'log_truncate_length': logTruncateLength,
    'capture_mode': captureMode.name,
    'resource_limits': resourceLimits.toMap(),
    'processing_policy': processingPolicy.toMap(),
    'disabled_log_types': disabledLogTypes.toList(growable: false),
    'expanded_logs': expandedLogs,
    'is_log_order_reversed': isLogOrderReversed,
    'group_http_logs': groupHttpLogs,
    'group_repeated_logs': groupRepeatedLogs,
    'use_relative_time': useRelativeTime,
    'compact_network_urls': compactNetworkUrls,
    'is_log_page_enabled': isLogPageEnabled,
    'is_performance_enabled': isPerformanceEnabled,
    'is_inspector_enabled': isInspectorEnabled,
    'is_color_picker_enabled': isColorPickerEnabled,
  };

  String toJson() => json.encode(toMap());

  @override
  String toString() =>
      '''ISpectSettingsState(
      enabled: $enabled,
      useConsoleLogs: $useConsoleLogs,
      useHistory: $useHistory,
      forwardErrorToConsole: $forwardErrorToConsole,
      maxHistoryItems: $maxHistoryItems,
      logTruncateLength: $logTruncateLength,
      captureMode: $captureMode,
      resourceLimits: $resourceLimits,
      processingPolicy: $processingPolicy,
      disabledLogTypes: $disabledLogTypes,
      expandedLogs: $expandedLogs,
      isLogOrderReversed: $isLogOrderReversed,
      groupHttpLogs: $groupHttpLogs,
      groupRepeatedLogs: $groupRepeatedLogs,
      useRelativeTime: $useRelativeTime,
      compactNetworkUrls: $compactNetworkUrls,
      isLogPageEnabled: $isLogPageEnabled,
      isPerformanceEnabled: $isPerformanceEnabled,
      isInspectorEnabled: $isInspectorEnabled,
      isColorPickerEnabled: $isColorPickerEnabled
      )''';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final setEquals = const DeepCollectionEquality().equals;

    return other is ISpectSettingsState &&
        other.enabled == enabled &&
        other.useConsoleLogs == useConsoleLogs &&
        other.useHistory == useHistory &&
        other.forwardErrorToConsole == forwardErrorToConsole &&
        other.maxHistoryItems == maxHistoryItems &&
        other.logTruncateLength == logTruncateLength &&
        other.captureMode == captureMode &&
        other.resourceLimits == resourceLimits &&
        other.processingPolicy == processingPolicy &&
        setEquals(other.disabledLogTypes, disabledLogTypes) &&
        other.expandedLogs == expandedLogs &&
        other.isLogOrderReversed == isLogOrderReversed &&
        other.groupHttpLogs == groupHttpLogs &&
        other.groupRepeatedLogs == groupRepeatedLogs &&
        other.useRelativeTime == useRelativeTime &&
        other.compactNetworkUrls == compactNetworkUrls &&
        other.isLogPageEnabled == isLogPageEnabled &&
        other.isPerformanceEnabled == isPerformanceEnabled &&
        other.isInspectorEnabled == isInspectorEnabled &&
        other.isColorPickerEnabled == isColorPickerEnabled;
  }

  @override
  int get hashCode => Object.hashAll([
    enabled,
    useConsoleLogs,
    useHistory,
    forwardErrorToConsole,
    maxHistoryItems,
    logTruncateLength,
    captureMode,
    resourceLimits,
    processingPolicy,
    const DeepCollectionEquality().hash(disabledLogTypes),
    expandedLogs,
    isLogOrderReversed,
    groupHttpLogs,
    groupRepeatedLogs,
    useRelativeTime,
    compactNetworkUrls,
    isLogPageEnabled,
    isPerformanceEnabled,
    isInspectorEnabled,
    isColorPickerEnabled,
  ]);
}

DiagnosticResourceLimits _resourceLimitsFromMap(Object? value) {
  if (value == null) return DiagnosticResourceLimits.balanced;
  if (value is! Map<Object?, Object?>) {
    throw ArgumentError.value(value, 'resource_limits', 'must be a map');
  }
  return DiagnosticResourceLimits.fromMap(
    value.map((key, value) => MapEntry(key.toString(), value)),
  );
}

DiagnosticCaptureMode _captureModeFromMap(Object? value) {
  if (value == null) return DiagnosticCaptureMode.balanced;
  if (value == DiagnosticCaptureMode.balanced.name) {
    return DiagnosticCaptureMode.balanced;
  }
  if (value == DiagnosticCaptureMode.strict.name) {
    return DiagnosticCaptureMode.strict;
  }
  throw ArgumentError.value(value, 'capture_mode', 'is not supported');
}

DiagnosticProcessingPolicy _processingPolicyFromMap(Object? value) {
  if (value == null) return DiagnosticProcessingPolicy.balanced;
  if (value is! Map<Object?, Object?>) {
    throw ArgumentError.value(value, 'processing_policy', 'must be a map');
  }
  return DiagnosticProcessingPolicy.fromMap(
    value.map((key, value) => MapEntry(key.toString(), value)),
  );
}

int _requireNonNegative(int value, String name) {
  if (value < 0) {
    throw ArgumentError.value(value, name, 'must be non-negative');
  }
  return value;
}

/// Describes content to pass into a custom share handler.
@immutable
final class ISpectShareRequest {
  const ISpectShareRequest({
    this.subject,
    this.text,
    this.filePaths = const [],
  });

  factory ISpectShareRequest.fromMap(Map<String, dynamic> map) {
    T cast<T>(String k) => map[k] is T
        ? map[k] as T
        : throw ArgumentError('Invalid $k: expected $T.');
    return ISpectShareRequest(
      subject: cast<String?>('subject'),
      text: cast<String?>('text'),
      filePaths: List<String>.from(
        cast<List<dynamic>?>('file_paths') ?? const [],
      ),
    );
  }

  factory ISpectShareRequest.fromJson(String source) =>
      ISpectShareRequest.fromMap(json.decode(source) as Map<String, dynamic>);

  /// Optional subject line (used by platforms that support it, e.g. email).
  final String? subject;

  /// Plain-text payload to share.
  final String? text;

  /// Absolute file paths to share as attachments.
  final List<String> filePaths;

  /// Whether [filePaths] contains at least one entry.
  bool get hasFiles => filePaths.isNotEmpty;

  static const Object _sentinel = Object();
  ISpectShareRequest copyWith({
    Object? subject = _sentinel,
    Object? text = _sentinel,
    List<String>? filePaths,
  }) => ISpectShareRequest(
    subject: subject == _sentinel ? this.subject : (subject as String?),
    text: text == _sentinel ? this.text : (text as String?),
    filePaths: filePaths ?? this.filePaths,
  );

  Map<String, dynamic> toMap() => {
    'subject': subject,
    'text': text,
    'file_paths': filePaths,
  };

  String toJson() => json.encode(toMap());

  @override
  String toString() =>
      '''ISpectShareRequest(
      subject: $subject,
      text: $text,
      filePaths: $filePaths
      )''';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    final listEquals = const DeepCollectionEquality().equals;

    return other is ISpectShareRequest &&
        other.subject == subject &&
        other.text == text &&
        listEquals(other.filePaths, filePaths);
  }

  @override
  int get hashCode => Object.hash(
    subject,
    text,
    const DeepCollectionEquality().hash(filePaths),
  );
}
