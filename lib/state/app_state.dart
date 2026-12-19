import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../data/backup.dart';
import '../data/badges.dart';
import '../data/challenge.dart';
import '../data/daily.dart';
import '../data/dictionary.dart';
import '../data/language.dart';
import '../data/photo_store.dart';
import '../data/repository.dart';
import '../data/review.dart';
import '../data/word.dart';
import '../services/reminders.dart';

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
  bool get favorite => record.favorite;
  String? get note => record.note;
}

/// Khóa trong bảng `settings`.
abstract final class SettingKeys {
  /// Từ do Gemini tạo: khóa `ai_word:<tên tiếng Anh>`, giá trị là JSON của từ
  /// (cùng định dạng tu_dien.json). Lưu chung bảng cài đặt nên sao lưu / khôi phục theo luôn.
  static const aiWordPrefix = 'ai_word:';
  static const onboarded = 'onboarded';
  static const langs = 'langs';
  static const darkMode = 'dark_mode';
  static const autoSpeak = 'auto_speak';
  static const reminder = 'reminder'; // "HH:mm", không có = tắt nhắc
  static const liveScan = 'continuous_scan';
  static const dailyGoal = 'daily_goal';

  /// Cho gửi ảnh tới Gemini: '1' = đồng ý, '0' = chỉ dùng trên máy, chưa có = chưa hỏi.
  /// Không đưa vào bản sao lưu: đồng ý là của người dùng trên máy này.
  static const cloudConsent = 'cloud_consent';

  /// JSON {"yyyy-MM-dd": nhãn}: từ của ngày đã chọn (hôm nay và các ngày đã hẹn nhắc).
  static const wordOfDay = 'word_of_day';

  /// Các huy hiệu đã báo (mã cách nhau bởi dấu phẩy). Chưa có khóa = chưa khởi tạo.
  static const badgesSeen = 'badges_seen';

  /// Số lượt đố vui đúng hết.
  static const perfectQuizzes = 'quiz_perfect';

  /// CN 31: thời gian ghép cặp nhanh nhất (mili giây).
  static const matchBest = 'match_best_ms';

  /// Điểm cao nhất của lượt Đúng/Sai tốc độ (đúng − sai trong 60 giây). Đổi tên khóa từ
  /// 'speed_best' (17/12) vì cách tính điểm cũ không trừ câu sai, kỷ lục cũ không so được.
  static const speedBest = 'speed_best_v2';

  /// Ngày (yyyy-MM-dd) đã chúc mừng hoàn thành thử thách hằng ngày.
  static const challengeDone = 'challenge_done';

  /// Ngày (yyyy-MM-dd) đã chúc mừng đạt mục tiêu ôn tập.
  static const goalDone = 'goal_done';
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
  bool _liveScan = false;
  int _dailyGoal = defaultDailyGoal;
  bool? _cloudConsent;
  Map<String, String> _wotd = {};
  Set<String> _badgesSeen = {};
  String? _challengeDone;
  String? _goalDone;
  int _perfectQuizzes = 0;
  List<SavedWord> _saved = [];
  List<ScanRecord> _scans = [];
  List<ReviewRecord> _reviews = [];
  List<HuntRecord> _hunts = [];

  bool get onboarded => _onboarded;
  List<String> get langs => List.unmodifiable(_langs);
  bool get darkMode => _darkMode;
  bool get autoSpeak => _autoSpeak;
  TimeOfDay? get reminder => _reminder;

  /// CN 6: chế độ quét liên tục (rê camera là hiện nhãn).
  bool get liveScan => _liveScan;

  /// Cho gửi ảnh tới AI trực tuyến (Gemini); null = chưa hỏi. Xem widgets/cloud_consent.dart.
  bool? get cloudConsent => _cloudConsent;

  /// CN 29: số lượt ôn mỗi ngày muốn đạt.
  int get dailyGoal => _dailyGoal;

