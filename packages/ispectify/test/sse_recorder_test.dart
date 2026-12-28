import 'dart:async';
import 'dart:convert';

import 'package:ispectify/ispectify.dart';
import 'package:test/test.dart';

Map<dynamic, dynamic> _dataOf(ISpectLogData log) =>
    (log.additionalData![TraceKeys.meta] as Map)['data'] as Map;

void main() {
  late ISpectLogger logger;

  setUp(() {
    logger = ISpectLogger(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
  });

  Stream<List<int>> record(
    Stream<List<int>> source, {
    int? maxEventBytes,
    bool includeData = true,
    bool Function()? isCapturing,
    int maxEvents = 200,
  }) =>
      recordSseStream(
        source,
        logger: logger,
        logSource: 'test',
        maxEvents: maxEvents,
        maxEventBytes: maxEventBytes,
        includeData: includeData,
        isCapturing: isCapturing,
      );

  Stream<List<int>> chunks(List<String> values) =>
      Stream.fromIterable([for (final value in values) utf8.encode(value)]);

  test('delivers the same chunk objects in order', () async {
    final sent = [utf8.encode('data: a\n'), utf8.encode('\ndata: b\n\n')];

    final received = await record(Stream.fromIterable(sent)).toList();

    expect(received, hasLength(2));
    expect(identical(received[0], sent[0]), isTrue);
    expect(identical(received[1], sent[1]), isTrue);
    expect(logger.history, hasLength(2));
  });

  test('passes errors through', () async {
    final error = StateError('broken');

    await expectLater(
      record(Stream.error(error)),
      emitsInOrder([emitsError(same(error)), emitsDone]),
    );
  });

  test('passes pause, resume and cancel to the source', () async {
    var cancelled = false;
    final source = StreamController<List<int>>(
      onCancel: () => cancelled = true,
    );

    final subscription = record(source.stream).listen((_) {})..pause();
    expect(source.isPaused, isTrue);
    subscription.resume();
    expect(source.isPaused, isFalse);
    await subscription.cancel();
    await source.close();

    expect(cancelled, isTrue);
  });

  Future<bool> cancelOnFirstChunk(String chunk, {int maxEvents = 200}) async {
    var cancelled = false;
    final source = StreamController<List<int>>(
      onCancel: () => cancelled = true,
    );
    final done = Completer<void>();
    late final StreamSubscription<List<int>> subscription;
    subscription = record(source.stream, maxEvents: maxEvents)
        .listen((_) => done.complete(subscription.cancel()));

    source.add(utf8.encode(chunk));
    await done.future;
    await source.close();
    return cancelled;
  }

  test('records the chunk on which the listener cancels', () async {
    final cancelled = await cancelOnFirstChunk('data: a\n\ndata: [DONE]\n\n');

    expect(cancelled, isTrue);
    expect(logger.history, hasLength(2));
    for (final log in logger.history) {
      expect(_dataOf(log), isNot(contains('truncated')));
    }
  });

  test('counts omitted events of the chunk that is cancelled on', () async {
    await cancelOnFirstChunk(
      'data: a\n\ndata: b\n\ndata: [DONE]\n\n',
      maxEvents: 1,
    );

    expect(logger.history, hasLength(2));
    expect(_dataOf(logger.history.last)['omittedEvents'], 2);
  });

  test('logs 200 events and counts the rest', () async {
    await record(chunks([for (var i = 0; i < 201; i++) 'data: $i\n\n']))
        .drain<void>();

    expect(logger.history, hasLength(201));
    expect(_dataOf(logger.history.last)['omittedEvents'], 1);
  });

  test('keeps no data of an event larger than the limit', () async {
    await record(chunks(['data: 0123456789\n\n']), maxEventBytes: 4)
        .drain<void>();

    final data = _dataOf(logger.history.single);
    expect(data['truncated'], isTrue);
    expect(data['bytes'], 4);
    expect('$data', isNot(contains('0123')));
  });

  test('masks a token inside data', () async {
    await record(chunks(['data: {"token":"synthetic-secret-value"}\n\n']))
        .drain<void>();

    final log = logger.history.single;
    expect(
      '${log.additionalData}${log.message}',
      isNot(contains('synthetic-secret-value')),
    );
    expect('${log.additionalData}', contains('token'));
  });

  test('records type, id and size without data', () async {
    await record(
      chunks(['event: update\nid: 7\ndata: hello\n\n']),
      includeData: false,
    ).drain<void>();

    final log = logger.history.single;
    final meta = log.additionalData![TraceKeys.meta] as Map;
    expect(meta['eventType'], 'update');
    expect(log.additionalData![TraceKeys.key], '7');
    expect(meta['data'], {'bytes': 5});
  });

  test('returns the source when capture is disabled', () async {
    logger.disable();
    final source = chunks(['data: a\n\n']);

    expect(identical(record(source), source), isTrue);
  });

  test('stops recording when capture turns off', () async {
    await record(chunks(['data: a\n\n']), isCapturing: () => false)
        .drain<void>();

    expect(logger.history, isEmpty);
  });
}
