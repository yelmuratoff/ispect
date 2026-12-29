import 'dart:async';
import 'dart:convert';

import 'package:ispect_native/src/exit_records.dart';
import 'package:ispect_native/src/journal_file_stub.dart'
    if (dart.library.io) 'package:ispect_native/src/journal_file_io.dart';
import 'package:ispectify/ispectify.dart';

const _version = 1;
const _maxEntries = 64;
const _maxBytes = 256 * 1024;

/// One launch of the app.
final class JournalLaunch {
  const JournalLaunch({required this.pid, required this.startedAt, this.id});

  factory JournalLaunch.fromJson(Object? json) => switch (json) {
    {
      'id': final String? id,
      'pid': final int pid,
      'startedAt': final int startedAt,
    } =>
      JournalLaunch(
        id: id,
        pid: pid,
        startedAt: DateTime.fromMillisecondsSinceEpoch(startedAt),
      ),
    _ => throw const FormatException('Invalid launch'),
  };

  final String? id;
  final int pid;
  final DateTime startedAt;

  Map<String, Object?> toJson() => {
    'id': id,
    'pid': pid,
    'startedAt': startedAt.millisecondsSinceEpoch,
  };
}

/// The stored launches and their bad ends.
final class LaunchJournal {
  LaunchJournal(this.directory);

  final String directory;

  final List<JournalLaunch> _launches = [];
  final List<LaunchEnd> _ends = [];
  int _seenUntil = 0;
  LaunchEnd? _unmatched;
  Future<void> _writes = Future<void>.value();

  /// Newest first.
  List<LaunchEnd> get ends =>
      [..._ends]..sort((a, b) => b.endedAt.compareTo(a.endedAt));

  /// Loads the stored journal. Throws and stays empty when it is broken.
  Future<void> read() async {
    final text = await readJournalFile(directory, maxBytes: _maxBytes);
    if (text == null) return;
    final Object? json = jsonDecode(text);
    if (json case {
      'version': _version,
      'seenUntil': final int seenUntil,
      'launches': final List<Object?> launches,
      'ends': final List<Object?> ends,
    }) {
      final parsedLaunches = [
        for (final launch in launches) JournalLaunch.fromJson(launch),
      ];
      final parsedEnds = [
        for (final end in ends)
          LaunchEnd.tryParse(end) ??
              (throw const FormatException('Invalid launch end')),
      ];
      _seenUntil = seenUntil;
      _launches.addAll(parsedLaunches);
      _ends.addAll(parsedEnds);
    } else {
      throw const FormatException('Invalid launch journal');
    }
  }

  /// Adds [current] and returns the bad ends that [exits] newly reveal.
  List<LaunchEnd> record(JournalLaunch current, List<ExitRecord> exits) {
    final found = <LaunchEnd>[];
    var newest = _seenUntil;
    for (final exit in exits) {
      if (exit.timestamp <= _seenUntil) continue;
      if (exit.timestamp > newest) newest = exit.timestamp;
      final kind = exit.kind;
      final launch = _launchOf(exit);
      if (kind == null || launch == null) continue;
      found.add(_endOf(exit, kind, launch));
    }
    _seenUntil = newest;
    _launches.add(current);
    _trim(_launches);
    _ends.addAll(found);
    _trim(_ends);
    return found;
  }

  /// Adds the ends of delivered [reports] and returns those not stored yet. A
  /// report without a matching launch is kept without a launch.
  List<LaunchEnd> report(List<ExitRecord> reports) {
    final found = <LaunchEnd>[];
    for (final report in reports) {
      final kind = report.kind;
      if (kind == null) continue;
      final launch = _launchOf(report);
      final end = _endOf(report, kind, launch);
      if (_ends.any((stored) => _isSameEnd(stored, end))) continue;
      found.add(end);
      _ends.add(end);
      if (launch == null) _keepUnmatched(end);
    }
    _trim(_ends);
    return found;
  }

  /// The end of the launch before [current], or else the newest delivered
  /// report that matches no launch.
  LaunchEnd? lastEnd(JournalLaunch current) =>
      _endOfLaunchBefore(current) ?? _unmatched;

  LaunchEnd? _endOfLaunchBefore(JournalLaunch current) {
    final index = _launches.indexOf(current);
    if (index < 1) return null;
    final previous = _launches[index - 1];
    for (final end in _ends.reversed) {
      if (end.launchId == previous.id &&
          end.startedAt?.millisecondsSinceEpoch ==
              previous.startedAt.millisecondsSinceEpoch) {
        return end;
      }
    }
    return null;
  }

  Future<void> clear() {
    _ends.clear();
    _unmatched = null;
    return save();
  }

  /// Writes the journal. Writes run one at a time.
  Future<void> save() {
    final contents = jsonEncode({
      'version': _version,
      'seenUntil': _seenUntil,
      'launches': [for (final launch in _launches) launch.toJson()],
      'ends': [for (final end in _ends) end.toJson()],
    });
    final write = _writes.then((_) => writeJournalFile(directory, contents));
    _writes = write.onError<Object>((_, _) {});
    return write;
  }

  JournalLaunch? _launchOf(ExitRecord exit) {
    final endedAt = exit.timestamp + exit.precision;
    for (final launch in _launches.reversed) {
      if (launch.pid == exit.pid &&
          launch.startedAt.millisecondsSinceEpoch <= endedAt) {
        return launch;
      }
    }
    return null;
  }

  LaunchEnd _endOf(
    ExitRecord exit,
    LaunchEndKind kind,
    JournalLaunch? launch,
  ) => LaunchEnd(
    kind: kind,
    endedAt: DateTime.fromMillisecondsSinceEpoch(exit.timestamp),
    launchId: launch?.id,
    startedAt: launch?.startedAt,
    detail: exit.detail,
  );

  bool _isSameEnd(LaunchEnd stored, LaunchEnd end) =>
      stored.kind == end.kind &&
      stored.launchId == end.launchId &&
      stored.startedAt?.millisecondsSinceEpoch ==
          end.startedAt?.millisecondsSinceEpoch &&
      (end.startedAt != null ||
          stored.endedAt.millisecondsSinceEpoch ==
              end.endedAt.millisecondsSinceEpoch);

  void _keepUnmatched(LaunchEnd end) {
    final kept = _unmatched;
    if (kept == null || end.endedAt.isAfter(kept.endedAt)) _unmatched = end;
  }

  void _trim(List<Object> entries) {
    if (entries.length > _maxEntries) {
      entries.removeRange(0, entries.length - _maxEntries);
    }
  }
}
