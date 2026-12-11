import 'package:material_ui/material_ui.dart';

import '../data/dictionary.dart';
import '../data/language.dart';
import '../data/photo_store.dart';
import '../data/repository.dart';
import '../data/word.dart';

/// Một từ đã lưu vào sổ: [word] lấy từ từ điển, [record] là dòng trong database.
class SavedWord {
  SavedWord(this.word, this.record);

  final Word word;
  final WordRecord record;

  DateTime get savedAt => record.createdAt;
  bool get learned => record.learned;
  int get seen => record.seen;
  String? get imagePath => record.imagePath;
  String get topic => record.topic ?? word.topic;
}

/// Khóa trong bảng `settings`.
abstract final class SettingKeys {
  static const onboarded = 'onboarded';
  static const langs = 'langs';
  static const darkMode = 'dark_mode';
  static const autoSpeak = 'auto_speak';
  static const reminder = 'reminder'; // "HH:mm", không có = tắt nhắc
}

/// Trạng thái chung của app. Đọc từ [Repository] khi mở app; mọi thay đổi
/// cập nhật bộ nhớ ngay rồi ghi xuống máy theo thứ tự (xem [flush]).
class AppState extends ChangeNotifier {
  AppState._(this.repo, this.dict, this.photos, this._clock);

  /// Nạp trạng thái đã lưu. [photos] = null khi test không cần ảnh.
  static Future<AppState> load({
    required Repository repo,
    required Dictionary dict,
    PhotoStore? photos,
    DateTime Function()? clock,
  }) async {
    final s = AppState._(repo, dict, photos, clock ?? DateTime.now);
    await s._load();
    return s;
  }

  final Repository repo;
  final Dictionary dict;
  final PhotoStore? photos;
  final DateTime Function() _clock;

  bool _onboarded = false;
  List<String> _langs = [...defaultLangs];
  bool _darkMode = false;
  bool _autoSpeak = true;
  TimeOfDay? _reminder;
  List<SavedWord> _saved = [];
  List<ScanRecord> _scans = [];

  bool get onboarded => _onboarded;
  List<String> get langs => List.unmodifiable(_langs);
  bool get darkMode => _darkMode;
  bool get autoSpeak => _autoSpeak;
  TimeOfDay? get reminder => _reminder;

  /// Từ đã lưu, cũ nhất trước.
  List<SavedWord> get saved => List.unmodifiable(_saved);

  /// Lịch sử quét, mới nhất trước.
  List<ScanRecord> get scans => List.unmodifiable(_scans);

  Future<void> _load() async {
    final s = await repo.loadSettings();
    _onboarded = s[SettingKeys.onboarded] == '1';
    final codes = (s[SettingKeys.langs] ?? '')
        .split(',')
        .where((c) => languages.any((l) => l.code == c))
        .toList();
    _langs = codes.isEmpty ? [...defaultLangs] : codes;
    _darkMode = s[SettingKeys.darkMode] == '1';
    _autoSpeak = s[SettingKeys.autoSpeak] != '0';
    _reminder = parseTime(s[SettingKeys.reminder]);
    _saved = [
      for (final r in await repo.loadWords())
        SavedWord(dict.lookup(r.label), r),
    ];
    _scans = await repo.loadScans();
  }

  // ---- ghi xuống máy theo thứ tự ----

  Future<void> _queue = Future.value();

  void _persist(Future<void> Function() op) {
    _queue = _queue.then((_) => op()).catchError((Object e, StackTrace st) {
      debugPrint('Lỗi lưu dữ liệu: $e\n$st');
    });
  }

  /// Chờ mọi thao tác ghi đang xếp hàng hoàn tất.
  Future<void> flush() => _queue;

  // ---- Ngôn ngữ, giới thiệu (CN 8) ----

  void finishOnboarding() {
    _onboarded = true;
    notifyListeners();
    _persist(() => repo.setSetting(SettingKeys.onboarded, '1'));
  }

