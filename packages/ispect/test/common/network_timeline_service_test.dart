import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/src/common/services/network_timeline_service.dart';
import 'package:ispectify/ispectify.dart';

final _t0 = DateTime(2026, 1, 1, 12);

DateTime _at(int ms) => _t0.add(Duration(milliseconds: ms));

ISpectLogData _request(String id, int ms, {String? path}) => ISpectLogData(
  'request $id',
  id: 'req-$id',
  time: _at(ms),
  key: ISpectLogType.httpRequest.key,
  additionalData: <String, dynamic>{
    TraceKeys.category: TraceCategoryIds.network,
    TraceKeys.operation: 'GET',
    TraceKeys.target: 'https://api.example.com/${path ?? 'items/$id'}?page=1',
    TraceKeys.meta: <String, dynamic>{'requestId': id},
  },
);

ISpectLogData _response(String id, int ms, {int? durationMs}) => ISpectLogData(
  'response $id',
  id: 'res-$id',
  time: _at(ms),
  key: ISpectLogType.httpResponse.key,
  additionalData: <String, dynamic>{
    TraceKeys.category: TraceCategoryIds.network,
    TraceKeys.durationMs: ?durationMs,
    TraceKeys.meta: <String, dynamic>{'requestId': id},
  },
);

List<ISpectLogData> _call(String id, int start, int duration) => [
  _request(id, start),
  _response(id, start + duration, durationMs: duration),
];

ISpectLogData _mark(String key, int ms) =>
    ISpectLogData(key, id: '$key-$ms', time: _at(ms), key: key);

NetworkTimeline _build(List<ISpectLogData> logs) =>
    NetworkTimelineService().build(logs, source: logs);

