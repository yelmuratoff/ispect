import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:integrations_example/jira_report.dart';
import 'package:ispect/ispect.dart';

final _at = DateTime(2026);

final _request = ISpectReportRequest(
  id: '0a1b2c3d4e5f6071',
  title: 'Cart stays empty',
  markdown: '### What went wrong?\n\nCart stays empty',
  report: ISpectBugReport(
    whatHappened: 'Cart [stays] empty',
    expected: '',
    createdAt: _at,
    steps: [
      for (var number = 1; number <= 31; number++)
        SessionStep(
          logId: '$number',
          time: _at,
          kind: SessionStepKind.action,
          text: 'Tap {$number}',
        ),
    ],
  ),
  sessionJson: '{"logs":[]}',
  fileName: 'ispect-report-2026-01-01.json',
);

ISpectJiraReports _reports(Client client) => ISpectJiraReports(
  client: client,
  baseUrl: Uri.parse('https://example.com/jira'),
  projectKey: 'SHOP',
  authHeaders: () => {'Authorization': 'Bearer test'},
);

Response _created() => Response(jsonEncode({'key': 'SHOP-7'}), 201);

/// Finds no earlier issue and leaves the rest to [answer].
MockClient _client(Future<Response> Function(Request request) answer) =>
    MockClient(
      (request) async => request.method == 'GET'
          ? Response('{"issues":[]}', 200)
          : answer(request),
    );

void main() {
  test('creates the issue in wiki markup and attaches the file', () async {
    final sent = <Request>[];
    final client = _client((request) async {
      sent.add(request);
      return sent.length == 1 ? _created() : Response('[]', 200);
    });

    final key = await _reports(client).send(_request);

    expect(key, 'SHOP-7');
    expect(
      [for (final request in sent) request.url.toString()],
      [
        'https://example.com/jira/rest/api/2/issue',
        'https://example.com/jira/rest/api/2/issue/SHOP-7/attachments',
      ],
    );
    final fields =
        (jsonDecode(sent.first.body) as Map<String, Object?>)['fields']!
            as Map<String, Object?>;
    final description = fields['description']! as String;
    expect(fields['summary'], 'Cart stays empty');
    expect(fields['project'], {'key': 'SHOP'});
    expect(
      description,
      startsWith('h3. What went wrong\nCart \\[stays\\] empty\n\nh3. Steps\n'),
    );
    expect(
      description,
      contains('Earlier steps in the file: 1\n# Tap \\{2\\}'),
    );
    expect(description, endsWith('h3. Report ID\n0a1b2c3d4e5f6071'));
    expect(description, isNot(contains('###')));
    expect(description, isNot(contains('h3. Expected')));
    expect(sent.last.headers['X-Atlassian-Token'], 'no-check');
    expect(sent.last.body, contains(_request.sessionJson));
  });

  test('keeps the markup of the text from being read by Jira', () async {
    late String description;
    final client = _client((request) async {
      if (request.url.path.endsWith('/issue')) {
        final body = jsonDecode(request.body) as Map<String, Object?>;
        final fields = body['fields']! as Map<String, Object?>;
        description = fields['description']! as String;
        return _created();
      }
      return Response('[]', 200);
    });

    await _reports(client).send(
      ISpectReportRequest(
        id: _request.id,
        title: 'Markup',
        markdown: '',
        report: ISpectBugReport(
          whatHappened: 'a\\b (!) v1.2\nh1. Big\nbq. Quote',
          expected: '',
          createdAt: _at,
        ),
        sessionJson: '{}',
        fileName: 'report.json',
      ),
    );

    expect(
      description,
      contains('a&#92;b \\(\\!\\) v1.2\nh1\\. Big\nbq\\. Quote'),
    );
  });

  test('writes the code, the details and the failed requests', () async {
    late String description;
    final client = _client((request) async {
      if (request.url.path.endsWith('/issue')) {
        final body = jsonDecode(request.body) as Map<String, Object?>;
        final fields = body['fields']! as Map<String, Object?>;
        description = fields['description']! as String;
        return _created();
      }
      return Response('[]', 200);
    });

    await _reports(client).send(
      ISpectReportRequest(
        id: _request.id,
        title: 'Cart',
        markdown: '',
        report: ISpectBugReport(
          whatHappened: 'Cart',
          expected: '',
          createdAt: _at,
          about: SessionStep(
            logId: '1',
            time: _at,
            kind: SessionStepKind.error,
            text: 'StateError',
          ),
          errorCode: '0a1b2c3d',
          fields: const [
            ISpectReportFieldValue(
              id: 'severity',
              label: 'Severity',
              value: 'Major',
            ),
          ],
        ),
        sessionJson: '{}',
        fileName: 'report.json',
        failedRequests: [
          ISpectFailedRequest(
            method: 'GET',
            url: 'https://api.test/cart',
            time: _at,
            status: '500',
            count: 2,
          ),
        ],
      ),
    );

    expect(
      description,
      contains('h3. Error\nStateError\nError code: 0a1b2c3d'),
    );
    expect(description, contains('h3. Details\n* Severity\\: Major'));
    expect(
      description,
      contains(
        'h3. Failed requests\n* GET https\\://api.test/cart 500 2 times',
      ),
    );
  });

  test('returns the issue that holds the report already', () async {
    final asked = <Uri>[];
    final client = MockClient((request) async {
      asked.add(request.url);
      return Response(
        jsonEncode({
          'issues': [
            {
              'key': 'SHOP-1',
              'fields': {'description': 'Another'},
            },
            {
              'key': 'SHOP-2',
              'fields': {'description': 'h3. Report ID\n${_request.id}'},
            },
          ],
        }),
        200,
      );
    });

    expect(await _reports(client).send(_request), 'SHOP-2');
    expect(asked.single.path, '/jira/rest/api/2/search/jql');
    expect(asked.single.queryParameters, {
      'jql': 'project = "SHOP" AND description ~ "0a1b2c3d4e5f6071"',
      'fields': 'description',
    });
  });

  for (final answer in [Response('no', 404), Response('{}', 200)]) {
    test('sends when the search answers ${answer.body}', () async {
      final client = MockClient(
        (request) async => request.method == 'GET'
            ? answer
            : request.url.path.endsWith('/issue')
            ? _created()
            : Response('[]', 200),
      );

      expect(await _reports(client).send(_request), 'SHOP-7');
    });
  }

  test('fails on an error status and attaches nothing', () async {
    var calls = 0;
    final client = _client((request) async {
      calls++;
      return Response('no', 400);
    });

    await expectLater(
      _reports(client).send(_request),
      throwsA(isA<ClientException>()),
    );

    expect(calls, 1);
  });

  test('keeps the key when the file is not attached', () async {
    var calls = 0;
    final client = _client(
      (request) async => ++calls == 1 ? _created() : Response('no', 413),
    );

    final result = await _reports(client).send(_request);

    expect(result, 'SHOP-7 (the session file was not attached)');
  });
}
