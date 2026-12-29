import 'dart:io';

const _name = 'launches.json';

Future<String?> readJournalFile(
  String directory, {
  required int maxBytes,
}) async {
  final file = File('$directory/$_name');
  try {
    if (await file.length() > maxBytes) {
      throw const FormatException('The launch journal is too large');
    }
    return await file.readAsString();
  } on PathNotFoundException {
    return null;
  }
}

Future<void> writeJournalFile(String directory, String contents) async {
  await Directory(directory).create(recursive: true);
  final temporary = File('$directory/$_name.tmp');
  await temporary.writeAsString(contents, flush: true);
  await temporary.rename('$directory/$_name');
}
