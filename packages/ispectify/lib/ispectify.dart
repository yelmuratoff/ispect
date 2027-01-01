export 'package:ansicolor/ansicolor.dart';

export 'src/console_settings.dart';
export 'src/export/har_exporter.dart';
export 'src/export/log_exporter.dart';
export 'src/filter/category_filter.dart';
export 'src/filter/filter.dart';
export 'src/history/file_log/file_log_history.dart';
export 'src/history/history.dart';
export 'src/history/launch_end.dart';
export 'src/history/launch_logs.dart';
export 'src/history/native_log_source.dart';
export 'src/history/serialization.dart';
export 'src/ispectify.dart';
export 'src/logger/console_utils.dart';
export 'src/logger/developer_output.dart';
export 'src/logger/entry_formatter.dart';
export 'src/logger/formatter.dart';
export 'src/logger/logger.dart';
export 'src/models/data.dart'
    hide
        capturedDiagnosticError,
        capturedDiagnosticException,
        capturedDiagnosticStackTrace;
export 'src/models/data_extensions.dart';
export 'src/models/diagnostic_capture_mode.dart';
export 'src/models/diagnostic_processing_policy.dart';
export 'src/models/diagnostic_resource_limits.dart';
export 'src/models/error.dart';
export 'src/models/exception.dart';
export 'src/models/log_data_x.dart';
export 'src/models/log_type.dart';
export 'src/models/metadata.dart';
export 'src/models/models.dart';
export 'src/network/base_interceptor.dart';
export 'src/network/bounded_byte_body.dart';
export 'src/network/curl_utils.dart';
export 'src/network/exchange/captured_body.dart';
export 'src/network/exchange/network_exchange_log.dart';
export 'src/network/filter/http_method_filter.dart';
export 'src/network/filter/network_filter.dart';
export 'src/network/filter/sampling_filter.dart';
export 'src/network/filter/status_code_filter.dart';
export 'src/network/filter/url_exclusion_filter.dart';
export 'src/network/graphql_operation.dart';
export 'src/network/in_flight_requests.dart';
export 'src/network/multipart_capture.dart';
export 'src/network/network_interceptor_settings.dart';
export 'src/network/network_interceptor_settings_builder.dart';
export 'src/network/network_json_keys.dart';
export 'src/network/network_log_options.dart';
export 'src/network/network_log_payload.dart';
export 'src/network/network_log_renderer.dart';
export 'src/network/network_map_redactor.dart';
export 'src/network/network_path_pattern.dart';
export 'src/network/network_payload_sanitizer.dart';
export 'src/network/network_transaction.dart';
export 'src/network/network_uri_snapshot.dart';
export 'src/network/replay/composer_picked_file.dart';
export 'src/network/replay/network_replay_body.dart';
export 'src/network/replay/network_replay_request.dart';
export 'src/network/replay/network_replay_result.dart';
export 'src/network/replay/network_request_sender.dart';
export 'src/network/replay/network_sender_registry.dart';
export 'src/network/rules/ispect_network_rules.dart';
export 'src/network/rules/network_rule.dart';
export 'src/network/rules/network_rule_draft.dart';
export 'src/network/sse/sse_event_parser.dart';
export 'src/network/sse/sse_recorder.dart';
export 'src/network/trace_context.dart';
export 'src/observer/observer.dart';
export 'src/options.dart';
export 'src/redaction/constants/detection_patterns.dart';
export 'src/redaction/constants/placeholders.dart';
export 'src/redaction/redaction_service.dart';
export 'src/redaction/redaction_stats.dart';
export 'src/redaction/redaction_toggle.dart';
export 'src/redaction/strategies/composite_redaction_strategy.dart';
export 'src/redaction/strategies/key_based_redaction.dart';
export 'src/redaction/strategies/pattern_based_redaction.dart';
export 'src/redaction/strategies/redaction_context.dart';
export 'src/redaction/strategies/redaction_strategy.dart';
export 'src/service_extensions/service_extensions.dart';
export 'src/steps/route_entry.dart';
export 'src/steps/session_step.dart';
export 'src/steps/session_steps.dart';
export 'src/storage/ispect_storage.dart';
export 'src/testing/fake_logger.dart';
export 'src/trace/extensions/analytics.dart';
export 'src/trace/extensions/app_change.dart';
export 'src/trace/extensions/auth.dart';
export 'src/trace/extensions/bloc.dart';
export 'src/trace/extensions/graphql.dart';
export 'src/trace/extensions/grpc.dart';
export 'src/trace/extensions/launch_end.dart';
export 'src/trace/extensions/mark.dart';
export 'src/trace/extensions/native_log.dart';
export 'src/trace/extensions/navigation.dart';
export 'src/trace/extensions/network.dart';
export 'src/trace/extensions/payment.dart';
export 'src/trace/extensions/performance.dart';
export 'src/trace/extensions/push.dart';
export 'src/trace/extensions/riverpod.dart';
export 'src/trace/extensions/sse.dart';
export 'src/trace/extensions/state.dart';
export 'src/trace/extensions/storage.dart';
export 'src/trace/extensions/user_action.dart';
export 'src/trace/extensions/ws.dart';
export 'src/trace/state_observer_policy.dart';
export 'src/trace/state_trace_preparer.dart';
export 'src/trace/trace_categories.dart';
export 'src/trace/trace_category.dart';
export 'src/trace/trace_category_ids.dart';
export 'src/trace/trace_config.dart';
export 'src/trace/trace_extension.dart';
export 'src/trace/trace_helpers.dart' show guardDiagnostics;
export 'src/trace/trace_keys.dart';
export 'src/trace/trace_token.dart';
export 'src/utils/common_utils.dart';
export 'src/utils/datetime_formatter.dart';
export 'src/utils/error_handler.dart';
export 'src/utils/json_truncator.dart';
export 'src/utils/json_value_normalizer.dart';
export 'src/utils/safe_object_description.dart'
    show describeRuntimeType, safeValueTypeLabel;
export 'src/utils/string_extension.dart';

/// Compile-time constant to enable/disable ISpect via `--dart-define`.
///
/// When `false` (default), logging methods become no-ops and can be
/// tree-shaken from production builds.
///
/// Usage:
/// ```bash
/// flutter run --dart-define=ISPECT_ENABLED=true
/// ```
///
/// ```dart
/// if (kISpectEnabled) {
///   ISpect.init();
/// }
/// ```
const bool kISpectEnabled = bool.fromEnvironment('ISPECT_ENABLED');
