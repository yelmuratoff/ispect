import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/bug_report/services/bug_report_markdown.dart';

enum BugReportMetadataState { notConfigured, loading, ready, failed }

/// Loads what the app tells about itself and the device for a report.
final class ReportMetadata {
  ReportMetadata({required VoidCallback onChanged}) : _onChanged = onChanged;

  static const _timeout = Duration(seconds: 10);

  final VoidCallback _onChanged;

  Map<String, Object?> _fields = const {};
  BugReportMetadataState _state = BugReportMetadataState.notConfigured;
  Future<ISpectMetadata?> _value = Future.value();
  int _generation = 0;

  /// The redacted fields that the form shows.
  Map<String, Object?> get fields => _fields;
  BugReportMetadataState get state => _state;

  /// What the latest [load] gives, or null when it failed.
  Future<ISpectMetadata?> get value => _value;

  void load(ISpectMetadataProvider? provider) => _value = _load(provider);

  Future<ISpectMetadata?> _load(ISpectMetadataProvider? provider) async {
    final generation = ++_generation;
    _fields = const {};
    if (provider == null) {
      _state = BugReportMetadataState.notConfigured;
      return null;
    }
    _state = BugReportMetadataState.loading;
    ISpectMetadata? metadata;
    var fields = const <String, Object?>{};
    var state = BugReportMetadataState.failed;
    try {
      final provided = provider();
      metadata = provided is Future<ISpectMetadata>
          ? await provided.timeout(_timeout)
          : provided;
      const service = LogsJsonService();
      final json = await service.exportToJson(const [], metadata: metadata);
      fields = {
        for (final MapEntry(:key, :value)
            in (service.getMetadataFromJson(json) ?? const {}).entries)
          if (!sessionExportFields.contains(key)) key: value as Object?,
      };
      state = BugReportMetadataState.ready;
    } on Object {
      metadata = null;
    }
    if (generation == _generation) {
      _fields = fields;
      _state = state;
      _onChanged();
    }
    return metadata;
  }
}
