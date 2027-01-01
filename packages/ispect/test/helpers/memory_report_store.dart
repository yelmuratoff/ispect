import 'package:ispect/ispect.dart';

final class MemoryReportStore implements ISpectReportStore {
  MemoryReportStore([Map<String, String>? values]) : values = values ?? {};

  final Map<String, String> values;
  int calls = 0;
  bool failsToRead = false;
  bool failsToWrite = false;
  bool failsToDelete = false;

  Iterable<String> get reportKeys =>
      values.keys.where((key) => key.startsWith('unsent-report-'));

  @override
  Future<Iterable<String>> keys() async {
    calls++;
    return values.keys.toList();
  }

  @override
  Future<String?> read(String key) async {
    calls++;
    if (failsToRead) throw StateError('locked');
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    calls++;
    if (failsToWrite) throw StateError('disk full');
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    calls++;
    if (failsToDelete) throw StateError('read only');
    values.remove(key);
  }
}