  /// Từ đã lưu, cũ nhất trước.
  List<SavedWord> get saved => List.unmodifiable(_saved);

  /// Lịch sử quét, mới nhất trước.
  List<ScanRecord> get scans => List.unmodifiable(_scans);

  /// Các lần ôn tập, cũ nhất trước.
  List<ReviewRecord> get reviews => List.unmodifiable(_reviews);

  /// Lượt săn đồ vật gần nhất (có thể đã xong), null nếu chưa săn lần nào.
  HuntRecord? get hunt => _hunts.isEmpty ? null : _hunts.first;

  /// Điểm cao nhất trong các lượt săn.
  int get bestHuntScore => _hunts.fold(0, (m, h) => max(m, h.score));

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
    _liveScan = s[SettingKeys.liveScan] == '1';
    _cloudConsent = switch (s[SettingKeys.cloudConsent]) {
      '1' => true,
      '0' => false,
      _ => null,
    };
    final goal = int.tryParse(s[SettingKeys.dailyGoal] ?? '');
    _dailyGoal = dailyGoalOptions.contains(goal) ? goal! : defaultDailyGoal;
    _perfectQuizzes = int.tryParse(s[SettingKeys.perfectQuizzes] ?? '') ?? 0;
    final best = int.tryParse(s[SettingKeys.matchBest] ?? '');
    _bestMatch = best == null ? null : Duration(milliseconds: best);
    _bestSpeed = int.tryParse(s[SettingKeys.speedBest] ?? '');
    try {
      _wotd = (jsonDecode(s[SettingKeys.wordOfDay] ?? '{}') as Map)
          .cast<String, String>();
    } on Object {
      _wotd = {};
    }
    _challengeDone = s[SettingKeys.challengeDone];
    _goalDone = s[SettingKeys.goalDone];
    final seen = s[SettingKeys.badgesSeen];
    // Từ Gemini tạo phải có trong từ điển trước khi đọc sổ từ / lịch sử.
    for (final e in s.entries) {
      if (!e.key.startsWith(SettingKeys.aiWordPrefix)) continue;
      try {
        final id = e.key.substring(SettingKeys.aiWordPrefix.length);
        dict.add(
          Word.fromJson(id, jsonDecode(e.value) as Map<String, dynamic>),
        );
      } on Object catch (err) {
        debugPrint('Bỏ từ AI lỗi ${e.key}: $err');
      }
    }
    _saved = [
      for (final r in await repo.loadWords())
        SavedWord(dict.lookup(r.label), r),
    ];
    _scans = await repo.loadScans();
    _reviews = await repo.loadReviews();
    _hunts = await repo.loadHunts();
    if (seen == null) {
      // Lần đầu có tính năng huy hiệu (hoặc dữ liệu cũ): coi các huy hiệu đã đạt là đã báo,
      // để không bật hàng loạt thông báo ngay khi mở app.
      _badgesSeen = {
        for (final b in badges())
          if (b.earned) b.def.id,
      };
      final v = _badgesSeen.join(',');
      _persist(() => repo.setSetting(SettingKeys.badgesSeen, v));
    } else {
      _badgesSeen = seen.split(',').where((e) => e.isNotEmpty).toSet();
    }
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

  /// CN 26: đánh dấu / bỏ yêu thích.
  void setFavorite(Word w, bool v) {
    final s = savedOf(w);
    if (s == null || s.favorite == v) return;
    s.record.favorite = v;
    notifyListeners();
    final copy = s.record.copy();
    _persist(() => repo.upsertWord(copy));
  }

