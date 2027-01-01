@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';

void main() {
  late Directory root;
  late ISpectFileReportStore store;
  late Directory folder;

  Future<String> path() async => root.path;

  setUp(() {
    root = Directory.systemTemp.createTempSync('ispect-report-store-');
    folder = Directory('${root.path}/ispect_reports');
    store = ISpectFileReportStore(directory: path);
  });

  tearDown(() => root.deleteSync(recursive: true));

  group('ISpectFileReportStore', () {
    test('is empty before the first write', () async {
      expect(await store.keys(), isEmpty);
      expect(await store.read('draft'), isNull);
      await store.delete('draft');
      expect(folder.existsSync(), isFalse);
    });

    test('gives back what another instance wrote', () async {
      await store.write('draft', 'first');
      await store.write('draft', 'Қате 🙂');

      final other = ISpectFileReportStore(directory: path);

      expect(await other.keys(), ['draft']);
      expect(await other.read('draft'), 'Қате 🙂');
      await other.delete('draft');
      expect(await store.keys(), isEmpty);
    });

    test('keeps others out of its directory', () async {
      await store.write('draft', 'text');

      expect(folder.statSync().mode & 0x3f, 0);
    }, skip: !(Platform.isMacOS || Platform.isLinux));

    test('lists and deletes what an interrupted write left', () async {
      await store.write('draft', 'text');
      File('${folder.path}/unsent-report-1.json.tmp').writeAsStringSync('half');

      expect(await store.keys(), containsAll(['draft', 'unsent-report-1']));
      expect(await store.read('unsent-report-1'), isNull);
      await store.delete('unsent-report-1');

      expect(folder.listSync(), hasLength(1));
    });

    test('refuses a key that leaves its directory', () async {
      for (final key in ['../draft', 'a/b', r'a\b', '', '.']) {
        await expectLater(store.write(key, ''), throwsArgumentError);
        await expectLater(store.read(key), throwsArgumentError);
        await expectLater(store.delete(key), throwsArgumentError);
      }
    });

    test('equals a store of the same directory', () {
      expect(ISpectFileReportStore(), ISpectFileReportStore());
      expect(store, ISpectFileReportStore(directory: path));
      expect(store, isNot(ISpectFileReportStore()));
    });
  });
}
