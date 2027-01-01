import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:integrations_example/gitlab_report.dart';
import 'package:ispect/ispect.dart';

final _request = ISpectReportRequest(
  title: 'Cart stays empty',
  markdown: '### What went wrong?\n\nCart stays empty',
  report: ISpectBugReport(
    whatHappened: 'Cart stays empty',
    expected: '',
    createdAt: DateTime(2026),
  ),
  sessionJson: '{"logs":[]}',
  fileName: 'ispect-report-2026-01-01.json',
);

ISpectGitLabReports _reports(Client client) => ISpectGitLabReports(
  client: client,
  baseUrl: Uri.parse('https://gitlab.example.com/'),
  projectId: 'mobile/shop',
  authHeaders: () => {'Authorization': 'Bearer test'},
);

void main() {
  test('uploads the file and links it from the new issue', () async {
    final sent = <Request>[];
    final client = MockClient((request) async {
      sent.add(request);
      return Response(
        jsonEncode(
          sent.length == 1
              ? {'markdown': '[report.json](/uploads/1/report.json)'}
              : {
                  'web_url':
                      'https://gitlab.example.com/mobile/shop/-/issues/7',
                },
        ),
        201,
      );
    });

    final link = await _reports(client).send(_request);

    expect(link, 'https://gitlab.example.com/mobile/shop/-/issues/7');
    expect(
      [for (final request in sent) request.url.toString()],
      [
        'https://gitlab.example.com/api/v4/projects/mobile%2Fshop/uploads',
        'https://gitlab.example.com/api/v4/projects/mobile%2Fshop/issues',
      ],
    );
    expect(
      sent.map((request) => request.headers['Authorization']),
      everyElement('Bearer test'),
    );
    expect(sent.first.body, contains(_request.sessionJson));
    expect(sent.first.body, contains(_request.fileName));
    expect(jsonDecode(sent.last.body), {
      'title': 'Cart stays empty',
      'description':
          '${_request.markdown}\n\n[report.json](/uploads/1/report.json)',
    });
  });

  test('keeps GitLab from running a typed line as a command', () async {
    final bodies = <String>[];
    final client = MockClient((request) async {
      bodies.add(request.body);
      return Response(jsonEncode({'markdown': '[a](/b)'}), 201);
    });

    await _reports(client).send(
      ISpectReportRequest(
        title: _request.title,
        markdown: 'Opened a/b\n/close\n  /assign @someone',
        report: _request.report,
        sessionJson: _request.sessionJson,
        fileName: _request.fileName,
      ),
    );

    expect(
      (jsonDecode(bodies.last) as Map<String, Object?>)['description'],
      startsWith('Opened a/b\n\\/close\n  \\/assign @someone\n'),
    );
  });

  test('fails on an error status and creates no issue', () async {
    var calls = 0;
    final client = MockClient((request) async {
      calls++;
      return Response('no', 403);
    });

    await expectLater(
      _reports(client).send(_request),
      throwsA(isA<ClientException>()),
    );

    expect(calls, 1);
  });

  test('fails when the upload works and the issue does not', () async {
    var calls = 0;
    final client = MockClient(
      (request) async => ++calls == 1
          ? Response(jsonEncode({'markdown': '[a](/b)'}), 201)
          : Response('no', 500),
    );

    await expectLater(
      _reports(client).send(_request),
      throwsA(isA<ClientException>()),
    );
  });
}