void main() {
  test('an idle span over 2 s takes 4% and keeps its real length', () {
    final timeline = _build([
      ..._call('a', 0, 1000),
      ..._call('b', 5000, 1000),
    ]);

    final gap = timeline.gaps.single;
    expect(gap.length, const Duration(seconds: 4));
    expect(gap.to - gap.from, closeTo(0.04, 1e-9));
    expect(timeline.requests.first.from, 0);
    expect(timeline.requests.first.to, closeTo(0.48, 1e-9));
    expect(timeline.requests.last.from, closeTo(0.52, 1e-9));
    expect(timeline.requests.last.to, closeTo(1, 1e-9));
    expect(timeline.requests.last.gapBefore, const Duration(seconds: 4));
    expect(timeline.positionOf(_at(500)), closeTo(0.24, 1e-9));
  });

  test('an idle span of exactly 2 s stays linear', () {
    final timeline = _build([
      ..._call('a', 0, 1000),
      ..._call('b', 3000, 1000),
    ]);

    expect(timeline.gaps, isEmpty);
    expect(timeline.requests.last.from, closeTo(0.75, 1e-9));
  });

  test('a bar over 10 s is cut and keeps its real duration', () {
    final timeline = _build([
      ..._call('long', 0, 60000),
      ..._call('later', 30000, 1000),
    ]);
    final long = timeline.requests.first;

    expect(long.isCut, isTrue);
    expect(long.duration, const Duration(seconds: 60));
    expect(long.to, closeTo(0.96 * 10 / 11, 1e-9));
    expect(timeline.gaps.single.length, const Duration(seconds: 20));
  });

  test('a pause counts from the last running request, not from frames', () {
    final timeline = _build([
      ..._call('a', 0, 1000),
      _mark(ISpectLogType.wsSent.key, 3000),
      ..._call('b', 4500, 100),
      ..._call('long', 10000, 60000),
      ..._call('during', 30000, 100),
      ..._call('last', 75000, 100),
    ]);

    expect(
      [for (final request in timeline.requests) request.gapBefore],
      const [
        null,
        Duration(milliseconds: 3500),
        Duration(milliseconds: 5400),
        null,
        Duration(seconds: 5),
      ],
    );
  });

  group('shared folders', () {
    String sharedBy(List<String> paths) => _build([
      for (final (index, path) in paths.indexed)
        _request('$index', index, path: path),
    ]).sharedPath;

    test('are whole folders and leave a name', () {
      expect(sharedBy(['api/v1/users', 'api/v1/userinfo']), '/api/v1');
      expect(sharedBy(['api/v1/users', 'api/v1/users/7']), '/api/v1');
    });

    test('need two paths and two folders', () {
      expect(sharedBy(['api/v1/users', 'api/v1/users']), isEmpty);
      expect(sharedBy(['api/users', 'api/orders']), isEmpty);
      expect(sharedBy(['a/b/c', 'd/e/f']), isEmpty);
    });
  });

  test('failed requests are counted', () {
    final timeline = _build([
      ..._call('a', 0, 100),
      _request('b', 200),
      ISpectLogData(
        'error b',
        time: _at(300),
        key: ISpectLogType.httpError.key,
        additionalData: const <String, dynamic>{
          TraceKeys.category: TraceCategoryIds.network,
          TraceKeys.meta: <String, dynamic>{'requestId': 'b'},
        },
      ),
    ]);

    expect(timeline.errorCount, 1);
  });

  test('a bar of exactly 10 s is not cut', () {
    expect(_build(_call('a', 0, 10000)).requests.single.isCut, isFalse);
  });

  test('a pending request runs to the newest entry', () {
    final timeline = _build([
      _request('a', 0),
      _mark(ISpectLogType.info.key, 5000),
    ]);
    final request = timeline.requests.single;

    expect(request.status, TimelineStatus.pending);
    expect(request.duration, isNull);
    expect(request.to, closeTo(1, 1e-9));
  });

  test('a negative duration has no width, also when the clock moved back', () {
    final timeline = _build([
      ..._call('a', 0, 1000),
      _request('b', 500),
      _response('b', 100),
      _request('c', 600),
      _response('c', 700, durationMs: -50),
    ]);

    for (final request in timeline.requests.skip(1)) {
      expect(request.duration, Duration.zero);
      expect(request.to, request.from);
    }
  });

  test('unordered logs come out in start order, equal times keep theirs', () {
    final timeline = _build([
      _response('late', 900, durationMs: 100),
      ..._call('first', 100, 50),
      _request('late', 800),
      ..._call('twin', 100, 50),
    ]);

    expect(
      [for (final request in timeline.requests) request.transaction.requestId],
      ['first', 'twin', 'late'],
    );
    expect(timeline.requests.first.path, '/items/first');
  });

  test('frames and queries go to their own lanes', () {
    final timeline = _build([
      _mark(ISpectLogType.wsSent.key, 0),
      _mark(ISpectLogType.dbError.key, 100),
      _mark(ISpectLogType.info.key, 200),
    ]);

    expect(timeline.webSocket.single.isError, isFalse);
    expect(timeline.database.single.isError, isTrue);
    expect(timeline.requests, isEmpty);
  });

  test('each lane counts its own errors', () {
    final timeline = _build([
      _mark(ISpectLogType.wsSent.key, 0),
      _mark(ISpectLogType.wsError.key, 100),
      _mark(ISpectLogType.dbQuery.key, 200),
      _mark(ISpectLogType.dbError.key, 300),
      _mark(ISpectLogType.dbError.key, 400),
    ]);

    expect(timeline.webSocket, hasLength(2));
    expect(timeline.webSocketErrors, 1);
    expect(timeline.database, hasLength(3));
    expect(timeline.databaseErrors, 2);
  });

  test('5,000 requests stay inside the scale', () {
    final timeline = _build([
      for (var i = 0; i < 5000; i++) ..._call('$i', i * 3000, 100),
    ]);

    expect(timeline.requests, hasLength(5000));
    for (final request in timeline.requests) {
      expect(request.from, inInclusiveRange(0, 1));
      expect(request.to, inInclusiveRange(request.from, 1));
    }
  });

  test('a match is reported once per row, in row order', () {
    final logs = [..._call('a', 0, 100), ..._call('b', 200, 100)];
    final timeline = _build(logs);

    expect(
      timeline.matchesInRowOrder(logs.reversed.toList()).map((log) => log.id),
      ['res-a', 'res-b'],
    );
  });

  test('the same lists give the cached timeline', () {
    final service = NetworkTimelineService();
    final logs = _call('a', 0, 100);

    final first = service.build(logs, source: logs);

    expect(service.build(logs, source: logs), same(first));
    expect(service.build([...logs], source: logs), isNot(same(first)));
  });
}
