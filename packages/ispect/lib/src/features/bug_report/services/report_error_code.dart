import 'dart:convert';

import 'package:ispect/ispect.dart';

const _maxFrames = 3;

final _word = RegExp(r'^\w+$');
final _appFrame = RegExp(
  r'package:(?!flutter/|ispect)[^\s:)]+|_kDart\w+Instructions\+0x[0-9a-f]+',
);
final _member = RegExp(r'^#\d+\s+(.+?) \(');

/// A short code that is the same for failures with the same cause.
///
/// It is a one-way hash of the kind of the error and the top frames of the
/// app, or of the method, path and status of a request. Ids and line numbers
/// do not change it. Returns null for a log that is not a failure.
String? reportErrorCode(ISpectLogData log) {
  for (final step in SessionSteps.of([log])) {
    if (!step.isFailure) continue;
    if (step.kind == SessionStepKind.request) {
      return _hash(step.text.split(' ').map(NetworkPathPattern.normalize));
    }
    final frames = _framesOf(log.stackTraceText);
    return _hash([
      step.kind.name,
      if (frames.isEmpty || _word.hasMatch(step.text))
        step.text.replaceAll(NetworkPathPattern.idToken, '{id}'),
      ...frames,
    ]);
  }
  return null;
}

List<String> _framesOf(String? stackTrace) => [
  for (final line in const LineSplitter().convert(stackTrace ?? ''))
    if (_appFrame.firstMatch(line)?[0] case final place?)
      '${_member.firstMatch(line)?[1] ?? ''} $place',
].take(_maxFrames).toList();

/// 32-bit FNV-1a. The prime is split so that the product stays exact in
/// JavaScript numbers.
String _hash(Iterable<String> parts) {
  var hash = 0x811c9dc5;
  for (final byte in utf8.encode(parts.join('\n'))) {
    hash ^= byte;
    hash = (hash * 0x193 + (hash & 0xff) * 0x1000000) % 0x100000000;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}
