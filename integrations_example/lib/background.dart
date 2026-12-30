/// Logs of a background isolate in ISpect.
///
/// ```dart
/// @pragma('vm:entry-point')
/// void callbackDispatcher() {
///   Workmanager().executeTask((task, input) async {
///     await ISpectBackgroundLog.run(task, (logger) => sync(logger));
///     return true;
///   });
/// }
///
/// // In the app, at start:
/// await ISpectBackgroundLog.collect(ISpect.logger);
/// ```
///
/// Each run writes into its own directory, because two isolates must not share
/// one file history. The app shows the entries at the next `collect`.
library;

import 'dart:io';

import 'package:ispect/ispect.dart';

/// Keeps the logs of background tasks until the app collects them.
abstract final class ISpectBackgroundLog {
  static const _running = 'running-';
  static const _done = 'done-';
  static const _collected = 'collected-';

  static Future<void> _collecting = Future<void>.value();

  /// Runs [task] with a logger that writes to disk.
  ///
  /// The entries are on disk when the returned future completes. An error of
  /// [task] is logged and rethrown.
  static Future<T> run<T>(
    String name,
    Future<T> Function(ISpectLogger logger) task, {
    String? directory,
  }) async {
    if (!kISpectEnabled) return task(ISpectLogger());

    final options = ISpectLoggerOptions(useConsoleLogs: false);
    Directory? runDirectory;
    RollingFileLogHistory? history;
    try {
      final root = await Directory(
        directory ?? _defaultDirectory,
      ).create(recursive: true);
      final created = await root.createTemp(
        '$_running${DateTime.now().microsecondsSinceEpoch}-',
      );
      runDirectory = created;
      // dart-lang/sdk@c9546bfb21: on Linux the umask opens it to other users.
      if (Platform.isLinux) {
        await Process.run('/bin/chmod', ['0700', created.path]);
      }
      history = RollingFileLogHistory(
        options,
        directoryProvider: () async => created.path,
      );
    } on Object catch (error) {
      ISpectLogger().warning(
        'Background log is not saved: ${error.runtimeType}',
      );
    }

    final logger = ISpectLogger(options: options, history: history);
    logger.info('Background task started: $name');
    try {
      final result = await task(logger);
      logger.info('Background task finished: $name');
      return result;
    } on Object catch (error, stackTrace) {
      logger.handle(
        exception: error,
        stackTrace: stackTrace,
        message: 'Background task failed: $name',
      );
      rethrow;
    } finally {
      await _close(logger, history, runDirectory);
    }
  }

  /// Logs the entries of finished tasks into [logger] and deletes them.
  ///
  /// A task that the system stopped is collected once its files have not
  /// changed for [staleAfter].
  static Future<void> collect(
    ISpectLogger logger, {
    String? directory,
    Duration staleAfter = const Duration(hours: 1),
  }) {
    if (!kISpectEnabled) return Future<void>.value();
    return _collecting = _collecting.then(
      (_) => _collect(logger, directory ?? _defaultDirectory, staleAfter),
    );
  }

  static String get _defaultDirectory =>
      '${Directory.systemTemp.path}/ispect_background';

  static Future<void> _close(
    ISpectLogger logger,
    RollingFileLogHistory? history,
    Directory? directory,
  ) async {
    try {
      await history?.saveToDailyFile();
      await logger.dispose();
      history?.dispose();
      if (directory != null) {
        final path = directory.path;
        final start = path.lastIndexOf(_running);
        await directory.rename(
          path.replaceRange(start, start + _running.length, _done),
        );
      }
    } on Object catch (error) {
      ISpectLogger().warning(
        'Background log is not saved: ${error.runtimeType}',
      );
    }
  }

  static Future<void> _collect(
    ISpectLogger logger,
    String path,
    Duration staleAfter,
  ) async {
    try {
      final root = Directory(path);
      if (!await root.exists()) return;
      final runs = <String, Directory>{};
      await for (final entity in root.list(followLinks: false)) {
        if (entity is! Directory) continue;
        final name = entity.uri.pathSegments.lastWhere(
          (segment) => segment.isNotEmpty,
        );
        if (name.startsWith(_done)) {
          runs[name.substring(_done.length)] = entity;
        } else if (name.startsWith(_running) &&
            await _isStale(entity, staleAfter)) {
          runs[name.substring(_running.length)] = entity;
        }
      }
      for (final started in runs.keys.toList()..sort()) {
        try {
          await _collectRun(logger, runs[started]!);
        } on Object catch (error) {
          logger.warning('Background log is not read: ${error.runtimeType}');
        }
      }
    } on Object catch (error) {
      logger.warning('Background logs are not read: ${error.runtimeType}');
    }
  }

  static Future<bool> _isStale(Directory run, Duration staleAfter) async {
    var changed = (await run.stat()).modified;
    await for (final entity in run.list(recursive: true, followLinks: false)) {
      final modified = (await entity.stat()).modified;
      if (modified.isAfter(changed)) changed = modified;
    }
    return DateTime.now().difference(changed) >= staleAfter;
  }

  static Future<void> _collectRun(ISpectLogger logger, Directory run) async {
    if (!logger.isEnabled) return;
    final history = RollingFileLogHistory(
      ISpectLoggerOptions(useConsoleLogs: false),
      directoryProvider: () async => run.path,
    );
    final entries = <ISpectLogData>[];
    try {
      for (final date in await history.getAvailableLogDates()) {
        entries.addAll(await history.getLogsByDate(date));
      }
    } finally {
      history.dispose();
    }
    // Renamed before logging, so that a failed delete cannot log a run twice.
    final path = run.path;
    final start = path.lastIndexOf(Platform.pathSeparator) + 1;
    final collected = await run.rename(
      path.replaceRange(start, start, _collected),
    );
    entries.forEach(logger.logData);
    await collected.delete(recursive: true);
  }
}
