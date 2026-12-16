import 'dart:math';

import 'daily.dart';
import 'repository.dart';

/// Thử thách hằng ngày (Văn chọn 16/12/2026): mỗi ngày 3 nhiệm vụ nhỏ, luôn có 1 nhiệm vụ
/// chụp đồ vật, 2 nhiệm vụ còn lại đổi theo ngày. Tiến độ tính từ lịch sử quét, lần ôn và
/// từ đã lưu trong ngày, nên không cần lưu thêm gì (trừ việc đã chúc mừng hay chưa).
enum ChallengeKind {
  scan('Chụp {n} đồ vật', 3),
  review('Ôn tập {n} lượt', 10),
  correct('Trả lời đúng {n} câu', 8),
  sentence('Làm {n} câu bài tập câu', 5),
  speak('Luyện nói {n} từ', 3),
  save('Lưu {n} từ mới vào sổ', 2);

  const ChallengeKind(this._title, this.target);

  final String _title;

  /// Số lần cần đạt.
  final int target;

  String get title => _title.replaceAll('{n}', '$target');
}

/// Một nhiệm vụ và số lần đã làm hôm nay.
class ChallengeTask {
  const ChallengeTask(this.kind, this.done);

  final ChallengeKind kind;
  final int done;

  bool get complete => done >= kind.target;

  /// 0..1 cho thanh tiến độ.
  double get progress => min(1, done / kind.target);
}

/// 3 nhiệm vụ của ngày [day]: chụp đồ vật + 2 nhiệm vụ chọn theo ngày (cố định trong ngày).
List<ChallengeKind> challengeKindsFor(DateTime day) {
  final key = dayKey(day);
  final rng = Random(key.codeUnits.fold<int>(17, (h, c) => (h * 31 + c) & 0x7fffffff));
  final rest = [...ChallengeKind.values.where((k) => k != ChallengeKind.scan)]..shuffle(rng);
  return [ChallengeKind.scan, ...rest.take(2)];
}

/// Tiến độ các nhiệm vụ hôm nay.
List<ChallengeTask> challengeTasks({
  required DateTime now,
  required Iterable<ScanRecord> scans,
  required Iterable<ReviewRecord> reviews,
  required Iterable<DateTime> savedAt,
}) {
  final today = dayKey(now);
  bool isToday(DateTime d) => dayKey(d) == today;
  final r = reviews.where((x) => isToday(x.createdAt) && x.mode.countsAsStudy).toList();
  int count(ChallengeKind k) => switch (k) {
    ChallengeKind.scan => scans.where((s) => isToday(s.createdAt)).length,
    ChallengeKind.review => r.length,
    ChallengeKind.correct => r.where((x) => x.correct && x.mode != ReviewMode.hunt).length,
    ChallengeKind.sentence => r.where((x) => x.mode == ReviewMode.sentence).length,
    ChallengeKind.speak => r.where((x) => x.mode == ReviewMode.speak).length,
    ChallengeKind.save => savedAt.where(isToday).length,
  };
  return [for (final k in challengeKindsFor(now)) ChallengeTask(k, count(k))];
}