  void toggleLang(String code) {
    if (_langs.contains(code)) {
      if (_langs.length == 1) return;
      _langs.remove(code);
    } else {
      _langs.add(code);
    }
    notifyListeners();
    final v = _langs.join(',');
    _persist(() => repo.setSetting(SettingKeys.langs, v));
  }

  // ---- Sổ từ (CN 13, 14) ----

  bool isSaved(Word w) => savedOf(w) != null;

  SavedWord? savedOf(Word w) {
    for (final s in _saved) {
      if (s.word.id == w.id) return s;
    }
    return null;
  }

  /// Lưu từ (kèm ảnh nếu có). Trả về false nếu đã có trong sổ: khi đó giữ ảnh cũ, chỉ tăng
  /// số lần gặp; nếu từ chưa có ảnh thì gắn [imagePath]. Muốn đổi ảnh thì dùng [replacePhoto].
  bool save(Word w, {String? imagePath}) {
    final s = savedOf(w);
    final WordRecord r;
    final added = s == null;
    if (s != null) {
      r = s.record
        ..seen += 1
        ..imagePath ??= imagePath;
    } else {
      r = WordRecord(
        label: w.id,
        createdAt: _clock(),
        imagePath: imagePath,
        topic: w.topic,
      );
      _saved.add(SavedWord(w, r));
    }
    notifyListeners();
    final copy = r.copy();
    _persist(() => repo.upsertWord(copy));
    return added;
  }

  /// Thay ảnh của từ trong sổ bằng [imagePath]. Ảnh cũ bị xóa nếu lịch sử không còn dùng.
  void replacePhoto(Word w, String imagePath) {
    final s = savedOf(w);
    if (s == null || s.imagePath == imagePath) return;
    final old = s.imagePath;
    s.record.imagePath = imagePath;
    notifyListeners();
    final copy = s.record.copy();
    _persist(() async {
      await repo.upsertWord(copy);
      await _deleteIfUnused(old);
    });
  }

  void remove(Word w) {
    final s = savedOf(w);
    if (s == null) return;
    _saved.remove(s);
    notifyListeners();
    final path = s.imagePath;
    _persist(() async {
      await repo.deleteWord(w.id);
      if (path != null && !_scans.any((x) => x.imagePath == path)) {
        await photos?.delete(path);
      }
    });
  }

  /// CN 15: đổi chủ đề của từ (mặc định lấy theo từ điển).
  void setTopic(Word w, String topic) {
    final s = savedOf(w);
    if (s == null || s.topic == topic) return;
    s.record.topic = topic;
    notifyListeners();
    final copy = s.record.copy();
    _persist(() => repo.upsertWord(copy));
  }

  /// Các chủ đề đang có trong sổ kèm số từ, theo thứ tự trong từ điển.
  List<(String, int)> topicCounts() {
    final counts = <String, int>{};
    for (final s in _saved) {
      counts[s.topic] = (counts[s.topic] ?? 0) + 1;
    }
    final order = [
      ...dict.topics.keys,
      ...counts.keys.where((k) => !dict.topics.containsKey(k)),
    ];
    return [
      for (final k in order)
        if (counts[k] case final n?) (k, n),
    ];
  }

  void setLearned(Word w, bool v) {
    final s = savedOf(w);
    if (s == null) return;
    s.record.learned = v;
    notifyListeners();
    final copy = s.record.copy();
    _persist(() => repo.upsertWord(copy));
  }

  // ---- Lịch sử quét (CN 16) ----

  /// Ghi một lần quét vào lịch sử, trả về bản ghi (id được gán sau khi ghi xong).
  ScanRecord recordScan(
    String label,
    double confidence, {
    List<Candidate> candidates = const [],
    String? imagePath,
  }) {
    final rec = ScanRecord(
      label: label,
      confidence: confidence,
      createdAt: _clock(),
      candidates: candidates,
      imagePath: imagePath,
    );
    _scans.insert(0, rec);
    notifyListeners();
    _persist(() async => rec.id = await repo.addScan(rec));
    return rec;
  }

