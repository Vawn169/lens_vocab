import 'package:lens_vocab/data/repository.dart';

/// Repository trong bộ nhớ cho widget test (không đụng tới SQLite).
class MemoryRepository implements Repository {
  final settings = <String, String>{};
  final words = <String, WordRecord>{};
  final scans = <ScanRecord>[];
  final reviews = <ReviewRecord>[];
  final hunts = <HuntRecord>[];
  int _nextId = 1;

  @override
  Future<Map<String, String>> loadSettings() async => Map.of(settings);

  @override
  Future<void> setSetting(String key, String? value) async =>
      value == null ? settings.remove(key) : settings[key] = value;

  @override
  Future<List<WordRecord>> loadWords() async =>
      [for (final r in words.values) r.copy()]
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  @override
  Future<void> upsertWord(WordRecord r) async => words[r.label] = r.copy();

  @override
  Future<void> deleteWord(String label) async => words.remove(label);

  @override
  Future<List<ScanRecord>> loadScans() async =>
      [...scans]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  @override
  Future<int> addScan(ScanRecord s) async {
    final id = _nextId++;
    scans.add(
      ScanRecord(
        id: id,
        label: s.label,
        confidence: s.confidence,
        createdAt: s.createdAt,
        candidates: s.candidates,
        imagePath: s.imagePath,
      ),
    );
    return id;
  }

  @override
  Future<void> deleteScan(int id) async => scans.removeWhere((s) => s.id == id);

  @override
  Future<void> updateScanLabel(int id, String label) async {
    for (final s in scans) {
      if (s.id == id) s.label = label;
    }
  }

  @override
  Future<void> clearScans() async => scans.clear();

  @override
  Future<List<ReviewRecord>> loadReviews() async => [...reviews];

  @override
  Future<void> addReview(ReviewRecord r) async => reviews.add(r);

  @override
  Future<List<HuntRecord>> loadHunts() async => [
    for (final h in hunts.reversed) h.copy(),
  ];

  @override
  Future<int> saveHunt(HuntRecord h) async {
    final c = h.copy()..id = h.id ?? _nextId++;
    final i = hunts.indexWhere((x) => x.id == c.id);
    i < 0 ? hunts.add(c) : hunts[i] = c;
    return c.id!;
  }

  /// Cho test: làm [replaceAll] lỗi để kiểm tra dữ liệu cũ còn nguyên.
  bool failReplace = false;

  @override
  Future<void> replaceAll({
    required Map<String, String> settings,
    required List<WordRecord> words,
    required List<ScanRecord> scans,
    required List<ReviewRecord> reviews,
    required List<HuntRecord> hunts,
  }) async {
    if (failReplace) throw StateError('lỗi giả khi ghi');
    await clearAll();
    this.settings.addAll(settings);
    for (final w in words) {
      this.words[w.label] = w.copy();
    }
    for (final s in scans) {
      await addScan(s);
    }
    this.reviews.addAll(reviews);
    for (final h in hunts) {
      await saveHunt(h.copy()..id = null);
    }
  }

  @override
  Future<void> clearAll() async {
    settings.clear();
    words.clear();
    scans.clear();
    reviews.clear();
    hunts.clear();
  }
}
