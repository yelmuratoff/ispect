import 'package:ispect/src/features/bug_report/store/ispect_report_store.dart';

ISpectFileReportStore createFileReportStore(
  Future<String> Function()? directory,
) => const _NoFileReportStore();

final class _NoFileReportStore implements ISpectFileReportStore {
  const _NoFileReportStore();

  @override
  Future<Iterable<String>> keys() async => const [];

  @override
  Future<String?> read(String key) async => null;

  @override
  Future<void> write(String key, String value) async =>
      throw UnsupportedError('Files are not available on web');

  @override
  Future<void> delete(String key) async {}
}