  /// CN 27: ghi chú riêng của từ. Chuỗi rỗng = xóa ghi chú.
  void setNote(Word w, String? text) {
    final s = savedOf(w);
    final v = (text ?? '').trim();
    final note = v.isEmpty ? null : v;
    if (s == null || s.note == note) return;
    s.record.note = note;
    notifyListeners();
    final copy = s.record.copy();
    _persist(() => repo.upsertWord(copy));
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

  void setLiveScan(bool v) {
    _liveScan = v;
    notifyListeners();
    _persist(() => repo.setSetting(SettingKeys.liveScan, v ? '1' : '0'));
  }

  void setCloudConsent(bool v) {
    _cloudConsent = v;
    notifyListeners();
    _persist(() => repo.setSetting(SettingKeys.cloudConsent, v ? '1' : '0'));
  }

  void setDarkMode(bool v) {
    _darkMode = v;
    notifyListeners();
    _persist(() => repo.setSetting(SettingKeys.darkMode, v ? '1' : '0'));
  }

  /// Giờ nhắc học; null = tắt. Việc hẹn thông báo do màn Cá nhân gọi [ReminderService].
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
    _liveScan = false;
    _cloudConsent = null;
    _dailyGoal = defaultDailyGoal;
    _wotd = {};
    _badgesSeen = {};
    _perfectQuizzes = 0;
    _bestMatch = null;
    _bestSpeed = null;
    _saved = [];
    _scans = [];
    _reviews = [];
    _hunts = [];
    notifyListeners();
    _persist(() async {
      await repo.clearAll();
      await photos?.deleteAll();
    });
    await flush();
  }

  // ---- Ôn tập (CN 18, 19, 20) ----

  /// Ghi một lần trả lời vào bảng `reviews`. Nếu từ có trong sổ và [schedule] = true thì
  /// cập nhật hộp Leitner: đúng thì lên hộp, sai thì về hộp 1 và đến hạn ôn ngay.
  /// Trong một lượt ôn, chỉ lần trả lời đầu tiên của mỗi từ mới đổi lịch ôn.
  void recordReview(
    Word w, {
    required String lang,
    required bool correct,
    required ReviewMode mode,
    bool schedule = true,
  }) {
    final now = _clock();
    final r = ReviewRecord(
      label: w.id,
      lang: lang,
      correct: correct,
      mode: mode,
      createdAt: now,
    );
    _reviews.add(r);
    final s = savedOf(w);
    WordRecord? copy;
    if (s != null && schedule) {
      final (box, due) = Leitner.next(s.record.box, correct, now);
      s.record
        ..box = box
        ..dueAt = due;
      copy = s.record.copy();
    }
    notifyListeners();
    _persist(() async {
      await repo.addReview(r);
      if (copy != null) await repo.upsertWord(copy);
    });
  }

  /// Từ trong sổ đã đến hạn ôn: hộp thấp trước, rồi tới hạn sớm hơn, rồi từ lưu trước.
  List<SavedWord> dueWords() {
    final now = _clock();
    return _byPriority([
      for (final s in _saved)
        if (Leitner.isDue(s.record, now)) s,
    ]);
  }

  /// Mọi từ trong sổ, xếp theo thứ tự nên ôn (như [dueWords]).
  List<SavedWord> wordsByPriority() => _byPriority([..._saved]);

  List<SavedWord> _byPriority(List<SavedWord> list) {
    int dueMs(SavedWord s) => s.record.dueAt?.millisecondsSinceEpoch ?? 0;
    return list..sort((a, b) {
      final c = a.record.box.compareTo(b.record.box);
      if (c != 0) return c;
      final d = dueMs(a).compareTo(dueMs(b));
      return d != 0 ? d : a.savedAt.compareTo(b.savedAt);
    });
  }

  /// Số từ trong sổ ở mỗi hộp Leitner (chỉ số 0 = hộp 1).
  List<int> boxCounts() {
    final counts = List.filled(Leitner.maxBox, 0);
    for (final s in _saved) {
      counts[s.record.box.clamp(1, Leitner.maxBox) - 1]++;
    }
    return counts;
  }

  // ---- Săn đồ vật (CN 22) ----

