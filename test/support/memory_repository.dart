import 'package:lens_vocab/data/repository.dart';

/// Repository trong bộ nhớ cho widget test (không đụng tới SQLite).
class MemoryRepository implements Repository {
  final settings = <String, String>{};
  final words = <String, WordRecord>{};
  final scans = <ScanRecord>[];
  int _nextId = 1;

  @override
  Future<Map<String, String>> loadSettings() async => Map.of(settings);

  @override
  Future<void> setSetting(String key, String? value) async => value == null ? settings.remove(key) : settings[key] = value;

  @override
  Future<List<WordRecord>> loadWords() async => [for (final r in words.values) r.copy()]..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  @override
  Future<void> upsertWord(WordRecord r) async => words[r.label] = r.copy();

  @override
  Future<void> deleteWord(String label) async => words.remove(label);

  @override
  Future<List<ScanRecord>> loadScans() async => [...scans]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  @override
  Future<int> addScan(ScanRecord s) async {
    final id = _nextId++;
    scans.add(ScanRecord(id: id, label: s.label, confidence: s.confidence, createdAt: s.createdAt, candidates: s.candidates, imagePath: s.imagePath));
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
  Future<void> clearAll() async {
    settings.clear();
    words.clear();
    scans.clear();
  }
}
