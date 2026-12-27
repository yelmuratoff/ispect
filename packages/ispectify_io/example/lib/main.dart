import 'dart:convert';
import 'dart:io';

import 'package:ispectify/ispectify.dart';
import 'package:ispectify_io/ispectify_io.dart';

/// Run with `dart run --define=ISPECT_ENABLED=true example/lib/main.dart`.
Future<void> main() async {
  final logger = ISpectLogger();
  ISpectHttpOverrides.install(logger: logger);

  final client = HttpClient();
  try {
    final request = await client.getUrl(Uri.parse('https://example.com'));
    final response = await request.close();
    await response.transform(utf8.decoder).drain<void>();
  } finally {
    client.close();
  }
}
