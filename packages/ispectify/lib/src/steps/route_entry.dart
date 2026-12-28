import 'package:ispectify/src/models/data.dart';
import 'package:ispectify/src/models/log_type.dart';

const _openedTitles = ['Push | ', 'Replace | '];
const _returnedTitle = 'Pop | ';
final _routeTypeSuffix = RegExp(r' \((?:Page|Popup|Modal|Other|Null)\)$');

/// Reads where a `route` entry led.
///
/// Returns null for any other entry and for a transition without a destination,
/// such as a removed route. `to` is null when the destination has no known name,
/// and `opened` is false for a pop.
({String? to, bool opened})? routeEntryOf(ISpectLogData log) {
  if (log.key != ISpectLogType.route.key) return null;
  final line = log.messageText.split('\n').first;
  final opened = _openedTitles.any(line.startsWith);
  if (!opened && !line.startsWith(_returnedTitle)) return null;
  final arrow = line.lastIndexOf(' → ');
  if (arrow < 0) return null;
  final name = line.substring(arrow + 3).replaceFirst(_routeTypeSuffix, '');
  return (to: name == 'Unknown' ? null : name, opened: opened);
}
