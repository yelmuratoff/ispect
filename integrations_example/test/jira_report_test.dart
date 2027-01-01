import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:integrations_example/jira_report.dart';
import 'package:ispect/ispect.dart';

final _at = DateTime(2026);

final _request = ISpectReportRequest(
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

void main() {
  test('creates the issue in wiki markup and attaches the file', () async {
    final sent = <Request>[];
    final client = MockClient((request) async {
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
    expect(description, isNot(contains('###')));
    expect(description, isNot(contains('h3. Expected')));
    expect(sent.last.headers['X-Atlassian-Token'], 'no-check');
    expect(sent.last.body, contains(_request.sessionJson));
  });

  test('keeps the markup of the text from being read by Jira', () async {
    late String description;
    final client = MockClient((request) async {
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

  test('fails on an error status and attaches nothing', () async {
    var calls = 0;
    final client = MockClient((request) async {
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
    final client = MockClient(
      (request) async => ++calls == 1 ? _created() : Response('no', 413),
    );

    final result = await _reports(client).send(_request);

    expect(result, 'SHOP-7 (the session file was not attached)');
  });
}
