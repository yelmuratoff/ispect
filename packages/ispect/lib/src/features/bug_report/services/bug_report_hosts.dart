import 'package:collection/collection.dart';
import 'package:ispectify/ispectify.dart';

/// A mounted widget that can open the bug report form.
abstract interface class BugReportHost {
  bool get canOpenBugReport;

  bool openBugReport(ISpectLogData? about);

  bool markMoment(String? note);
}

/// The mounted hosts of the bug report form. The one mounted last is used.
abstract final class BugReportHosts {
  static final _hosts = <BugReportHost>[];

  static void register(BugReportHost host) => _hosts.add(host);

  static void unregister(BugReportHost host) => _hosts.remove(host);

  static bool get canOpen => _hosts.lastOrNull?.canOpenBugReport ?? false;

  static bool open(ISpectLogData? about) =>
      canOpen && _hosts.last.openBugReport(about);

  static bool mark(String? note) =>
      _hosts.lastOrNull?.markMoment(note) ?? false;
}
