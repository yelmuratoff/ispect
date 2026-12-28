import 'dart:convert';

import 'package:ispectify/ispectify.dart';
import 'package:test/test.dart';

List<SseEvent> _parse(String source, {int maxEventBytes = 1024}) =>
    SseEventParser(maxEventBytes: maxEventBytes).add(utf8.encode(source));

void main() {
  test('reads type, id and data', () {
    final event = _parse('event: update\nid: 7\ndata: hello\n\n').single;

    expect(event.type, 'update');
    expect(event.id, '7');
    expect(event.data, 'hello');
    expect(event.isTruncated, isFalse);
  });

  test('uses the message type and keeps the last event id', () {
    final events = _parse('id: 7\ndata: a\n\ndata: b\n\n');

    expect([for (final event in events) event.type], ['message', 'message']);
    expect([for (final event in events) event.id], ['7', '7']);
  });

  for (final (name, end) in [('CR', '\r'), ('LF', '\n'), ('CRLF', '\r\n')]) {
    test('accepts $name line ends', () {
      expect(_parse('data: a${end}data: b$end$end').single.data, 'a\nb');
    });
  }

  test('joins a chunk border inside a CRLF', () {
    final parser = SseEventParser(maxEventBytes: 1024);

    expect(parser.add(utf8.encode('data: a\r')), isEmpty);
    expect(parser.add(utf8.encode('\ndata: b\r')), isEmpty);
    expect(parser.add(utf8.encode('\n\r\n')).single.data, 'a\nb');
  });

  test('joins a chunk border inside a UTF-8 character', () {
    final bytes = utf8.encode('data: ү€\n\n');
    final parser = SseEventParser(maxEventBytes: 1024);
    final events = [
      for (final byte in bytes) ...parser.add([byte]),
    ];

    expect(events.single.data, 'ү€');
  });

  test('skips comments, unknown fields and blank events', () {
    expect(
      _parse(': ping\n\nretry: 10\nevent: a\n\ndata: x\n\n').single.type,
      'message',
    );
  });

  test('strips one byte order mark at the start', () {
    final events = SseEventParser(maxEventBytes: 1024).add(
      [0xef, 0xbb, 0xbf, ...utf8.encode('data: a\n\n')],
    );

    expect(events.single.data, 'a');
  });

  test('cuts an event at the limit on a character border', () {
    final events = _parse(
      'data: ab€€€€€€€€\n\ndata: ok\n\n',
      maxEventBytes: 6,
    );

    expect(events.first.data, 'ab€');
    expect(events.first.isTruncated, isTrue);
    expect(events.last.data, 'ok');
    expect(events.last.isTruncated, isFalse);
  });

  test('marks an event the stream ended inside of', () {
    final parser = SseEventParser(maxEventBytes: 1024)
      ..add(utf8.encode('data: half'));

    final event = parser.close()!;

    expect(event.data, 'half');
    expect(event.isTruncated, isTrue);
    expect(parser.close(), isNull);
  });

  test('recognizes the media type', () {
    expect(
      SseEventParser.isEventStream('Text/Event-Stream; charset=utf-8'),
      isTrue,
    );
    expect(SseEventParser.isEventStream('text/plain'), isFalse);
    expect(SseEventParser.isEventStream(null), isFalse);
  });
}