  /// Người dùng chọn lại tên khác cho lần quét [rec].
  void relabelScan(ScanRecord rec, String label) {
    if (rec.label == label) return;
    rec.label = label;
    notifyListeners();
    _persist(() async {
      if (rec.id != null) await repo.updateScanLabel(rec.id!, label);
    });
  }

  void deleteScan(ScanRecord rec) {
    if (!_scans.remove(rec)) return;
    notifyListeners();
    _persist(() async {
      if (rec.id != null) await repo.deleteScan(rec.id!);
      await _deleteIfUnused(rec.imagePath);
    });
  }

  /// Xóa toàn bộ lịch sử quét. Ảnh của từ đã lưu vẫn giữ.
  void clearHistory() {
    final paths = {for (final s in _scans) ?s.imagePath};
    _scans.clear();
    notifyListeners();
    _persist(() async {
      await repo.clearScans();
      for (final p in paths) {
        await _deleteIfUnused(p);
      }
    });
  }

  Future<void> _deleteIfUnused(String? path) async {
    if (path == null) return;
    if (_saved.any((s) => s.imagePath == path) ||
        _scans.any((s) => s.imagePath == path)) {
      return;
    }
    await photos?.delete(path);
  }

  // ---- Cài đặt (CN 24) ----

  void setAutoSpeak(bool v) {
    _autoSpeak = v;
    notifyListeners();
    _persist(() => repo.setSetting(SettingKeys.autoSpeak, v ? '1' : '0'));
  }

  void setDarkMode(bool v) {
    _darkMode = v;
    notifyListeners();
    _persist(() => repo.setSetting(SettingKeys.darkMode, v ? '1' : '0'));
  }

  /// Giờ nhắc học; null = tắt. (Thông báo thật làm ở giai đoạn Ôn tập.)
  void setReminder(TimeOfDay? t) {
    _reminder = t;
    notifyListeners();
    _persist(
      () => repo.setSetting(
        SettingKeys.reminder,
        t == null ? null : formatTime(t),
      ),
    );
  }

  /// Xóa toàn bộ dữ liệu: sổ từ, lịch sử, ảnh, cài đặt. App quay về màn giới thiệu.
  Future<void> clearAll() async {
    _onboarded = false;
    _langs = [...defaultLangs];
    _darkMode = false;
    _autoSpeak = true;
    _reminder = null;
    _saved = [];
    _scans = [];
    notifyListeners();
    _persist(() async {
      await repo.clearAll();
      await photos?.deleteAll();
    });
    await flush();
  }

  // ---- Chuỗi ngày học ----

  /// Số ngày liên tiếp có hoạt động (quét hoặc lưu từ), tính tới hôm nay
  /// (hoặc tới hôm qua nếu hôm nay chưa học).
  int get streakDays => computeStreak([
    for (final s in _saved) s.savedAt,
    for (final s in _scans) s.createdAt,
  ], _clock());
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Đếm số ngày liên tiếp có trong [activity], lùi từ [now].
int computeStreak(Iterable<DateTime> activity, DateTime now) {
  final days = {for (final d in activity) _day(d.toLocal())};
  var cur = _day(now);
  if (!days.contains(cur)) cur = DateTime(cur.year, cur.month, cur.day - 1);
  var n = 0;
  while (days.contains(cur)) {
    n++;
    cur = DateTime(cur.year, cur.month, cur.day - 1);
  }
  return n;
}

String formatTime(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

TimeOfDay? parseTime(String? s) {
  final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(s ?? '');
  if (m == null) return null;
  final h = int.parse(m[1]!), min = int.parse(m[2]!);
  if (h > 23 || min > 59) return null;
  return TimeOfDay(hour: h, minute: min);
}

/// Đưa [AppState] xuống cây widget.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
