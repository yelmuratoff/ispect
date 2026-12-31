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

ISpectLogData _frame(int ms) => _mark(ISpectLogType.wsReceived.key, ms);

ISpectLogData _query(int endMs, {int? durationMs, String? statement}) =>
    ISpectLogData(
      '→ query users',
      id: 'query-$endMs',
      time: _at(endMs),
      key: ISpectLogType.dbQuery.key,
      additionalData: <String, dynamic>{
        TraceKeys.category: TraceCategoryIds.db,
        TraceKeys.durationMs: ?durationMs,
        TraceKeys.meta: <String, dynamic>{'statement': ?statement},
      },
    );

ISpectLogData _route(String title, int ms) => ISpectLogData(
  title,
  id: 'route-$ms',
  time: _at(ms),
  key: ISpectLogType.route.key,
);

ISpectLogData _trace(
  String key,
  int endMs, {
  required String category,
  required String operation,
  String? target,
  int? durationMs,
  String? eventType,
}) => ISpectLogData(
  '→ $operation $target',
  id: '$operation-$endMs',
  time: _at(endMs),
  key: key,
  additionalData: <String, dynamic>{
    TraceKeys.category: category,
    TraceKeys.operation: operation,
    TraceKeys.target: ?target,
    TraceKeys.durationMs: ?durationMs,
    TraceKeys.meta: <String, dynamic>{'eventType': ?eventType},
  },
);

ISpectLogData _sse(int ms, {String operation = 'event', String? type}) =>
    _trace(
      ISpectLogType.sseReceived.key,
      ms,
      category: TraceCategoryIds.sse,
      operation: operation,
      target: 'https://api.example.com/stream',
      eventType: type,
    );

ISpectLogData _graphql(
  String name,
  int endMs, {
  required int durationMs,
  bool isError = false,
}) => _trace(
  isError ? ISpectLogType.graphqlError.key : ISpectLogType.graphqlResponse.key,
  endMs,
  category: TraceCategoryIds.graphql,
  operation: 'query',
  target: name,
  durationMs: durationMs,
);

List<ISpectLogData> _graphqlCall(
  String id,
  String name,
  int start,
  int duration,
) => [
  ISpectLogData(
    'request $id',
    id: 'req-$id',
    time: _at(start),
    key: ISpectLogType.httpRequest.key,
    additionalData: <String, dynamic>{
      TraceKeys.category: TraceCategoryIds.network,
      TraceKeys.operation: 'POST',
      TraceKeys.target: 'https://api.example.com/graphql',
      TraceKeys.meta: <String, dynamic>{
        'requestId': id,
        NetworkJsonKeys.requestData: {
          NetworkJsonKeys.data: {'operationName': name},
        },
      },
    },
  ),
  _response(id, start + duration, durationMs: duration),
];

ISpectLogData _error(String message, int ms) => ISpectLogData(
  message,
  id: 'error-$ms',
  time: _at(ms),
  key: ISpectLogType.error.key,
  logLevel: LogLevel.error,
);

/// The rows in short words, such as `/home`, `pause 4000` or `bar a`.
List<String> _outline(NetworkTimeline timeline) => [
  for (final row in timeline.rows)
    switch (row) {
      TimelineScreen(:final visit) => visit.name ?? 'unnamed',
      TimelineBurst(:final start, :final eventCount) =>
        'burst ${start.difference(timeline.origin!).inMilliseconds} x$eventCount',
      TimelinePause(:final length) => 'pause ${length.inMilliseconds}',
      TimelineRequest(:final transaction) => transaction.requestId,
      TimelineEvent(:final source, :final isNested) =>
        '${isNested ? '- ' : ''}${source.name}',
      TimelineRun(:final logs, :final source) =>
        '${source.name} x${logs.length}',
    },
];

NetworkTimeline _build(List<ISpectLogData> logs) =>
    NetworkTimelineService().build(logs, source: logs);