  /// Bắt đầu lượt săn mới với [targets]; lượt đang dở (nếu có) được kết thúc.
  void startHunt(List<String> targets) {
    final now = _clock();
    final old = hunt;
    if (old != null && old.active) {
      old.finishedAt = now;
      _persistHunt(old);
    }
    final h = HuntRecord(targets: [...targets], createdAt: now);
    _hunts.insert(0, h);
    notifyListeners();
    _persistHunt(h);
  }

  /// Đối chiếu nhãn máy nhận ra với lượt săn đang chạy. Trả về các đồ vật vừa tìm được
  /// (rỗng nếu không trúng). Mỗi đồ vật tìm được cộng [huntPointsEach] điểm và ghi 1 lần ôn
  /// kiểu săn đồ vật (không đổi hộp Leitner). Tìm đủ thì lượt săn kết thúc.
  List<String> huntCheck(Iterable<Candidate> candidates) {
    final h = hunt;
    if (h == null || !h.active) return const [];
    final hits = huntMatches(h.targets, h.found, candidates);
    if (hits.isEmpty) return const [];
    final now = _clock();
    final lang = _langs.first;
    for (final label in hits) {
      h.found.add(label);
      h.score += huntPointsEach;
      final r = ReviewRecord(
        label: label,
        lang: lang,
        correct: true,
        mode: ReviewMode.hunt,
        createdAt: now,
      );
      _reviews.add(r);
      _persist(() => repo.addReview(r));
    }
    if (h.found.length >= h.targets.length) h.finishedAt = now;
    notifyListeners();
    _persistHunt(h);
    return hits;
  }

  /// Dừng lượt săn đang chạy (giữ điểm đã có).
  void endHunt() {
    final h = hunt;
    if (h == null || !h.active) return;
    h.finishedAt = _clock();
    notifyListeners();
    _persistHunt(h);
  }

  /// Thêm từ Gemini vừa tạo vào từ điển và lưu lại (mở app lần sau vẫn còn).
  /// Từ đã có trong từ điển thì bỏ qua.
  void addAiWord(Word w) {
    if (!dict.add(w)) return;
    final json = jsonEncode(w.toJson());
    _persist(
      () => repo.setSetting('${SettingKeys.aiWordPrefix}${w.id}', json),
    );
    notifyListeners();
  }

  void _persistHunt(HuntRecord h) {
    // Chép lúc lệnh chạy (sau các lệnh xếp trước) để lần ghi đầu đã gán id.
    _persist(() async => h.id = await repo.saveHunt(h.copy()));
  }

  // ---- Chuỗi ngày học (CN 21) ----

  /// Số ngày liên tiếp có hoạt động (quét, lưu từ hoặc ôn tập), tính tới hôm nay
  /// (hoặc tới hôm qua nếu hôm nay chưa học).
  int get streakDays => computeStreak(_activity, _clock());

  Iterable<DateTime> get _activity => [
    for (final s in _saved) s.savedAt,
    for (final s in _scans) s.createdAt,
    for (final r in _reviews) r.createdAt,
  ];

  // ---- Mục tiêu hằng ngày (CN 29) ----

  void setDailyGoal(int goal) {
    if (!dailyGoalOptions.contains(goal) || goal == _dailyGoal) return;
    _dailyGoal = goal;
    notifyListeners();
    _persist(() => repo.setSetting(SettingKeys.dailyGoal, '$goal'));
  }

  // ---- Thử thách hằng ngày và chúc mừng ----

  /// 3 nhiệm vụ hôm nay kèm tiến độ.
  List<ChallengeTask> challengeToday() => challengeTasks(
    now: _clock(),
    scans: _scans,
    reviews: _reviews,
    savedAt: [for (final s in _saved) s.savedAt],
  );

