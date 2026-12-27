import 'dart:convert';

/// One event of a `text/event-stream` body.
final class SseEvent {
  const SseEvent({
    required this.type,
    required this.id,
    required this.data,
    this.isTruncated = false,
  });

  final String type;

  /// The last event id the stream has sent, empty before the first one.
  final String id;

  final String data;

  /// Whether [data] is cut at the size limit or the stream ended inside the
  /// event.
  final bool isTruncated;
}

/// Incremental parser of a `text/event-stream` body.
final class SseEventParser {
  SseEventParser({required this.maxEventBytes}) {
    if (maxEventBytes < 1) {
      throw RangeError.range(maxEventBytes, 1, null, 'maxEventBytes');
    }
  }

  /// Whether [contentType] names the server-sent events media type.
  static bool isEventStream(String? contentType) =>
      contentType?.split(';').first.trim().toLowerCase() == 'text/event-stream';

  /// The most bytes of `data` kept for one event.
  final int maxEventBytes;

  static const int _lineFeed = 0x0a;
  static const int _carriageReturn = 0x0d;
  static const int _space = 0x20;
  static const int _colon = 0x3a;
  static const int _lineOverhead = 10;
  static const List<int> _byteOrderMark = [0xef, 0xbb, 0xbf];

  final List<int> _line = <int>[];
  final List<int> _data = <int>[];
  String _type = '';
  String _id = '';
  bool _atStart = true;
  bool _afterCarriageReturn = false;
  bool _lineCut = false;
  bool _hasData = false;
  bool _truncated = false;

  /// Returns the events completed by [chunk].
  List<SseEvent> add(List<int> chunk) {
    final events = <SseEvent>[];
    for (final byte in chunk) {
      if (_afterCarriageReturn) {
        _afterCarriageReturn = false;
        if (byte == _lineFeed) continue;
      }
      if (byte == _lineFeed || byte == _carriageReturn) {
        _afterCarriageReturn = byte == _carriageReturn;
        final event = _endLine();
        if (event != null) events.add(event);
      } else if (_line.length < maxEventBytes + _lineOverhead) {
        _line.add(byte);
      } else {
        _lineCut = true;
      }
    }
    return events;
  }

  /// Returns the event the stream ended inside of, marked as truncated.
  SseEvent? close() {
    if (_line.isNotEmpty) _endLine();
    _truncated = true;
    return _dispatch();
  }

  SseEvent? _endLine() {
    var line = List<int>.of(_line);
    final cut = _lineCut;
    _line.clear();
    _lineCut = false;
    if (_atStart) {
      _atStart = false;
      if (_startsWithByteOrderMark(line)) {
        line = line.sublist(_byteOrderMark.length);
      }
    }
    if (line.isEmpty) return _dispatch();

    final colon = line.indexOf(_colon);
    if (colon == 0) return null;
    final name = String.fromCharCodes(
      colon < 0 ? line : line.sublist(0, colon),
    );
    var start = colon < 0 ? line.length : colon + 1;
    if (start < line.length && line[start] == _space) start++;
    final value = line.sublist(start);

    switch (name) {
      case 'data':
        if (_hasData) _append(const [_lineFeed]);
        _hasData = true;
        _append(value);
        if (cut) _truncated = true;
      case 'event':
        _type = _decode(value);
      case 'id':
        if (!value.contains(0)) _id = _decode(value);
    }
    return null;
  }

  void _append(List<int> bytes) {
    final room = maxEventBytes - _data.length;
    if (bytes.length <= room) {
      _data.addAll(bytes);
    } else {
      _data.addAll(bytes.sublist(0, room));
      _truncated = true;
    }
  }

  SseEvent? _dispatch() {
    final event = _hasData
        ? SseEvent(
            type: _type.isEmpty ? 'message' : _type,
            id: _id,
            data: _decode(_truncated ? _wholeCharacters(_data) : _data),
            isTruncated: _truncated,
          )
        : null;
    _data.clear();
    _type = '';
    _hasData = false;
    _truncated = false;
    return event;
  }

  static String _decode(List<int> bytes) =>
      const Utf8Decoder(allowMalformed: true).convert(bytes);

  static bool _startsWithByteOrderMark(List<int> line) =>
      line.length >= _byteOrderMark.length &&
      line[0] == _byteOrderMark[0] &&
      line[1] == _byteOrderMark[1] &&
      line[2] == _byteOrderMark[2];

  static List<int> _wholeCharacters(List<int> bytes) {
    var lead = bytes.length - 1;
    while (lead >= 0 && bytes[lead] & 0xc0 == 0x80) {
      lead--;
    }
    if (lead < 0) return bytes;
    final first = bytes[lead];
    final length = first >= 0xf0
        ? 4
        : first >= 0xe0
            ? 3
            : first >= 0xc0
                ? 2
                : 1;
    return bytes.length - lead < length ? bytes.sublist(0, lead) : bytes;
  }
}
