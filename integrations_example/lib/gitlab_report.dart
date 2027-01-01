/// Bug reports of ISpect as GitLab issues.
///
/// ```dart
/// final gitlab = ISpectGitLabReports(
///   client: Client(),
///   baseUrl: Uri.parse('https://gitlab.example.com'),
///   projectId: 'mobile/shop',
///   authHeaders: () async => {'Authorization': 'Bearer ${await userToken()}'},
/// );
///
/// ISpectOptions(onSendReport: gitlab.send);
/// ```
///
/// The session file is uploaded to the project and linked from the issue.
///
/// Do not ship a service token in the app, since anyone with the build can read
/// it. Point `baseUrl` at your own backend, which adds the token, or use the
/// token of the tester who signed in.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart';
import 'package:ispect/ispect.dart';

/// Creates a GitLab issue for a bug report.
final class ISpectGitLabReports {
  const ISpectGitLabReports({
    required this.client,
    required this.baseUrl,
    required this.projectId,
    required this.authHeaders,
  });

  final Client client;

  /// The address of GitLab, or of a backend that forwards to it.
  final Uri baseUrl;

  /// The number of the project, or its path such as `group/project`.
  final String projectId;

  /// Read before every report, so that a fresh token can be given.
  final FutureOr<Map<String, String>> Function() authHeaders;

  static final _quickAction = RegExp(r'^(\s*)/', multiLine: true);

  /// Returns the address of the new issue.
  ///
  /// GitLab runs a line such as `/close` as a command, so these are escaped.
  Future<String?> send(ISpectReportRequest request) async {
    final headers = await authHeaders();
    final upload = MultipartRequest('POST', _endpoint('uploads'))
      ..headers.addAll(headers)
      ..files.add(
        MultipartFile.fromString(
          'file',
          request.sessionJson,
          filename: request.fileName,
        ),
      );
    final file = _decode(await Response.fromStream(await client.send(upload)));
    final text = request.markdown.replaceAllMapped(
      _quickAction,
      (match) => '${match[1]}\\/',
    );
    final issue = _decode(
      await client.post(
        _endpoint('issues'),
        headers: {...headers, 'Content-Type': 'application/json'},
        body: jsonEncode({
          'title': request.title,
          'description': '$text\n\n${file['markdown']}',
        }),
      ),
    );
    return issue['web_url'] as String?;
  }

  Uri _endpoint(String path) => baseUrl.replace(
    pathSegments: [
      ...baseUrl.pathSegments.where((segment) => segment.isNotEmpty),
      'api',
      'v4',
      'projects',
      projectId,
      path,
    ],
  );

  static Map<String, Object?> _decode(Response response) {
    if (response.statusCode ~/ 100 != 2) {
      throw ClientException(
        'GitLab answered ${response.statusCode}',
        response.request?.url,
      );
    }
    return jsonDecode(response.body) as Map<String, Object?>;
  }
}
