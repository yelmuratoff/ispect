import 'package:ispect/ispect.dart';

/// Whether [decoded] JSON is an ISpect session: a map whose `logs` is a list,
/// holding a `report` block or ISpect metadata. Always false when ISpect is
/// disabled.
bool isISpectSession(Object? decoded) {
  if (!kISpectEnabled || decoded is! Map || decoded['logs'] is! List) {
    return false;
  }
  if (decoded[ISpectBugReport.exportKey] is Map) return true;
  final metadata = decoded[ISpectMetadata.exportKey];
  return metadata is Map && metadata['platform'] == 'ispect';
}
