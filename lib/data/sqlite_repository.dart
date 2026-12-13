import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'repository.dart';

/// Lưu dữ liệu vào SQLite trên máy (file `lens_vocab.db`).
class SqliteRepository implements Repository {
  SqliteRepository(this.db);

  final Database db;

  static const dbName = 'lens_vocab.db';

  /// 2: bảng `reviews` thành nhật ký ôn tập, không còn khóa ngoại tới `words`
  /// (ôn được cả từ chưa lưu, xóa từ không làm mất chuỗi ngày học).
  ///
  /// 3: bảng `words` thêm cột `favorite` (CN 26) và `note` (CN 27).
  static const schemaVersion = 3;

  /// [factory]: `databaseFactory` của sqflite trên điện thoại, `databaseFactoryFfi` khi test.
  static Future<SqliteRepository> open(
    DatabaseFactory factory,
    String path,
  ) async {
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          final b = db.batch();
          for (final sql in _schema) {
            b.execute(sql);
          }
          await b.commit(noResult: true);
        },
        onUpgrade: (db, from, _) async {
          if (from < 2) {
            await db.transaction((t) async {
              await t.execute('ALTER TABLE reviews RENAME TO reviews_v1');
              await t.execute(_reviewsTable);
              await t.execute(
                'INSERT INTO reviews (id, word_label, lang, correct, mode, created_at) '
                'SELECT id, word_label, lang, correct, mode, created_at FROM reviews_v1',
              );
              await t.execute('DROP TABLE reviews_v1');
              await t.execute(_reviewsIndex);
            });
          }
          if (from < 3) {
            await db.transaction((t) async {
              await t.execute(
                'ALTER TABLE words ADD COLUMN favorite INTEGER NOT NULL DEFAULT 0',
              );
              await t.execute('ALTER TABLE words ADD COLUMN note TEXT');
            });
          }
        },
      ),
    );
    return SqliteRepository(db);
  }

  static const _schema = [
    'CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
    '''CREATE TABLE words (
      label TEXT PRIMARY KEY,
      image_path TEXT,
      topic TEXT,
      learned INTEGER NOT NULL DEFAULT 0,
      seen INTEGER NOT NULL DEFAULT 1,
      created_at INTEGER NOT NULL,
      box INTEGER NOT NULL DEFAULT 1,
      due_at INTEGER,
      favorite INTEGER NOT NULL DEFAULT 0,
      note TEXT)''',
    '''CREATE TABLE scans (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      label TEXT NOT NULL,
      confidence REAL NOT NULL,
      candidates TEXT NOT NULL,
      image_path TEXT,
      created_at INTEGER NOT NULL)''',
    'CREATE INDEX scans_created ON scans (created_at)',
    _reviewsTable,
    _reviewsIndex,
    '''CREATE TABLE hunts (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      targets TEXT NOT NULL,
      found TEXT NOT NULL,
      score INTEGER NOT NULL DEFAULT 0,
      created_at INTEGER NOT NULL,
      finished_at INTEGER)''',
  ];

  static const _reviewsTable = '''CREATE TABLE reviews (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      word_label TEXT NOT NULL,
      lang TEXT NOT NULL,
      correct INTEGER NOT NULL,
      mode TEXT NOT NULL,
      created_at INTEGER NOT NULL)''';
  static const _reviewsIndex =
      'CREATE INDEX reviews_created ON reviews (created_at)';

  static int _ms(DateTime d) => d.millisecondsSinceEpoch;
  static DateTime _dt(Object? v) =>
      DateTime.fromMillisecondsSinceEpoch(v as int);

  @override
  Future<Map<String, String>> loadSettings() async {
    final rows = await db.query('settings');
    return {for (final r in rows) r['key'] as String: r['value'] as String};
  }

  @override
  Future<void> setSetting(String key, String? value) async {
    if (value == null) {
      await db.delete('settings', where: 'key = ?', whereArgs: [key]);
    } else {
      await db.insert('settings', {
        'key': key,
        'value': value,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  @override
  Future<List<WordRecord>> loadWords() async {
    final rows = await db.query('words', orderBy: 'created_at');
    return [
      for (final r in rows)
        WordRecord(
          label: r['label'] as String,
          createdAt: _dt(r['created_at']),
          imagePath: r['image_path'] as String?,
          topic: r['topic'] as String?,
          learned: r['learned'] == 1,
          seen: r['seen'] as int,
          box: r['box'] as int,
          dueAt: r['due_at'] == null ? null : _dt(r['due_at']),
          favorite: r['favorite'] == 1,
          note: r['note'] as String?,
        ),
    ];
  }

  @override
  Future<void> upsertWord(WordRecord r) => db.insert(
    'words',
    _wordRow(r),
    conflictAlgorithm: ConflictAlgorithm.replace,
  );

  static Map<String, Object?> _wordRow(WordRecord r) => {
    'label': r.label,
    'image_path': r.imagePath,
    'topic': r.topic,
    'learned': r.learned ? 1 : 0,
    'seen': r.seen,
    'created_at': _ms(r.createdAt),
    'box': r.box,
    'due_at': r.dueAt == null ? null : _ms(r.dueAt!),
    'favorite': r.favorite ? 1 : 0,
    'note': r.note,
  };

  @override
  Future<void> deleteWord(String label) =>
      db.delete('words', where: 'label = ?', whereArgs: [label]);

  @override
  Future<List<ScanRecord>> loadScans() async {
    final rows = await db.query('scans', orderBy: 'created_at DESC, id DESC');
    return [
      for (final r in rows)
        ScanRecord(
          id: r['id'] as int,
          label: r['label'] as String,
          confidence: (r['confidence'] as num).toDouble(),
          createdAt: _dt(r['created_at']),
          candidates: Candidate.listFromJson(r['candidates'] as String),
          imagePath: r['image_path'] as String?,
        ),
    ];
  }

  @override
  Future<int> addScan(ScanRecord s) => db.insert('scans', _scanRow(s));

  static Map<String, Object?> _scanRow(ScanRecord s) => {
    'label': s.label,
    'confidence': s.confidence,
    'candidates': Candidate.listToJson(s.candidates),
    'image_path': s.imagePath,
    'created_at': _ms(s.createdAt),
  };

  @override
  Future<void> deleteScan(int id) =>
      db.delete('scans', where: 'id = ?', whereArgs: [id]);

  @override
  Future<void> updateScanLabel(int id, String label) =>
      db.update('scans', {'label': label}, where: 'id = ?', whereArgs: [id]);

  @override
  Future<void> clearScans() => db.delete('scans');

  @override
  Future<List<ReviewRecord>> loadReviews() async {
    final rows = await db.query('reviews', orderBy: 'created_at, id');
    return [
      for (final r in rows)
        if (ReviewMode.values.asNameMap()[r['mode']] case final mode?)
          ReviewRecord(
            label: r['word_label'] as String,
            lang: r['lang'] as String,
            correct: r['correct'] == 1,
            mode: mode,
            createdAt: _dt(r['created_at']),
          ),
    ];
  }

  @override
  Future<void> addReview(ReviewRecord r) => db.insert('reviews', _reviewRow(r));

  static Map<String, Object?> _reviewRow(ReviewRecord r) => {
    'word_label': r.label,
    'lang': r.lang,
    'correct': r.correct ? 1 : 0,
    'mode': r.mode.name,
    'created_at': _ms(r.createdAt),
  };

  @override
  Future<List<HuntRecord>> loadHunts() async {
    final rows = await db.query('hunts', orderBy: 'created_at DESC, id DESC');
    return [
      for (final r in rows)
        HuntRecord(
          id: r['id'] as int,
          targets: [
            for (final e in jsonDecode(r['targets'] as String) as List)
              e as String,
          ],
          found: [
            for (final e in jsonDecode(r['found'] as String) as List)
              e as String,
          ],
          score: r['score'] as int,
          createdAt: _dt(r['created_at']),
          finishedAt: r['finished_at'] == null ? null : _dt(r['finished_at']),
        ),
    ];
  }

  static Map<String, Object?> _huntRow(HuntRecord h) => {
    'targets': jsonEncode(h.targets),
    'found': jsonEncode(h.found),
    'score': h.score,
    'created_at': _ms(h.createdAt),
    'finished_at': h.finishedAt == null ? null : _ms(h.finishedAt!),
  };

  @override
  Future<int> saveHunt(HuntRecord h) async {
    final row = _huntRow(h);
    if (h.id == null) return db.insert('hunts', row);
    await db.update('hunts', row, where: 'id = ?', whereArgs: [h.id]);
    return h.id!;
  }

  @override
  Future<void> clearAll() async {
    await db.transaction((t) async {
      for (final table in ['reviews', 'hunts', 'scans', 'words', 'settings']) {
        await t.delete(table);
      }
    });
  }

  @override
  Future<void> replaceAll({
    required Map<String, String> settings,
    required List<WordRecord> words,
    required List<ScanRecord> scans,
    required List<ReviewRecord> reviews,
    required List<HuntRecord> hunts,
  }) => db.transaction((t) async {
    for (final table in ['reviews', 'hunts', 'scans', 'words', 'settings']) {
      await t.delete(table);
    }
    final b = t.batch();
    for (final e in settings.entries) {
      b.insert('settings', {'key': e.key, 'value': e.value});
    }
    for (final w in words) {
      b.insert(
        'words',
        _wordRow(w),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    for (final s in scans) {
      b.insert('scans', _scanRow(s));
    }
    for (final r in reviews) {
      b.insert('reviews', _reviewRow(r));
    }
    for (final h in hunts) {
      b.insert('hunts', _huntRow(h));
    }
    await b.commit(noResult: true);
  });

  Future<void> close() => db.close();
}
