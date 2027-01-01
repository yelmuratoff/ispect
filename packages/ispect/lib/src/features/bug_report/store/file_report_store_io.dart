import 'dart:io';

import 'package:ispect/src/common/utils/logs_file/owner_only_access.dart';
import 'package:ispect/src/core/platform/platform_directory.dart';
import 'package:ispect/src/features/bug_report/store/ispect_report_store.dart';
import 'package:meta/meta.dart';

ISpectFileReportStore createFileReportStore(
  Future<String> Function()? directory,
) =>
    _FileReportStore(directory ?? platformDirectoryProvider.cacheDirectoryPath);

@immutable
final class _FileReportStore implements ISpectFileReportStore {
  const _FileReportStore(this._root);

  static const _folder = 'ispect_reports';
  static const _extension = '.json';
  static const _temporaryExtension = '.tmp';
  static final _key = RegExp(r'^[a-z0-9-]+$');

  final Future<String> Function() _root;

  Future<Directory> _directory() async =>
      Directory('${await _root()}${Platform.pathSeparator}$_folder');

  Future<File> _file(String key) async {
    if (!_key.hasMatch(key)) {
      throw ArgumentError.value(key, 'key', 'Not a key of a report store');
    }
    final directory = await _directory();
    return File('${directory.path}${Platform.pathSeparator}$key$_extension');
  }

  @override
  Future<Iterable<String>> keys() async {
    final directory = await _directory();
    if (!directory.existsSync()) return const [];
    return {
      await for (final entry in directory.list(followLinks: false))
        if (entry is File)
          if (entry.uri.pathSegments.last.split('.') case [
            final key,
            'json',
            ...,
          ])
            key,
    };
  }

  @override
  Future<String?> read(String key) async {
    final file = await _file(key);
    return file.existsSync() ? file.readAsString() : null;
  }

  @override
  Future<void> write(String key, String value) async {
    final file = await _file(key);
    final directory = file.parent;
    if (!directory.existsSync()) await directory.create(recursive: true);
    await makeDirectoryOwnerOnly(directory);
    final temporary = File('${file.path}$_temporaryExtension');
    try {
      await temporary.writeAsString(value, flush: true);
      await temporary.rename(file.path);
    } on FileSystemException {
      if (temporary.existsSync()) await temporary.delete();
      rethrow;
    }
  }

  @override
  Future<void> delete(String key) async {
    final file = await _file(key);
    final temporary = File('${file.path}$_temporaryExtension');
    for (final entry in [file, temporary]) {
      if (entry.existsSync()) await entry.delete();
    }
  }

  @override
  bool operator ==(Object other) =>
      other is _FileReportStore && other._root == _root;

  @override
  int get hashCode => _root.hashCode;
}
