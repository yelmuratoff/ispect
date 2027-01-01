import 'package:ispect/src/features/bug_report/store/file_report_store_web.dart'
    if (dart.library.io) 'package:ispect/src/features/bug_report/store/file_report_store_io.dart'
    as impl;

/// Keeps the draft of a bug report and the reports that could not be sent.
///
/// ISpect writes only redacted text here, unless the app turned redaction off,
/// never an unmasked picture, and deletes what is older than seven days.
/// Implement it to keep the entries
/// somewhere else than in files, for example encrypted. Use a store for ISpect
/// alone: [keys] must not return the keys of the app.
abstract interface class ISpectReportStore {
  /// Every key that has a value.
  Future<Iterable<String>> keys();

  /// The value of [key], or null without one.
  Future<String?> read(String key);

  /// Keeps [value] under [key], in place of an earlier one.
  ///
  /// A key holds only lowercase Latin letters, digits and hyphens. A value can
  /// be as large as a session file.
  Future<void> write(String key, String value);

  /// Deletes [key]. Does nothing without a value.
  Future<void> delete(String key);
}

/// An [ISpectReportStore] with one file for each entry, in the cache directory
/// of the app.
///
/// The system can clear that directory and does not back it up. The files are
/// not encrypted. Nothing is kept on web.
abstract interface class ISpectFileReportStore implements ISpectReportStore {
  /// Creates a store in `ispect_reports` under [directory], which is the cache
  /// directory of the app when omitted.
  factory ISpectFileReportStore({Future<String> Function()? directory}) =>
      impl.createFileReportStore(directory);
}
