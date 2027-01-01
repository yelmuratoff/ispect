import 'package:collection/collection.dart';
import 'package:ispectify/ispectify.dart';

abstract interface class BugReportHost {
  bool get canOpenBugReport;

  bool openBugReport(ISpectLogData? about);
}

abstract final class BugReportHosts {
  static final _hosts = <BugReportHost>[];

  static void register(BugReportHost host) => _hosts.add(host);

  static void unregister(BugReportHost host) => _hosts.remove(host);

  static bool get canOpen => _hosts.lastOrNull?.canOpenBugReport ?? false;

  static bool open(ISpectLogData? about) =>
      canOpen && _hosts.last.openBugReport(about);
}
