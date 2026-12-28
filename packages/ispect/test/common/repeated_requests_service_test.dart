import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/observers/transition.dart';
import 'package:ispect/src/common/services/repeated_requests_service.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final t0 = DateTime(2026, 1, 1, 12);

  ISpectLogData request(
    String id, {
    required int startMs,
    String method = 'GET',
    String? url,
    Object? body,
  }) => ISpectLogData(
    'request $id',
    time: t0.add(Duration(milliseconds: startMs)),
    key: ISpectLogType.httpRequest.key,
    additionalData: <String, dynamic>{
      TraceKeys.category: TraceCategoryIds.network,
      TraceKeys.operation: method,
      TraceKeys.target: url ?? 'https://api.example.com/users/$id',
      TraceKeys.meta: <String, dynamic>{
        'requestId': id,
        if (body != null)
          NetworkJsonKeys.requestData: <String, dynamic>{
            NetworkJsonKeys.data: body,
          },
      },
    },
  );

  List<ISpectLogData> calls(int count, {int everyMs = 500}) => [
    for (var i = 0; i < count; i++) request('${i + 1}', startMs: i * everyMs),
  ];

  ISpectLogData route(TransitionType type, String name, {required int atMs}) {
    Route<void> named(String name) => PageRouteBuilder<void>(
      settings: RouteSettings(name: name),
      pageBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    return ISpectLogData(
      buildRouteLogMessage(
        type: type,
        route: named(name),
        previousRoute: named('/previous'),
        enableArgumentRedaction: true,
        globalRedactionEnabled: true,
      ),
      time: t0.add(Duration(milliseconds: atMs)),
      key: ISpectLogType.route.key,
    );
  }

  List<RepeatedRequestFinding> find(List<ISpectLogData> logs) =>
      RepeatedRequestsService().find(logs, source: logs);

  test('five calls with different ids within three seconds are found', () {
    final finding = find(calls(5)).single;

    expect(finding.method, 'GET');
    expect(finding.host, 'api.example.com');
    expect(finding.path, '/users/{id}');
    expect(finding.operation, isNull);
    expect(finding.screen, isNull);
    expect(finding.count, 5);
    expect(finding.span, const Duration(seconds: 2));
    final ids = finding.requests.map((r) => r.requestId);
    expect(ids, ['1', '2', '3', '4', '5']);
  });

  test('four calls are not found', () {
    expect(find(calls(4)), isEmpty);
  });

  test('polling every second for a minute is not found', () {
    expect(find(calls(60, everyMs: 1000)), isEmpty);
  });

  test('overlapping windows merge and separate bursts do not', () {
    final logs = [
      ...calls(8),
      for (var i = 0; i < 5; i++)
        request('${100 + i}', startMs: 60000 + i * 100),
    ];

    expect(find(logs).map((finding) => finding.count), [8, 5]);
  });

  test('methods and hosts stay apart', () {
    final logs = [
      for (var i = 0; i < 3; i++) ...[
        request('g$i', startMs: i * 100, url: 'https://a.example.com/x'),
        request('h$i', startMs: i * 100, url: 'https://b.example.com/x'),
        request(
          'p$i',
          startMs: i * 100,
          method: 'POST',
          url: 'https://a.example.com/x',
        ),
      ],
    ];

    expect(find(logs), isEmpty);
  });

  test('two GraphQL operations on one path stay apart', () {
    final logs = [
      for (var i = 0; i < 10; i++)
        request(
          '$i',
          startMs: i * 100,
          method: 'POST',
          url: 'https://api.example.com/graphql',
          body: <String, dynamic>{
            'operationName': i.isEven ? 'User' : 'Orders',
          },
        ),
    ];

    final summary = find(logs).map((f) => (f.operation, f.count));

    expect(summary, [('User', 5), ('Orders', 5)]);
  });

  test('the newest route before the calls names the screen', () {
    final logs = [
      route(TransitionType.push, '/home', atMs: -2000),
      route(TransitionType.pop, '/profile', atMs: -1000),
      route(TransitionType.remove, '/removed', atMs: -500),
      ...calls(5),
      route(TransitionType.push, '/later', atMs: 100),
    ];

    expect(find(logs).single.screen, '/profile');
  });

  test('route logs that the filters hide still name the screen', () {
    final filtered = calls(5);
    final source = [
      route(TransitionType.push, '/home', atMs: -1000),
      ...filtered,
    ];

    final found = RepeatedRequestsService().find(filtered, source: source);

    expect(found.single.screen, '/home');
  });

  test('the result is cached by list identity', () {
    final service = RepeatedRequestsService();
    final logs = calls(5);

    final first = service.find(logs, source: logs);

    expect(service.find(logs, source: logs), same(first));
    expect(service.find([...logs], source: logs), isNot(same(first)));
  });
}
