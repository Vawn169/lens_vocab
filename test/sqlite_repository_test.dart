import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/data/sqlite_repository.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late Directory tmp;
  late String path;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('lv_db_');
    path = p.join(tmp.path, SqliteRepository.dbName);
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  Future<SqliteRepository> open() => SqliteRepository.open(databaseFactoryFfi, path);

  test('tạo đủ 5 bảng', () async {
    final r = await open();
    final rows = await r.db.query('sqlite_master', where: "type = 'table' AND name NOT LIKE 'sqlite_%'");
    expect(rows.map((e) => e['name']).toSet(), {'settings', 'words', 'scans', 'reviews', 'hunts'});
    await r.close();
  });

  test('cài đặt, từ và lịch sử vẫn còn sau khi đóng rồi mở lại database', () async {
    final t = DateTime(2026, 12, 10, 9, 30);
    var r = await open();
    await r.setSetting('langs', 'en,fr');
    await r.setSetting('dark_mode', '1');
    await r.setSetting('dark_mode', null);
    await r.upsertWord(WordRecord(label: 'Cup', createdAt: t, imagePath: '/x/a.jpg', topic: 'kitchen'));
    final w = WordRecord(label: 'Chair', createdAt: t.add(const Duration(minutes: 1)));
    await r.upsertWord(w);
    w
      ..learned = true
      ..seen = 3
      ..box = 2
      ..dueAt = t.add(const Duration(days: 1));
    await r.upsertWord(w);
    final id = await r.addScan(ScanRecord(label: 'Cup', confidence: 0.9, createdAt: t, candidates: const [Candidate('Cup', 0.9), Candidate('Saucer', 0.4)]));
    await r.addScan(ScanRecord(label: 'Volcano', confidence: 0.5, createdAt: t.add(const Duration(hours: 1))));
    await r.close();

    r = await open();
    expect(await r.loadSettings(), {'langs': 'en,fr'});
    final words = await r.loadWords();
    expect(words.map((e) => e.label), ['Cup', 'Chair']);
    expect(words[0].imagePath, '/x/a.jpg');
    expect(words[0].topic, 'kitchen');
    expect(words[1].learned, isTrue);
    expect(words[1].seen, 3);
    expect(words[1].box, 2);
    expect(words[1].dueAt, t.add(const Duration(days: 1)));
    final scans = await r.loadScans();
    expect(scans.map((e) => e.label), ['Volcano', 'Cup']);
    expect(scans[1].id, id);
    expect(scans[1].candidates.map((c) => c.label), ['Cup', 'Saucer']);
    expect(scans[1].candidates[1].confidence, closeTo(0.4, 1e-9));

    await r.deleteScan(id);
    expect((await r.loadScans()).map((e) => e.label), ['Volcano']);
    await r.deleteWord('Cup');
    expect((await r.loadWords()).map((e) => e.label), ['Chair']);
    await r.clearScans();
    expect(await r.loadScans(), isEmpty);
    await r.close();
  });

  test('clearAll xóa sạch mọi bảng', () async {
    final r = await open();
    await r.setSetting('onboarded', '1');
    await r.upsertWord(WordRecord(label: 'Cup', createdAt: DateTime(2026)));
    await r.addScan(ScanRecord(label: 'Cup', confidence: 1, createdAt: DateTime(2026)));
    await r.clearAll();
    expect(await r.loadSettings(), isEmpty);
    expect(await r.loadWords(), isEmpty);
    expect(await r.loadScans(), isEmpty);
    await r.close();
  });
}
