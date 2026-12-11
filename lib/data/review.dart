import 'dart:math';

import 'dictionary.dart';
import 'repository.dart';
import 'word.dart';

/// Lặp lại ngắt quãng kiểu hộp Leitner (CN 20).
///
/// Từ mới nằm ở hộp 1. Trả lời đúng thì lên 1 hộp, sai thì về hộp 1 và đến hạn ôn ngay.
/// Khoảng cách ôn của hộp 1..5: 0, 1, 3, 7, 14 ngày (tính theo ngày, hạn là 0 giờ của ngày đó).
abstract final class Leitner {
  static const intervalDays = [0, 1, 3, 7, 14];
  static const maxBox = 5;

  /// Hộp và hạn ôn mới sau một lần trả lời.
  static (int box, DateTime due) next(int box, bool correct, DateTime now) {
    if (!correct) return (1, now);
    final b = min(box + 1, maxBox);
    return (b, DateTime(now.year, now.month, now.day + intervalDays[b - 1]));
  }

  /// Từ chưa ôn lần nào ([WordRecord.dueAt] = null) cũng tính là đến hạn.
  static bool isDue(WordRecord r, DateTime now) =>
      r.dueAt == null || !r.dueAt!.isAfter(now);
}

/// Số đồ vật trong một lượt săn (CN 22) và điểm mỗi đồ vật tìm được.
const huntSize = 5;
const huntPointsEach = 10;

/// Chủ đề dễ tìm thấy trong nhà, ưu tiên khi chọn đồ vật để săn.
const huntTopics = {
  'kitchen',
  'food',
  'furniture',
  'study',
  'electronics',
  'clothing',
};

/// Chọn [count] đồ vật khác nhau để săn: chỉ lấy từ đã có bản dịch, ưu tiên đồ trong nhà.
List<String> pickHuntTargets(
  Dictionary dict,
  Random rng, {
  int count = huntSize,
}) {
  final all = [
    for (final w in dict.words)
      if (w.translated) w,
  ]..shuffle(rng);
  final indoor = [
    for (final w in all)
      if (huntTopics.contains(w.topic)) w,
  ];
  final rest = [
    for (final w in all)
      if (!huntTopics.contains(w.topic)) w,
  ];
  return [
    for (final Word w in [...indoor, ...rest].take(count)) w.id,
  ];
}

/// Nhãn trong [targets] (chưa có trong [found]) khớp với một nhãn máy nhận ra.
List<String> huntMatches(
  List<String> targets,
  List<String> found,
  Iterable<Candidate> candidates,
) {
  final seen = {for (final c in candidates) c.label.toLowerCase()};
  final done = {for (final f in found) f.toLowerCase()};
  return [
    for (final t in targets)
      if (!done.contains(t.toLowerCase()) && seen.contains(t.toLowerCase())) t,
  ];
}