  /// Lời chúc mừng chưa báo (hoàn thành thử thách / đạt mục tiêu ôn hôm nay), rồi đánh dấu
  /// đã báo để mỗi ngày chỉ chúc một lần. null nếu không có gì mới.
  String? takeCelebration() {
    final today = dayKey(_clock());
    if (_challengeDone != today && challengeToday().every((t) => t.complete)) {
      _challengeDone = today;
      _persist(() => repo.setSetting(SettingKeys.challengeDone, today));
      return 'Hoàn thành thử thách hôm nay! 🎉';
    }
    if (_goalDone != today && reviewsToday() >= _dailyGoal) {
      _goalDone = today;
      _persist(() => repo.setSetting(SettingKeys.goalDone, today));
      return 'Đạt mục tiêu ôn tập hôm nay! 🔥';
    }
    return null;
  }

  /// Số lượt ôn hôm nay (mọi kiểu ôn, trừ trò Đúng hay Sai).
  int reviewsToday() {
    final today = dayKey(_clock());
    return _reviews.where((r) => r.mode.countsAsStudy && dayKey(r.createdAt) == today).length;
  }

  // ---- Từ của ngày (CN 25) ----

  /// Từ của ngày [day] (mặc định hôm nay): một đồ vật trong từ điển chưa có trong sổ.
  /// Hôm nay đã chọn thì giữ nguyên cả ngày (kể cả khi người dùng vừa lưu nó vào sổ).
  /// Ngày sau (đã chọn sẵn cho thông báo nhắc) thì chọn lại nếu từ đó đã được lưu.
  /// null nếu từ điển không có từ nào đã dịch.
  Word? wordOfDay([DateTime? day]) {
    final now = _clock();
    final d = day ?? now;
    final key = dayKey(d);
    final picked = _wotd[key];
    if (picked != null) {
      final w = dict.find(picked);
      if (w != null && (key.compareTo(dayKey(now)) <= 0 || !isSaved(w))) {
        return w;
      }
    }
    // Giữ 7 ngày gần nhất để từ mới không trùng từ các ngày trước và các ngày đã hẹn nhắc.
    final keep = dayKey(DateTime(now.year, now.month, now.day - 7));
    _wotd
      ..removeWhere((k, _) => k.compareTo(keep) < 0)
      ..remove(key);
    final taken = _wotd.values.toSet();
    final all = [
      for (final w in dict.words)
        if (w.translated) w.id,
    ]..sort();
    final unsaved = [
      for (final id in all)
        if (!isSaved(dict.lookup(id))) id,
    ];
    final fresh = [
      for (final id in unsaved)
        if (!taken.contains(id)) id,
    ];
    final label = pickWordOfDay(
      d,
      fresh.isNotEmpty ? fresh : (unsaved.isNotEmpty ? unsaved : all),
    );
    if (label == null) return null;
    _wotd[key] = label;
    final json = jsonEncode(_wotd);
    _persist(() => repo.setSetting(SettingKeys.wordOfDay, json));
    return dict.lookup(label);
  }

  /// Nội dung [days] thông báo nhắc học kế tiếp lúc [time], mỗi ngày kèm từ của ngày đó.
  List<String> reminderBodies(TimeOfDay time, {int days = 14}) {
    final first = nextReminder(time, _clock()).toLocal();
    return [
      for (var i = 0; i < days; i++)
        if (wordOfDay(DateTime(first.year, first.month, first.day + i))
            case final w?)
          reminderBodyFor(w, _langs.first),
    ];
  }

  // ---- Huy hiệu (CN 28) ----

  List<HuntRecord> get hunts => List.unmodifiable(_hunts);

  int get perfectQuizzes => _perfectQuizzes;

  /// Gọi khi xong một lượt đố vui đủ câu.
  void recordQuizResult(int score, int total) {
    if (total <= 0 || score < total) return;
    _perfectQuizzes++;
    notifyListeners();
    final v = '$_perfectQuizzes';
    _persist(() => repo.setSetting(SettingKeys.perfectQuizzes, v));
  }

