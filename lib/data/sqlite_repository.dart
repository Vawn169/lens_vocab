import 'package:sqflite/sqflite.dart';

import 'repository.dart';

/// Lưu dữ liệu vào SQLite trên máy (file `lens_vocab.db`).
class SqliteRepository implements Repository {
  SqliteRepository(this.db);

  final Database db;

  static const dbName = 'lens_vocab.db';
  static const schemaVersion = 1;

  /// [factory]: `databaseFactory` của sqflite trên điện thoại, `databaseFactoryFfi` khi test.
  static Future<SqliteRepository> open(DatabaseFactory factory, String path) async {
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
      due_at INTEGER)''',
    '''CREATE TABLE scans (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      label TEXT NOT NULL,
      confidence REAL NOT NULL,
      candidates TEXT NOT NULL,
      image_path TEXT,
      created_at INTEGER NOT NULL)''',
    'CREATE INDEX scans_created ON scans (created_at)',
    '''CREATE TABLE reviews (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      word_label TEXT NOT NULL REFERENCES words (label) ON DELETE CASCADE,
      lang TEXT NOT NULL,
      correct INTEGER NOT NULL,
      mode TEXT NOT NULL,
      created_at INTEGER NOT NULL)''',
    '''CREATE TABLE hunts (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      targets TEXT NOT NULL,
      found TEXT NOT NULL,
      score INTEGER NOT NULL DEFAULT 0,
      created_at INTEGER NOT NULL,
      finished_at INTEGER)''',
  ];

  static int _ms(DateTime d) => d.millisecondsSinceEpoch;
  static DateTime _dt(Object? v) => DateTime.fromMillisecondsSinceEpoch(v as int);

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
      await db.insert('settings', {'key': key, 'value': value}, conflictAlgorithm: ConflictAlgorithm.replace);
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
        ),
    ];
  }

  @override
  Future<void> upsertWord(WordRecord r) => db.insert('words', {
    'label': r.label,
    'image_path': r.imagePath,
    'topic': r.topic,
    'learned': r.learned ? 1 : 0,
    'seen': r.seen,
    'created_at': _ms(r.createdAt),
    'box': r.box,
    'due_at': r.dueAt == null ? null : _ms(r.dueAt!),
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  @override
  Future<void> deleteWord(String label) => db.delete('words', where: 'label = ?', whereArgs: [label]);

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
  Future<int> addScan(ScanRecord s) => db.insert('scans', {
    'label': s.label,
    'confidence': s.confidence,
    'candidates': Candidate.listToJson(s.candidates),
    'image_path': s.imagePath,
    'created_at': _ms(s.createdAt),
  });

  @override
  Future<void> deleteScan(int id) => db.delete('scans', where: 'id = ?', whereArgs: [id]);

  @override
  Future<void> updateScanLabel(int id, String label) => db.update('scans', {'label': label}, where: 'id = ?', whereArgs: [id]);

  @override
  Future<void> clearScans() => db.delete('scans');

  @override
  Future<void> clearAll() async {
    await db.transaction((t) async {
      for (final table in ['reviews', 'hunts', 'scans', 'words', 'settings']) {
        await t.delete(table);
      }
    });
  }

  Future<void> close() => db.close();
}
