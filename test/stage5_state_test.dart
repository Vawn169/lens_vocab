import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/data/sqlite_repository.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/mock_data.dart';

void main() {
  sqfliteFfiInit();
  late Directory tmp;
  late String path;
  final opened = <SqliteRepository>[];
  var now = DateTime(2026, 12, 11, 20);

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('lv_s5_');
    path = p.join(tmp.path, SqliteRepository.dbName);
    now = DateTime(2026, 12, 11, 20);
  });
  tearDown(() async {
    for (final r in opened) {
      await r.close();
    }
    opened.clear();
    tmp.deleteSync(recursive: true);
  });

  Future<SqliteRepository> openRepo() async {
    final r = await SqliteRepository.open(databaseFactoryFfi, path);
    opened.add(r);
    return r;
  }

  Future<AppState> launch() async => AppState.load(
    repo: await openRepo(),
    dict: mockDictionary(),
    clock: () => now,
  );

  test(
    'CN 18–20: trả lời đổi hộp Leitner, ghi bảng reviews, còn sau khi mở lại',
    () async {
      var s = await launch();
      s.save(wordById('cup'));
      s.save(wordById('chair'));
      expect(s.dueWords().map((w) => w.word.id), [
        'cup',
        'chair',
      ], reason: 'từ mới đều đến hạn');

      s.recordReview(
        wordById('cup'),
        lang: 'ja',
        correct: true,
        mode: ReviewMode.quiz,
      );
      s.recordReview(
        wordById('chair'),
        lang: 'en',
        correct: false,
        mode: ReviewMode.flashcard,
      );
      s.recordReview(
        wordById('cup'),
        lang: 'ja',
        correct: true,
        mode: ReviewMode.quiz,
        schedule: false,
      );
      await s.flush();

      s = await launch();
      final cup = s.savedOf(wordById('cup'))!.record;
      expect(cup.box, 2, reason: 'lần thứ 2 không đổi lịch');
      expect(cup.dueAt, DateTime(2026, 12, 12));
      expect(s.savedOf(wordById('chair'))!.record.box, 1);
      expect(s.dueWords().map((w) => w.word.id), [
        'chair',
      ], reason: 'cup chưa tới hạn');
      expect(s.boxCounts(), [1, 1, 0, 0, 0]);
      expect(
        [for (final r in s.reviews) (r.label, r.lang, r.correct, r.mode)],
        [
          ('cup', 'ja', true, ReviewMode.quiz),
          ('chair', 'en', false, ReviewMode.flashcard),
          ('cup', 'ja', true, ReviewMode.quiz),
        ],
      );

      now = DateTime(2026, 12, 12, 8);
      expect(s.dueWords().map((w) => w.word.id), [
        'chair',
        'cup',
      ], reason: 'hôm sau cup đến hạn, hộp thấp trước');
    },
  );

  test('CN 18: ôn từ chưa có trong sổ vẫn ghi được (không còn khóa ngoại); xóa từ không mất lịch sử ôn', () async {
    var s = await launch();
    s.recordReview(
      wordById('book'),
      lang: 'en',
      correct: true,
      mode: ReviewMode.quiz,
    );
    s.save(wordById('cup'));
    s.recordReview(
      wordById('cup'),
      lang: 'en',
      correct: true,
      mode: ReviewMode.quiz,
    );
    s.remove(wordById('cup'));
    await s.flush();
    s = await launch();
    expect(s.reviews.map((r) => r.label), ['book', 'cup']);
  });

  test('CN 21: chuỗi ngày học tính cả các lần ôn tập', () async {
    final s = await launch();
    for (final d in [9, 10, 11]) {
      now = DateTime(2026, 12, d, 21);
      s.recordReview(
        wordById('cup'),
        lang: 'en',
        correct: d != 10,
        mode: ReviewMode.quiz,
      );
    }
    expect(s.scans, isEmpty);
    expect(s.saved, isEmpty);
    expect(s.streakDays, 3);
    await s.flush();
  });

  test('CN 22: săn đồ vật cộng điểm, ghi reviews, đủ 5 món thì kết thúc, còn sau khi mở lại', () async {
    var s = await launch();
    s.startHunt(['cup', 'chair', 'laptop', 'book', 'phone']);
    expect(s.huntCheck(const [Candidate('Table', 0.9)]), isEmpty);
    expect(
      s.huntCheck(const [Candidate('Cup', 0.9), Candidate('Chair', 0.4)]),
      ['cup', 'chair'],
    );
    expect(
      s.huntCheck(const [Candidate('cup', 0.9)]),
      isEmpty,
      reason: 'đã tìm rồi thì không cộng nữa',
    );
    await s.flush();

    s = await launch();
    var h = s.hunt!;
    expect(h.active, isTrue);
    expect(h.found, ['cup', 'chair']);
    expect(h.score, 20);
    expect(
      [for (final r in s.reviews) (r.label, r.mode, r.correct)],
      [('cup', ReviewMode.hunt, true), ('chair', ReviewMode.hunt, true)],
    );

    s.huntCheck(const [
      Candidate('laptop', 0.8),
      Candidate('book', 0.7),
      Candidate('phone', 0.6),
    ]);
    h = s.hunt!;
    expect(h.active, isFalse);
    expect(h.score, 50);
    expect(s.bestHuntScore, 50);
    expect(
      s.huntCheck(const [Candidate('cup', 0.9)]),
      isEmpty,
      reason: 'lượt săn đã xong',
    );

    s.startHunt(['cup', 'apple', 'book', 'chair', 'phone']);
    s.huntCheck(const [Candidate('apple', 0.9)]);
    s.endHunt();
    await s.flush();
    s = await launch();
    expect(s.hunt!.active, isFalse);
    expect(s.hunt!.score, 10);
    expect(s.bestHuntScore, 50);
    final rows = await opened.last.db.query('hunts');
    expect(rows.length, 2, reason: 'mỗi lượt săn chỉ 1 dòng');
  });

  test('xóa toàn bộ dữ liệu xóa cả lịch sử ôn và lượt săn', () async {
    var s = await launch();
    s.recordReview(
      wordById('cup'),
      lang: 'en',
      correct: true,
      mode: ReviewMode.quiz,
    );
    s.startHunt(['cup']);
    await s.clearAll();
    expect(s.reviews, isEmpty);
    expect(s.hunt, isNull);
    s = await launch();
    expect(s.reviews, isEmpty);
    expect(s.hunt, isNull);
  });

  test('nâng database từ bản 1 (Giai đoạn 1–4) lên bản 2: giữ dữ liệu, bỏ khóa ngoại của reviews', () async {
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE words (label TEXT PRIMARY KEY, image_path TEXT, topic TEXT, learned INTEGER NOT NULL DEFAULT 0, '
            'seen INTEGER NOT NULL DEFAULT 1, created_at INTEGER NOT NULL, box INTEGER NOT NULL DEFAULT 1, due_at INTEGER)',
          );
          await db.execute(
            'CREATE TABLE scans (id INTEGER PRIMARY KEY AUTOINCREMENT, label TEXT NOT NULL, confidence REAL NOT NULL, '
            'candidates TEXT NOT NULL, image_path TEXT, created_at INTEGER NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE reviews (id INTEGER PRIMARY KEY AUTOINCREMENT, word_label TEXT NOT NULL REFERENCES words (label) ON DELETE CASCADE, '
            'lang TEXT NOT NULL, correct INTEGER NOT NULL, mode TEXT NOT NULL, created_at INTEGER NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE hunts (id INTEGER PRIMARY KEY AUTOINCREMENT, targets TEXT NOT NULL, found TEXT NOT NULL, '
            'score INTEGER NOT NULL DEFAULT 0, created_at INTEGER NOT NULL, finished_at INTEGER)',
          );
        },
      ),
    );
    final t = DateTime(2026, 12, 1).millisecondsSinceEpoch;
    await old.insert('settings', {'key': 'langs', 'value': 'en,fr'});
    await old.insert('words', {'label': 'cup', 'created_at': t});
    await old.insert('reviews', {
      'word_label': 'cup',
      'lang': 'en',
      'correct': 1,
      'mode': 'quiz',
      'created_at': t,
    });
    await old.close();

    final r = await openRepo();
    expect(await r.db.getVersion(), SqliteRepository.schemaVersion);
    expect((await r.loadSettings())['langs'], 'en,fr');
    expect((await r.loadWords()).single.label, 'cup');
    expect((await r.loadReviews()).single.label, 'cup');
    await r.addReview(
      ReviewRecord(
        label: 'NotSaved',
        lang: 'en',
        correct: false,
        mode: ReviewMode.hunt,
        createdAt: DateTime(2026, 12, 2),
      ),
    );
    await r.deleteWord('cup');
    expect((await r.loadReviews()).map((e) => e.label), ['cup', 'NotSaved']);
  });
}
