import 'dart:convert';

/// Một từ đã lưu, đúng như trong bảng `words`.
class WordRecord {
  WordRecord({
    required this.label,
    required this.createdAt,
    this.imagePath,
    this.topic,
    this.learned = false,
    this.seen = 1,
    this.box = 1,
    this.dueAt,
    this.favorite = false,
    this.note,
  });

  final String label;
  final DateTime createdAt;
  String? imagePath;
  String? topic;
  bool learned;
  int seen;

  /// Hộp Leitner (1..5) và hạn ôn: dùng ở giai đoạn Ôn tập.
  int box;
  DateTime? dueAt;

  /// CN 26: đánh dấu yêu thích. CN 27: ghi chú riêng (null = chưa có).
  bool favorite;
  String? note;

  WordRecord copy() => WordRecord(
    label: label,
    createdAt: createdAt,
    imagePath: imagePath,
    topic: topic,
    learned: learned,
    seen: seen,
    box: box,
    dueAt: dueAt,
    favorite: favorite,
    note: note,
  );
}

/// Một nhãn máy đoán kèm độ tin cậy (0..1).
class Candidate {
  const Candidate(this.label, this.confidence);

  final String label;
  final double confidence;

  Map<String, Object> toJson() => {'label': label, 'conf': confidence};

  static List<Candidate> listFromJson(String s) => [
    for (final e in jsonDecode(s) as List)
      Candidate((e as Map)['label'] as String, ((e)['conf'] as num).toDouble()),
  ];

  static String listToJson(List<Candidate> list) =>
      jsonEncode([for (final c in list) c.toJson()]);
}

/// Một lần quét (kể cả khi không lưu từ).
class ScanRecord {
  ScanRecord({
    this.id,
    required this.label,
    required this.confidence,
    required this.createdAt,
    this.candidates = const [],
    this.imagePath,
  });

  int? id;

  /// Nhãn đang chọn (người dùng có thể chọn lại khi máy đoán sai).
  String label;
  final double confidence;
  final DateTime createdAt;
  final List<Candidate> candidates;
  final String? imagePath;
}

/// Kiểu ôn tập, ghi trong cột `mode` của bảng `reviews`.
/// `listen`: đố nghe (CN 30). `match`: ghép cặp (CN 31).
enum ReviewMode {
  quiz,
  flashcard,
  speak,
  hunt,
  listen,
  match,
  sentence,
  typing,
  scramble,
  speed;

  /// Lượt chơi Đúng hay Sai là trò chơi đoán nhanh (bấm bừa cũng đúng ~50%): chỉ đếm trong
  /// "Theo kiểu ôn", không tính vào mục tiêu ngày, thử thách, số từ học mỗi ngày và tỉ lệ đúng
  /// (thử máy 16/12: bấm bừa 121 câu làm mục tiêu và biểu đồ vọt lên).
  bool get countsAsStudy => this != speed;
}

/// Một lần trả lời khi ôn tập (mọi kiểu trong [ReviewMode]).
class ReviewRecord {
  const ReviewRecord({
    required this.label,
    required this.lang,
    required this.correct,
    required this.mode,
    required this.createdAt,
  });

  final String label;
  final String lang;
  final bool correct;
  final ReviewMode mode;
  final DateTime createdAt;
}

/// Một lượt "săn đồ vật": [targets] là nhãn cần tìm, [found] là nhãn đã chụp được.
class HuntRecord {
  HuntRecord({
    this.id,
    required this.targets,
    List<String>? found,
    this.score = 0,
    required this.createdAt,
    this.finishedAt,
  }) : found = found ?? [];

  int? id;
  final List<String> targets;
  final List<String> found;
  int score;
  final DateTime createdAt;
  DateTime? finishedAt;

  bool get active => finishedAt == null;

  HuntRecord copy() => HuntRecord(
    id: id,
    targets: [...targets],
    found: [...found],
    score: score,
    createdAt: createdAt,
    finishedAt: finishedAt,
  );
}

/// Lớp lưu trữ. App dùng [SqliteRepository]; test có thể dùng bản trong bộ nhớ.
abstract interface class Repository {
  Future<Map<String, String>> loadSettings();

  /// [value] = null để xóa khóa.
  Future<void> setSetting(String key, String? value);

  Future<List<WordRecord>> loadWords();
  Future<void> upsertWord(WordRecord r);
  Future<void> deleteWord(String label);

  /// Mới nhất trước.
  Future<List<ScanRecord>> loadScans();

  /// Trả về id vừa tạo.
  Future<int> addScan(ScanRecord s);
  Future<void> deleteScan(int id);

  /// Người dùng chọn lại tên cho lần quét.
  Future<void> updateScanLabel(int id, String label);
  Future<void> clearScans();

  /// Cũ nhất trước.
  Future<List<ReviewRecord>> loadReviews();
  Future<void> addReview(ReviewRecord r);

  /// Mới nhất trước.
  Future<List<HuntRecord>> loadHunts();

  /// Thêm mới khi [HuntRecord.id] = null, ngược lại cập nhật. Trả về id.
  Future<int> saveHunt(HuntRecord h);

  /// Xóa sạch mọi bảng.
  Future<void> clearAll();

  /// CN 33: thay toàn bộ dữ liệu bằng dữ liệu khôi phục, trong 1 giao dịch:
  /// lỗi giữa chừng thì dữ liệu cũ còn nguyên.
  Future<void> replaceAll({
    required Map<String, String> settings,
    required List<WordRecord> words,
    required List<ScanRecord> scans,
    required List<ReviewRecord> reviews,
    required List<HuntRecord> hunts,
  });
}