void main() {
  test('entries go under the screen that was open when they began', () {
    final timeline = _build([
      _route('Push | / (Page) → /home (Page)', 0),
      ..._call('a', 10, 3000),
      _route('Push | /home (Page) → /cart (Page)', 1000),
      ..._call('b', 1010, 100),
      _route('Pop | /cart (Page) → /home (Page)', 2000),
      ..._call('c', 2010, 100),
    ]);

    expect(_outline(timeline), ['/home', 'a', '/cart', 'b', '/home', 'c']);
    final screens = timeline.rows.whereType<TimelineScreen>().toList();
    expect(
      [for (final screen in screens) screen.visit.isReturn],
      [false, false, true],
    );
    expect(screens.last.start, _at(2000));
  });

  test('a pause on the same screen does not repeat the screen', () {
    final timeline = _build([
      _route('Push | / (Page) → /home (Page)', 0),
      ..._call('a', 100, 900),
      ..._call('b', 5000, 1000),
    ]);

    expect(_outline(timeline), ['/home', 'a', 'pause 4000', 'b']);
  });

  test('a pause is split by the opening of a screen', () {
    final timeline = _build([
      _route('Push | / (Page) → /home (Page)', 0),
      ..._call('a', 0, 1000),
      _route('Push | /home (Page) → /cart (Page)', 4000),
      ..._call('b', 7000, 100),
    ]);

    expect(_outline(timeline), [
      '/home',
      'a',
      'pause 3000',
      '/cart',
      'pause 3000',
      'b',
    ]);
  });

  test('an idle span of exactly 2 s is not a pause', () {
    final timeline = _build([
      ..._call('a', 0, 1000),
      ..._call('b', 3000, 1000),
    ]);

    expect(_outline(timeline), ['burst 0 x2', 'a', 'b']);
  });

  test('without route logs the entries are grouped by pauses', () {
    final timeline = _build([
      ..._call('a', 0, 1000),
      ..._call('b', 5000, 1000),
      _frame(5100),
      _frame(5200),
    ]);

    expect(_outline(timeline), [
      'burst 0 x1',
      'a',
      'pause 4000',
      'burst 5000 x3',
      'b',
      'webSocket x2',
    ]);
  });

  test('a route without a name and entries before any screen are told', () {
    final timeline = _build([
      ..._call('a', 0, 100),
      _route('Push | / (Page) → Unknown (Popup)', 200),
      ..._call('b', 300, 100),
    ]);

    expect(_outline(timeline), ['burst 0 x1', 'a', 'unnamed', 'b']);
  });

  test('screens are known also when the filter hides route logs', () {
    final calls = _call('a', 100, 100);
    final timeline = NetworkTimelineService().build(
      calls,
      source: [_route('Push | / (Page) → /home (Page)', 0), ...calls],
    );

    expect(_outline(timeline), ['/home', 'a']);
  });

  group('data after opening', () {
    Duration? dataAfter(List<ISpectLogData> logs) => _build([
      _route('Push | / (Page) → /home (Page)', 0),
      ...logs,
    ]).rows.whereType<TimelineScreen>().single.dataAfter;

    test('is the end of the last request or query of the first burst', () {
      expect(
        dataAfter([
          ..._call('a', 100, 300),
          _query(900, durationMs: 20),
          _frame(1500),
          ..._call('later', 9000, 100),
        ]),
        const Duration(milliseconds: 900),
      );
    });

    test('is unknown while a request runs or when it began late', () {
      expect(dataAfter([..._call('a', 100, 300), _request('b', 200)]), isNull);
      expect(dataAfter(_call('a', 2500, 100)), isNull);
      expect(dataAfter([_frame(100)]), isNull);
    });
  });

  test('every burst has the same scale and starts at its left edge', () {
    final timeline = _build([
      ..._call('a', 0, 1000),
      ..._call('b', 500, 1500),
      ..._call('c', 8000, 1000),
    ]);

    expect(
      [for (final request in timeline.requests) request.bar],
      [
        (from: 0, to: 0.5, isCut: false),
        (from: 0.25, to: 1, isCut: false),
        (from: 0, to: 0.5, isCut: false),
      ],
    );
  });

  test('a bar over 10 s is cut and keeps its real duration', () {
    final timeline = _build([
      ..._call('long', 0, 60000),
      ..._call('later', 30000, 1000),
    ]);
    final [long, later] = timeline.requests;

    expect(long.duration, const Duration(seconds: 60));
    expect(long.bar, (from: 0, to: 1, isCut: true));
    expect(later.bar, (from: 0, to: 0.1, isCut: false));
    expect(_outline(timeline), [
      'burst 0 x1',
      'long',
      'burst 30000 x1',
      'later',
    ]);
  });

  test('webSocket xdo not stretch the scale of requests', () {
    final timeline = _build([
      ..._call('a', 0, 1000),
      for (var i = 0; i < 20; i++) _frame(500 + i * 1000),
    ]);

    expect(timeline.requests.single.bar?.to, 1);
    expect(timeline.rows.whereType<TimelineRun>().single.bar, (
      from: 0.5,
      to: 1,
      isCut: true,
    ));
  });

  group('newest first', () {
    NetworkTimeline build(
      List<ISpectLogData> logs, {
      Set<String> expanded = const {},
    }) => NetworkTimelineService().build(
      logs,
      source: logs,
      expanded: expanded,
      isNewestFirst: true,
    );

    test('the newest screen and its newest entry lead, headers stay above', () {
      final timeline = build([
        _route('Push | / (Page) → /home (Page)', 0),
        ..._call('a', 10, 100),
        ..._call('b', 200, 100),
        _route('Push | /home (Page) → /cart (Page)', 4000),
        ..._call('c', 7000, 100),
        ..._call('d', 12000, 100),
      ]);

      expect(_outline(timeline), [
        '/cart',
        'd',
        'pause 4900',
        'c',
        'pause 3000',
        'pause 3700',
        '/home',
        'b',
        'a',
      ]);
      expect(
        [for (final r in timeline.requests) r.transaction.requestId],
        ['a', 'b', 'c', 'd'],
      );
    });

    test('older entries of a screen do not end up under a newer header', () {
      final logs = [
        _route('Push | / (Page) → /home (Page)', 0),
        for (var i = 0; i < 9; i++) ..._call('$i', i * 1500, 1000),
      ];

      expect(_outline(_build(logs)), [
        '/home',
        for (var i = 0; i < 7; i++) '$i',
        'burst 10500 x2',
        '7',
        '8',
      ]);
      expect(_outline(build(logs)), [
        '/home',
        'burst 10500 x2',
        '8',
        '7',
        'burst 0 x7',
        for (var i = 6; i >= 0; i--) '$i',
      ]);
    });

    test('groups without a screen and opened messages are reversed too', () {
      final logs = [..._call('a', 0, 100), _frame(5000), _frame(5100)];
      final run = build(logs).rows.whereType<TimelineRun>().single;
      final timeline = build(logs, expanded: {run.key});

      expect(_outline(timeline), [
        'burst 5000 x2',
        'webSocket x2',
        '- webSocket',
        '- webSocket',
        'pause 4900',
        'burst 0 x1',
        'a',
      ]);
      expect(
        [
          for (final row in timeline.rows.whereType<TimelineEvent>())
            row.start.difference(_t0).inMilliseconds,
        ],
        [5100, 5000],
      );
    });
  });

  group('a collapsed group', () {
    NetworkTimeline collapse(
      List<ISpectLogData> logs,
      bool Function(TimelineGroup group) test,
    ) => NetworkTimelineService().build(
      logs,
      source: logs,
      collapsed: {
        for (final group in _build(logs).rows.whereType<TimelineGroup>())
          if (test(group)) group.key,
      },
    );

    test('hides everything on its screen and says what it hides', () {
      final logs = [
        _route('Push | / (Page) → /home (Page)', 0),
        ..._call('a', 10, 100),
        _error('Overflow', 200),
        _error('Overflow', 210),
        ..._call('b', 9000, 100),
        _route('Push | /home (Page) → /cart (Page)', 9500),
        ..._call('c', 9600, 100),
      ];
      final timeline = collapse(
        logs,
        (group) => group is TimelineScreen && group.visit.name == '/home',
      );

      expect(_outline(timeline), ['/home', '/cart', 'c']);
      final home = timeline.rows.first as TimelineScreen;
      expect((home.eventCount, home.hiddenErrorCount), (4, 2));
      for (final log in logs.take(7)) {
        expect(timeline.rowOf(log.id), 0, reason: log.id);
      }
      expect(timeline.requests, hasLength(3));
    });

    test('without a screen hides only its own entries', () {
      final timeline = collapse([
        ..._call('a', 0, 100),
        ..._call('b', 5000, 100),
      ], (group) => group.start == _at(0));

      expect(_outline(timeline), [
        'burst 0 x1',
        'pause 4900',
        'burst 5000 x1',
        'b',
      ]);
      expect(timeline.rowOf('req-a'), 0);
    });

    test('stays collapsed while entries are added', () {
      final logs = [..._call('a', 0, 100)];
      final key = _build(logs).rows.whereType<TimelineBurst>().single.key;
      logs.addAll(_call('b', 200, 100));

      expect(
        _outline(
          NetworkTimelineService().build(logs, source: logs, collapsed: {key}),
        ),
        ['burst 0 x2'],
      );
    });
  });

  test('webSocket xin a row share a row until it is expanded', () {
    final logs = [
      _frame(0),
      _mark(ISpectLogType.wsSent.key, 100),
      ..._call('a', 200, 10),
      _frame(300),
    ];
    final service = NetworkTimelineService();
    final timeline = service.build(logs, source: logs);
    expect(_outline(timeline).skip(1), ['webSocket x2', 'a', 'webSocket']);
    expect(timeline.rowOf('${ISpectLogType.wsSent.key}-100'), 1);

    final expanded = service.build(
      logs,
      source: logs,
      expanded: {timeline.rows[1].key},
    );

    expect(_outline(expanded).skip(1), [
      'webSocket x2',
      '- webSocket',
      '- webSocket',
      'a',
      'webSocket',
    ]);
    expect(expanded.rowOf('${ISpectLogType.wsSent.key}-100'), 3);
    expect(expanded.rowOfKey(timeline.rows[1].key), 1);
  });

  test('failed messages and connection changes keep their own row', () {
    final timeline = _build([
      _mark(ISpectLogType.wsState.key, 0),
      _frame(100),
      _mark(ISpectLogType.wsError.key, 200),
      _frame(300),
    ]);

    expect(timeline.rows.whereType<TimelineRun>(), isEmpty);
    expect(
      [
        for (final event in timeline.rows.whereType<TimelineEvent>())
          event.isError,
      ],
      [false, false, true, false],
    );
  });

  test('a connection change says the state and the address', () {
    ISpectLogData change(int ms, String state, String? url) => ISpectLogData(
      '→ state:$state $url',
      id: 'state-$ms',
      time: _at(ms),
      key: ISpectLogType.wsState.key,
      additionalData: <String, dynamic>{
        TraceKeys.category: TraceCategoryIds.ws,
        TraceKeys.target: ?url,
        TraceKeys.meta: <String, dynamic>{'state': state},
      },
    );
    final events = _build([
      change(0, 'connecting', 'wss://me:key@echo.example.com/?token=1'),
      change(10, 'open', 'wss://echo.example.com/rooms/7#top'),
      change(20, 'closed', null),
      _mark(ISpectLogType.wsState.key, 30),
      _frame(40),
    ]).rows.whereType<TimelineEvent>();

    expect(
      [for (final event in events) event.connection],
      [
        (state: 'connecting', address: 'echo.example.com'),
        (state: 'open', address: 'echo.example.com/rooms/7'),
        (state: 'closed', address: ''),
        null,
        null,
      ],
    );
  });

  test('an entry that took no time has no bar and no place in the scale', () {
    final timeline = _build([
      ..._call('a', 0, 100),
      _mark(ISpectLogType.wsState.key, 50),
      _error('Overflow', 1900),
    ]);

    expect(timeline.requests.single.bar?.to, 1);
    expect(
      [for (final event in timeline.rows.whereType<TimelineEvent>()) event.bar],
      [null, null],
    );
  });

  test('a query starts its duration before its entry and shows its SQL', () {
    final timeline = _build([
      _query(1000, durationMs: 400, statement: 'SELECT *\n  FROM users'),
      _query(1500),
    ]);
    final [timed, plain] = timeline.rows.whereType<TimelineEvent>().toList();

    expect(timed.start, _at(600));
    expect(timed.duration, const Duration(milliseconds: 400));
    expect(timed.text, 'SELECT * FROM users');
    expect(plain.duration, isNull);
    expect(plain.text, 'query users');
  });

  test('the slowest request is the only longest one', () {
    String? slowestOf(List<ISpectLogData> logs) =>
        _build(logs).slowest?.transaction.requestId;

    expect(slowestOf([..._call('a', 0, 100), ..._call('b', 0, 300)]), 'b');
    expect(slowestOf([..._call('a', 0, 300), ..._call('b', 0, 300)]), isNull);
    expect(slowestOf(_call('a', 0, 300)), isNull);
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

  test('a bar of exactly 10 s is not cut', () {
    expect(_build(_call('a', 0, 10000)).requests.single.bar?.isCut, isFalse);
  });

  test('a pending request runs to the newest entry', () {
    final timeline = _build([
      _request('a', 0),
      _mark(ISpectLogType.info.key, 5000),
    ]);
    final request = timeline.requests.single;

    expect(request.status, TimelineStatus.pending);
    expect(request.duration, isNull);
    expect(request.bar?.to, 1);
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
      expect(request.bar?.to, request.bar?.from);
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

  test('5,000 requests stay inside the scale', () {
    final timeline = _build([
      for (var i = 0; i < 5000; i++) ..._call('$i', i * 3000, 100),
    ]);

    expect(timeline.requests, hasLength(5000));
    for (final request in timeline.requests) {
      final bar = request.bar!;
      expect(bar.from, inInclusiveRange(0, 1));
      expect(bar.to, inInclusiveRange(bar.from, 1));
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
    expect(
      service.build(logs, source: logs, isNewestFirst: true),
      isNot(same(first)),
    );
  });

  group('server-sent events', () {
    test('in a row share a row, the connection keeps its own', () {
      final timeline = _build([
        _sse(0, operation: 'connect'),
        _sse(10, type: 'update'),
        _sse(20, type: 'ping'),
        _sse(30),
        _sse(40, operation: 'events-omitted'),
      ]);

      expect(_outline(timeline), ['burst 0 x5', 'sse', 'sse x3', 'sse']);
    });

    test('are told by their type, the connection by its path', () {
      final logs = [
        _sse(0, operation: 'connect'),
        _sse(10, type: 'update'),
        _sse(20, type: 'ping'),
      ];
      final run = _build(logs).rows.whereType<TimelineRun>().single;
      final timeline = NetworkTimelineService().build(
        logs,
        source: logs,
        expanded: {run.key},
      );

      expect(
        [for (final row in timeline.rows.whereType<TimelineEvent>()) row.text],
        ['connect /stream', 'update', 'ping'],
      );
    });

    test('do not mix with WebSocket messages', () {
      final timeline = _build([_sse(0), _sse(10), _frame(20), _frame(30)]);

      expect(_outline(timeline), ['burst 0 x4', 'sse x2', 'webSocket x2']);
    });
  });

  group('a GraphQL operation', () {
    test('has the duration it reports', () {
      final timeline = _build([
        _request('a', 0),
        _graphql('GetUser', 150, durationMs: 100),
      ]);

      final row = timeline.rows.whereType<TimelineEvent>().single;
      expect(row.source, TimelineSource.graphql);
      expect(row.start, _at(50));
      expect(row.duration, const Duration(milliseconds: 100));
      expect(row.text, 'query GetUser');
    });

    test('shares the row of the request that carried it out', () {
      final operation = _graphql('GetUser', 120, durationMs: 120);
      final timeline = _build([
        ..._graphqlCall('a', 'GetUser', 5, 100),
        operation,
      ]);

      expect(_outline(timeline), ['burst 0 x1', 'a']);
      final request = timeline.requests.single;
      expect(request.operationName, 'GetUser');
      expect(request.operationLog, same(operation));
      expect(timeline.rowOf(operation.id), timeline.rowOf('req-a'));
    });

    test('keeps its row when it failed or no request matches', () {
      for (final operation in [
        _graphql('GetUser', 120, durationMs: 120, isError: true),
        _graphql('GetCart', 120, durationMs: 120),
        _graphql('GetUser', 320, durationMs: 120),
      ]) {
        final timeline = _build([
          ..._graphqlCall('a', 'GetUser', 5, 100),
          operation,
        ]);

        expect(timeline.rows.whereType<TimelineEvent>(), hasLength(1));
        expect(timeline.requests.single.operationLog, isNull);
      }
    });

    test('takes one request when the same operation runs twice', () {
      final timeline = _build([
        ..._graphqlCall('a', 'GetUser', 5, 100),
        _graphql('GetUser', 120, durationMs: 120),
        _graphql('GetUser', 121, durationMs: 121),
      ]);

      expect(timeline.requests, hasLength(1));
      expect(timeline.rows.whereType<TimelineEvent>(), hasLength(1));
    });
  });

  group('equal database entries', () {
    ISpectLogData query(String text, int ms, {bool isError = false}) =>
        ISpectLogData(
          text,
          id: 'query-$ms',
          time: _at(ms),
          key: isError ? ISpectLogType.dbError.key : ISpectLogType.dbQuery.key,
          logLevel: isError ? LogLevel.error : LogLevel.debug,
          additionalData: {
            TraceKeys.category: TraceCategoryIds.db,
            TraceKeys.operation: text,
          },
        );

    test('share a row until something else happens', () {
      final timeline = _build([
        for (var ms = 0; ms < 40; ms += 10) query('watch-users', ms),
        query('watch-orders', 40),
        query('watch-users', 50),
      ]);

      expect(_outline(timeline), [
        'burst 0 x6',
        'database x4',
        'database',
        'database',
      ]);
      final run = timeline.rows.whereType<TimelineRun>().single;
      expect(run.repeatedText, contains('watch-users'));
      expect((run.isError, run.errorCount), (false, 0));
    });

    test('keep their rows when they failed', () {
      final timeline = _build([
        query('watch-users', 0, isError: true),
        query('watch-users', 10, isError: true),
      ]);

      expect(timeline.rows.whereType<TimelineRun>(), isEmpty);
    });
  });

  group('app errors', () {
    test('stand between the entries, other logs do not', () {
      final timeline = _build([
        ..._call('a', 0, 50),
        _error('Cart is empty', 60),
        _mark(ISpectLogType.info.key, 65),
        ..._call('b', 70, 50),
      ]);

      expect(_outline(timeline), ['burst 0 x3', 'a', 'appError', 'b']);
      final error = timeline.rows.whereType<TimelineEvent>().single;
      expect(error.text, 'Cart is empty');
      expect(error.isError, isTrue);
    });

    test('that are equal share a row until something else happens', () {
      final timeline = _build([
        for (var ms = 0; ms < 50; ms += 10) _error('Overflow', ms),
        _error('Cart is empty', 50),
        _error('Overflow', 60),
      ]);

      expect(_outline(timeline), [
        'burst 0 x7',
        'appError x5',
        'appError',
        'appError',
      ]);
      expect(
        timeline.rows.whereType<TimelineRun>().single.repeatedText,
        'Overflow',
      );
    });

    test('that a trace caught say what went wrong', () async {
      final logger = ISpectLogger(
        options: ISpectLoggerOptions(useConsoleLogs: false),
      );
      await expectLater(
        logger.authTrace<void>(
          source: 'auth',
          operation: 'sign-in',
          run: () async => throw Exception('auth/network-request-failed'),
        ),
        throwsException,
      );

      final event = _build(
        logger.history,
      ).rows.whereType<TimelineEvent>().single;
      expect(event.text, 'Exception: auth/network-request-failed');
    });

    test('say the type and the first line of the message', () {
      ISpectLogData failure(int ms, Object exception) => ISpectLogData(
        'Failed',
        id: 'failure-$ms',
        time: _at(ms),
        key: ISpectLogType.exception.key,
        logLevel: LogLevel.error,
        exception: exception is Exception ? exception : null,
        error: exception is Error ? exception : null,
      );
      final events = _build([
        failure(0, const FormatException('Unexpected character', '{a', 1)),
        failure(10, StateError('No element')),
        failure(20, FormatException('x' * 500)),
      ]).rows.whereType<TimelineEvent>().toList();

      expect(events.first.text, startsWith('FormatException: Unexpected'));
      expect(events.first.text, isNot(contains('{a')));
      expect(events.last.text, hasLength(200));
    });

    test('keep secrets of the message out', () {
      final event = _build([
        ISpectLogData(
          'Failed',
          time: _t0,
          key: ISpectLogType.exception.key,
          logLevel: LogLevel.error,
          exception: const FormatException(
            'Bad header Authorization: Bearer abcdef1234567890',
          ),
        ),
      ]).rows.whereType<TimelineEvent>().single;

      expect(event.text, startsWith('FormatException: Bad header'));
      expect(event.text, isNot(contains('abcdef1234567890')));
    });

    test('that end last are not cut', () {
      final timeline = _build([
        ..._call('a', 0, 100),
        _error('Overflow', 100),
        _error('Overflow', 180),
      ]);

      final run = timeline.rows.whereType<TimelineRun>().single;
      expect(run.bar?.to, 1);
      expect(run.bar?.isCut, isFalse);
    });

    test('that are equal but far apart keep the pause', () {
      final timeline = _build([
        _error('Overflow', 0),
        _error('Overflow', 5000),
      ]);

      expect(timeline.rows.whereType<TimelinePause>(), hasLength(1));
    });

    test('of a failed request are told by the request alone', () {
      final timeline = _build([
        _request('a', 0),
        ISpectLogData(
          'failed',
          time: _at(50),
          key: ISpectLogType.httpError.key,
          logLevel: LogLevel.error,
          additionalData: const <String, dynamic>{
            TraceKeys.category: TraceCategoryIds.network,
            TraceKeys.meta: <String, dynamic>{'requestId': 'a'},
          },
        ),
      ]);

      expect(_outline(timeline), ['burst 0 x1', 'a']);
    });
  });
}
