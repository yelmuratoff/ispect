import 'dart:async';
import 'dart:convert';

import 'package:ispectify/ispectify.dart';
import 'package:ispectify/src/utils/bounded_json_decoder.dart';

/// Returns [source] with its server-sent events recorded in [logger].
///
/// The listener gets the same chunks, errors and completion, and controls
/// [source] through pause, resume and cancel. At most [maxEvents] events are
/// logged; one closing entry reports how many are not shown. With [includeData]
/// off only the type, id and size are kept. Broadcast streams are returned
/// unchanged.
Stream<T> recordSseStream<T extends List<int>>(
  Stream<T> source, {
  required ISpectLogger logger,
  required String logSource,
  String? url,
  String? correlationId,
  int maxEvents = 200,
  int? maxEventBytes,
  bool includeData = true,
  bool enableRedaction = true,
  RedactionService? redactor,
  DiagnosticResourceLimits? resourceLimits,
  Map<String, Object?>? meta,
  bool Function()? isCapturing,
}) {
  if (!kISpectEnabled || source.isBroadcast || !logger.hasActiveConsumers) {
    return source;
  }

  _SseRecorder? recorder;
  guardDiagnostics(
    logger,
    () {
      final limits = resourceLimits ?? logger.options.resourceLimits;
      recorder = _SseRecorder(
        parser: SseEventParser(
          maxEventBytes: maxEventBytes ?? limits.maxCapturedValueBytes,
        ),
        logger: logger,
        logSource: logSource,
        url: url,
        correlationId: correlationId,
        maxEvents: maxEvents,
        includeData: includeData,
        enableRedaction: enableRedaction,
        redactor: redactor,
        resourceLimits: limits,
        meta: meta,
        isCapturing: isCapturing,
      );
    },
    what: 'SSE capture setup',
  );
  final active = recorder;
  if (active == null) return source;

  StreamSubscription<T>? subscription;
  final controller = StreamController<T>(sync: true);
  var delivering = false;
  var cancelled = false;
  controller
    ..onListen = () {
      subscription = source.listen(
        (chunk) {
          delivering = true;
          controller.add(chunk);
          delivering = false;
          active.add(chunk);
          if (cancelled) active.finish();
        },
        onError: controller.addError,
        onDone: () {
          active.finish();
          unawaited(controller.close());
        },
      );
    }
    ..onPause = (() => subscription?.pause())
    ..onResume = (() => subscription?.resume())
    ..onCancel = () {
      cancelled = true;
      if (!delivering) active.finish();
      return subscription?.cancel();
    };
  return controller.stream;
}

final class _SseRecorder {
  _SseRecorder({
    required this.parser,
    required this.logger,
    required this.logSource,
    required this.url,
    required this.correlationId,
    required this.maxEvents,
    required this.includeData,
    required this.enableRedaction,
    required this.redactor,
    required this.resourceLimits,
    required this.meta,
    required this.isCapturing,
  });

  final SseEventParser parser;
  final ISpectLogger logger;
  final String logSource;
  final String? url;
  final String? correlationId;
  final int maxEvents;
  final bool includeData;
  final bool enableRedaction;
  final RedactionService? redactor;
  final DiagnosticResourceLimits resourceLimits;
  final Map<String, Object?>? meta;
  final bool Function()? isCapturing;

  int _logged = 0;
  int _omitted = 0;
  bool _stopped = false;

  bool get _capturing =>
      logger.hasActiveConsumers && (isCapturing?.call() ?? true);

  void add(List<int> chunk) => _guard(() => parser.add(chunk).forEach(_take));

  void finish() {
    _guard(() {
      final pending = parser.close();
      if (pending != null) _take(pending);
      if (_omitted > 0) {
        _log('events-omitted', data: {'omittedEvents': _omitted});
      }
    });
    _stopped = true;
  }

  void _guard(void Function() action) {
    if (_stopped) return;
    var completed = false;
    guardDiagnostics(
      logger,
      () {
        if (_capturing) {
          action();
          completed = true;
        }
      },
      what: 'SSE capture',
    );
    if (!completed) _stopped = true;
  }

  void _take(SseEvent event) {
    if (_logged >= maxEvents) {
      _omitted++;
      return;
    }
    _logged++;
    final active = enableRedaction && ISpectRedaction.enabled;
    final service = ISpectRedaction.resolveService(service: redactor);
    String safe(String text) => active && text.isNotEmpty
        ? NetworkMapRedactor.redactFreeTextValue(
            text,
            service,
            resourceLimits: resourceLimits,
          )
        : text;
    _log(
      'event',
      eventType: safe(event.type),
      eventId: event.id.isEmpty ? null : safe(event.id),
      data: {
        'bytes': utf8.encode(event.data).length,
        if (event.isTruncated) 'truncated': true,
        if (includeData) 'data': _payload(event, active ? service : null),
      },
    );
  }

  Object? _payload(SseEvent event, RedactionService? service) {
    if (service != null && event.isTruncated) {
      return LogExportOutput.truncatedMarker;
    }
    Object? decoded;
    var isJson = false;
    try {
      decoded = BoundedJsonDecoder.decode(event.data);
      isJson = decoded is Map || decoded is List;
    } on BoundedJsonException catch (error) {
      if (service != null && error.isLimit) {
        return LogExportOutput.truncatedMarker;
      }
    }
    if (service == null) return isJson ? decoded : event.data;
    return isJson
        ? service.redactForExport(decoded, resourceLimits: resourceLimits)
        : NetworkMapRedactor.redactFreeTextValue(
            event.data,
            service,
            resourceLimits: resourceLimits,
          );
  }

  void _log(
    String operation, {
    required Map<String, Object?> data,
    String? eventType,
    String? eventId,
  }) {
    final target = url;
    logger.sse(
      source: logSource,
      operation: operation,
      url: target != null && enableRedaction && ISpectRedaction.enabled
          ? ISpectRedaction.resolveService(service: redactor).redactUrl(target)
          : target,
      eventType: eventType,
      eventId: eventId,
      data: data,
      meta: meta,
      correlationId: correlationId,
      config: ISpectTraceConfig(redact: false, resourceLimits: resourceLimits),
    );
  }
}