  List<BadgeStatus> badges() => computeBadges(
    BadgeInput(
      saved: _saved.length,
      learned: _saved.where((s) => s.learned).length,
      longestStreak: computeLongestStreak(_activity),
      perfectQuizzes: _perfectQuizzes,
      fullHunts: _hunts
          .where(
            (h) => h.targets.isNotEmpty && h.found.length >= h.targets.length,
          )
          .length,
      langsCorrect: {
        for (final r in _reviews)
          if (r.correct && r.mode != ReviewMode.hunt) r.lang,
      }.length,
      reviews: _reviews.length,
    ),
  );

  /// Huy hiệu vừa đạt mà chưa báo; đánh dấu là đã báo.
  List<BadgeDef> takeNewBadges() {
    final fresh = [
      for (final b in badges())
        if (b.earned && !_badgesSeen.contains(b.def.id)) b.def,
    ];
    if (fresh.isEmpty) return const [];
    _badgesSeen.addAll(fresh.map((d) => d.id));
    final v = _badgesSeen.join(',');
    _persist(() => repo.setSetting(SettingKeys.badgesSeen, v));
    return fresh;
  }

  // ---- Đố nghe, ghép cặp (CN 30, 31) ----

  /// [n] từ đã có bản dịch để luyện: từ đến hạn ôn trước, rồi theo thứ tự nên ôn;
  /// sổ ít từ thì thêm từ trong từ điển cho đủ. Đã xáo trộn.
  List<Word> practiceWords(int n, Random rng) {
    final picked = <String, Word>{};
    for (final s in [...dueWords(), ...wordsByPriority()]) {
      if (picked.length >= n) break;
      if (s.word.translated) picked.putIfAbsent(s.word.id, () => s.word);
    }
    final extra = [
      for (final w in dict.words)
        if (w.translated && !picked.containsKey(w.id)) w,
    ]..shuffle(rng);
    return [...picked.values, ...extra.take(n - picked.length)]..shuffle(rng);
  }

  /// Điểm cao nhất lượt Đúng/Sai tốc độ, null nếu chưa chơi.
  int? get bestSpeed => _bestSpeed;
  int? _bestSpeed;

  /// Ghi điểm một lượt Đúng/Sai. Trả về true nếu là kỷ lục mới (điểm 0 không tính).
  bool recordSpeedScore(int score) {
    final best = _bestSpeed;
    if (score <= 0 || (best != null && score <= best)) return false;
    _bestSpeed = score;
    notifyListeners();
    _persist(() => repo.setSetting(SettingKeys.speedBest, '$score'));
    return true;
  }

  /// Mã các đồ vật đã sưu tập cho album (B2): chỉ những từ đã lưu vào sổ. Trước đây tính cả
  /// mọi lần chụp nhận ra, nhưng thử máy 16/12 cho thấy nhận diện sai (ví dụ laptop thành
  /// "Điện thoại di động") cũng mở ô; lưu vào sổ nghĩa là người dùng đã xác nhận.
  Set<String> collectedIds() => {for (final s in _saved) s.word.id};

  /// Thời gian ghép cặp nhanh nhất, null nếu chưa chơi xong lượt nào.
  Duration? get bestMatchTime => _bestMatch;
  Duration? _bestMatch;

  /// Ghi thời gian một lượt ghép cặp. Trả về true nếu là kỷ lục mới.
  bool recordMatchTime(Duration t) {
    final best = _bestMatch;
    if (best != null && t >= best) return false;
    _bestMatch = t;
    notifyListeners();
    final v = '${t.inMilliseconds}';
    _persist(() => repo.setSetting(SettingKeys.matchBest, v));
    return true;
  }

  // ---- Sao lưu / khôi phục (CN 33) ----

