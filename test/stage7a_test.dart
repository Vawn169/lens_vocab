import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/badges.dart';
import 'package:lens_vocab/data/daily.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/data/sqlite_repository.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/helpers.dart';
import 'support/memory_repository.dart';
import 'support/mock_data.dart';

void main() {
  sqfliteFfiInit();

  group('database bản 3', () {
    late Directory tmp;
    late String path;
    final opened = <SqliteRepository>[];

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('lv_s7a_');
      path = p.join(tmp.path, SqliteRepository.dbName);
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

    test(
      'nâng từ bản 2 lên bản 3: giữ dữ liệu cũ, thêm cột yêu thích và ghi chú',
      () async {
        final old = await databaseFactoryFfi.openDatabase(
          path,
          options: OpenDatabaseOptions(
            version: 2,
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
                'CREATE TABLE reviews (id INTEGER PRIMARY KEY AUTOINCREMENT, word_label TEXT NOT NULL, '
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
        await old.insert('settings', {'key': 'langs', 'value': 'ja'});
        await old.insert('words', {
          'label': 'cup',
          'created_at': t,
          'learned': 1,
          'seen': 3,
          'box': 2,
          'topic': 'kitchen',
        });
        await old.insert('reviews', {
          'word_label': 'cup',
          'lang': 'ja',
          'correct': 1,
          'mode': 'quiz',
          'created_at': t,
        });
        await old.close();

        final r = await openRepo();
        expect(await r.db.getVersion(), 3);
        final w = (await r.loadWords()).single;
        expect(w.label, 'cup');
        expect(w.learned, isTrue);
        expect(w.seen, 3);
        expect(w.box, 2);
        expect(w.topic, 'kitchen');
        expect(w.favorite, isFalse);
        expect(w.note, isNull);
        expect((await r.loadReviews()).single.label, 'cup');
        expect((await r.loadSettings())['langs'], 'ja');

        await r.upsertWord(
          w.copy()
            ..favorite = true
            ..note = 'Cup = cốc',
        );
        final again = (await r.loadWords()).single;
        expect(again.favorite, isTrue);
        expect(again.note, 'Cup = cốc');
      },
    );

    test('CN 26 + 27: yêu thích và ghi chú còn sau khi mở lại app', () async {
      var s = await AppState.load(
        repo: await openRepo(),
        dict: mockDictionary(),
      );
      s.save(wordById('cup'));
      s.save(wordById('apple'));
      s.setFavorite(wordById('cup'), true);
      s.setNote(wordById('cup'), '  Uống trà bằng cup  ');
      s.setNote(wordById('apple'), 'tạm');
      s.setNote(wordById('apple'), '   ');
      await s.flush();
      await opened.removeLast().close();

      s = await AppState.load(repo: await openRepo(), dict: mockDictionary());
      final cup = s.savedOf(wordById('cup'))!;
      expect(cup.favorite, isTrue);
      expect(cup.note, 'Uống trà bằng cup', reason: 'bỏ khoảng trắng hai đầu');
      expect(s.savedOf(wordById('apple'))!.favorite, isFalse);
      expect(
        s.savedOf(wordById('apple'))!.note,
        isNull,
        reason: 'ghi chú rỗng = xóa',
      );
    });
  });

  group('CN 25: từ của ngày', () {
    test(
      'cố định trong ngày, chưa có trong sổ, sang ngày mới thì đổi',
      () async {
        var now = DateTime(2026, 12, 13, 9);
        final repo = MemoryRepository();
        final s = await AppState.load(
          repo: repo,
          dict: mockDictionary(),
          clock: () => now,
        );
        s.save(wordById('cup'));
        s.save(wordById('apple'));
        final w = s.wordOfDay()!;
        expect(['cup', 'apple'], isNot(contains(w.id)));
        now = DateTime(2026, 12, 13, 23);
        expect(s.wordOfDay()!.id, w.id);

        // Lưu từ của ngày vào sổ: hôm nay vẫn giữ từ đó.
        s.save(w);
        expect(s.wordOfDay()!.id, w.id);

        now = DateTime(2026, 12, 14, 8);
        final next = s.wordOfDay()!;
        expect(next.id, isNot(w.id));
        expect(s.isSaved(next), isFalse);
        await s.flush();

        // Mở lại app cùng ngày: vẫn là từ đó.
        final again = await AppState.load(
          repo: repo,
          dict: mockDictionary(),
          clock: () => now,
        );
        expect(again.wordOfDay()!.id, next.id);
      },
    );

    test('chọn theo ngày, không phụ thuộc lần gọi', () {
      final list = ['a', 'b', 'c', 'd', 'e'];
      final d = DateTime(2026, 12, 13);
      expect(
        pickWordOfDay(d, list),
        pickWordOfDay(DateTime(2026, 12, 13, 22), list),
      );
      expect(pickWordOfDay(d, const []), isNull);
      final week = {
        for (var i = 0; i < 7; i++)
          pickWordOfDay(DateTime(2026, 12, 13 + i), list),
      };
      expect(week.length, greaterThan(1));
    });

    test(
      'nội dung thông báo nhắc học kèm từ của ngày, khớp với thẻ hôm đó',
      () async {
        final now = DateTime(2026, 12, 13, 9);
        final s = await AppState.load(
          repo: MemoryRepository(),
          dict: mockDictionary(),
          clock: () => now,
        );
        final bodies = s.reminderBodies(
          const TimeOfDay(hour: 20, minute: 0),
          days: 3,
        );
        expect(bodies, hasLength(3));
        // 20:00 hôm nay chưa qua nên thông báo đầu tiên là của hôm nay.
        final today = s.wordOfDay()!;
        expect(bodies.first, contains(today.vi));
        expect(bodies.first, contains(today.nameIn(s.langs.first)));
        expect(bodies.first, startsWith('Từ của ngày:'));
      },
    );
  });

  group('CN 28: huy hiệu', () {
    test('có ít nhất 8 huy hiệu, mã không trùng', () {
      expect(badgeDefs.length, greaterThanOrEqualTo(8));
      expect(badgeDefs.map((b) => b.id).toSet(), hasLength(badgeDefs.length));
    });

    test('chuỗi ngày dài nhất', () {
      expect(computeLongestStreak(const []), 0);
      expect(
        computeLongestStreak([
          DateTime(2026, 12, 1, 8),
          DateTime(2026, 12, 1, 22),
          DateTime(2026, 12, 2),
          DateTime(2026, 12, 3),
          DateTime(2026, 12, 5),
          DateTime(2026, 12, 6),
        ]),
        3,
      );
    });

    test('tính từ dữ liệu thật: lưu từ, ôn tập, đố vui đúng hết, săn đủ, nhiều ngôn ngữ', () async {
      final now = DateTime(2026, 12, 13, 9);
      final s = await AppState.load(
        repo: MemoryRepository(),
        dict: mockDictionary(),
        clock: () => now,
      );
      BadgeStatus of(String id) => s.badges().firstWhere((b) => b.def.id == id);
      expect(s.badges().where((b) => b.earned), isEmpty);

      s.save(wordById('cup'));
      expect(of('first_word').earned, isTrue);
      expect(of('words_10').progress, 1);

      for (final l in ['ja', 'fr', 'de']) {
        s.recordReview(
          wordById('cup'),
          lang: l,
          correct: true,
          mode: ReviewMode.quiz,
        );
      }
      expect(of('three_langs').earned, isTrue);
      expect(of('reviews_100').value, 3);

      s.recordQuizResult(4, 5);
      expect(of('quiz_perfect').earned, isFalse);
      s.recordQuizResult(5, 5);
      expect(of('quiz_perfect').earned, isTrue);

      s.startHunt(['cup']);
      s.huntCheck([const Candidate('cup', 0.9)]);
      expect(of('hunt_full').earned, isTrue);
    });

    test('báo huy hiệu mới đúng 1 lần; dữ liệu cũ khi mới cập nhật không bị báo dồn', () async {
      final repo = MemoryRepository();
      final t = DateTime(2026, 12, 1);
      repo.words['cup'] = WordRecord(label: 'cup', createdAt: t);
      var s = await AppState.load(
        repo: repo,
        dict: mockDictionary(),
        clock: () => t,
      );
      expect(
        s.takeNewBadges(),
        isEmpty,
        reason: 'đã đạt từ trước khi có tính năng',
      );

      s.recordQuizResult(5, 5);
      expect(s.takeNewBadges().map((b) => b.id), ['quiz_perfect']);
      expect(s.takeNewBadges(), isEmpty);
      await s.flush();

      s = await AppState.load(
        repo: repo,
        dict: mockDictionary(),
        clock: () => t,
      );
      expect(
        s.takeNewBadges(),
        isEmpty,
        reason: 'đã báo thì mở lại không báo nữa',
      );
      expect(s.perfectQuizzes, 1);
    });
  });

  group('CN 29: mục tiêu hằng ngày', () {
    test('mặc định 10, chỉ nhận 5/10/20, đếm lượt ôn hôm nay', () async {
      var now = DateTime(2026, 12, 13, 9);
      final repo = MemoryRepository();
      var s = await AppState.load(
        repo: repo,
        dict: mockDictionary(),
        clock: () => now,
      );
      expect(s.dailyGoal, 10);
      s.setDailyGoal(7);
      expect(s.dailyGoal, 10);
      s.setDailyGoal(5);
      expect(s.dailyGoal, 5);

      s.recordReview(
        wordById('cup'),
        lang: 'en',
        correct: true,
        mode: ReviewMode.quiz,
      );
      s.recordReview(
        wordById('cup'),
        lang: 'en',
        correct: false,
        mode: ReviewMode.flashcard,
      );
      s.recordReview(
        wordById('cup'),
        lang: 'en',
        correct: true,
        mode: ReviewMode.speak,
      );
      expect(s.reviewsToday(), 3);
      now = DateTime(2026, 12, 14, 7);
      expect(s.reviewsToday(), 0);
      await s.flush();

      s = await makeState(repo: repo, now: now);
      expect(s.dailyGoal, 5);
    });

    test('xóa toàn bộ dữ liệu thì trả mục tiêu, huy hiệu, từ yêu thích về mặc định', () async {
      final s = await makeState(seed: true);
      s.setDailyGoal(20);
      s.setFavorite(wordById('apple'), true);
      s.recordQuizResult(5, 5);
      await s.clearAll();
      expect(s.dailyGoal, 10);
      expect(s.perfectQuizzes, 0);
      expect(s.badges().where((b) => b.earned), isEmpty);
    });
  });
}