  /// Ghi toàn bộ dữ liệu (kèm ảnh) ra 1 file trong [dir]. Trả về file đã ghi.
  Future<File> writeBackup(Directory dir) async {
    await flush();
    final words = await repo.loadWords();
    final scans = await repo.loadScans();
    final reviews = await repo.loadReviews();
    final hunts = await repo.loadHunts();
    final photos = <String, String>{};
    String? keep(String? path) {
      final store = this.photos;
      if (path == null || store == null || !store.owns(path)) return null;
      if (!File(path).existsSync()) return null;
      final name = p.basename(path);
      photos[name] = path;
      return name;
    }

    final now = _clock();
    final data = BackupData(
      createdAt: now,
      settings: {...await repo.loadSettings()}
        ..remove(SettingKeys.cloudConsent),
      words: [for (final w in words) w.copy()..imagePath = keep(w.imagePath)],
      scans: [
        // Cũ nhất trước để khi khôi phục thứ tự id giữ như cũ.
        for (final s in scans.reversed)
          ScanRecord(
            label: s.label,
            confidence: s.confidence,
            createdAt: s.createdAt,
            candidates: s.candidates,
            imagePath: keep(s.imagePath),
          ),
      ],
      reviews: reviews,
      hunts: [for (final h in hunts.reversed) h.copy()..id = null],
    );
    await dir.create(recursive: true);
    final file = File(p.join(dir.path, backupFileName(now)));
    await writeBackupFile(file, data, photos);
    return file;
  }

  /// Thay toàn bộ dữ liệu bằng bản sao lưu [backup] (đã kiểm tra bằng [readBackupFile]).
  /// Ảnh được chép ra thư mục tạm trước; database được thay trong 1 giao dịch.
  /// Lỗi ở bất kỳ bước nào trước khi ghi xong database thì dữ liệu đang có còn nguyên.
  /// Lựa chọn gửi ảnh tới Gemini giữ theo máy này, không lấy từ file.
  Future<void> restoreBackup(BackupContents backup) async {
    await flush();
    final data = backup.data;
    final store = photos;
    final available = <String>{};
    if (store != null) {
      final staging = store.staging;
      if (await staging.exists()) await staging.delete(recursive: true);
      await staging.create(recursive: true);
      try {
        final names = backup.photoNames.toSet();
        for (final name in data.photoNames) {
          if (!names.contains(name)) continue;
          await backup.extractPhoto(name, File(p.join(staging.path, name)));
          available.add(name);
        }
      } on Object {
        await staging.delete(recursive: true);
        rethrow;
      }
    }
    String? path(String? name) => name != null && available.contains(name)
        ? p.join(store!.dir.path, name)
        : null;
    try {
      await repo.replaceAll(
        settings: {
          for (final e in data.settings.entries)
            if (e.key != SettingKeys.cloudConsent) e.key: e.value,
          if (_cloudConsent case final v?)
            SettingKeys.cloudConsent: v ? '1' : '0',
        },
        words: [
          for (final w in data.words) w.copy()..imagePath = path(w.imagePath),
        ],
        scans: [
          for (final s in data.scans)
            ScanRecord(
              label: s.label,
              confidence: s.confidence,
              createdAt: s.createdAt,
              candidates: s.candidates,
              imagePath: path(s.imagePath),
            ),
        ],
        reviews: data.reviews,
        hunts: [for (final h in data.hunts) h.copy()..id = null],
      );
    } on Object {
      if (store != null && await store.staging.exists()) {
        await store.staging.delete(recursive: true);
      }
      rethrow;
    }
    await store?.replaceWithStaging();
    _bestMatch = null;
    _bestSpeed = null;
    await _load();
    notifyListeners();
  }
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Chuỗi ngày liên tiếp dài nhất trong [activity].
int computeLongestStreak(Iterable<DateTime> activity) {
  final days = {for (final d in activity) _day(d.toLocal())}.toList()..sort();
  var best = 0, run = 0;
  DateTime? prev;
  for (final d in days) {
    run = prev != null && DateTime(prev.year, prev.month, prev.day + 1) == d
        ? run + 1
        : 1;
    best = max(best, run);
    prev = d;
  }
  return best;
}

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
