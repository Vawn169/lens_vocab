import 'package:material_ui/material_ui.dart';

/// Huy hiệu thành tích (CN 28). Tiến độ tính từ dữ liệu thật trong database.
class BadgeDef {
  const BadgeDef(this.id, this.icon, this.title, this.description, this.target);

  final String id;
  final IconData icon;
  final String title;
  final String description;

  /// Số cần đạt.
  final int target;
}

/// Số liệu dùng để tính huy hiệu.
class BadgeInput {
  const BadgeInput({
    this.saved = 0,
    this.learned = 0,
    this.longestStreak = 0,
    this.perfectQuizzes = 0,
    this.fullHunts = 0,
    this.langsCorrect = 0,
    this.reviews = 0,
  });

  final int saved;
  final int learned;

  /// Chuỗi ngày học dài nhất từ trước tới nay (không chỉ chuỗi hiện tại).
  final int longestStreak;

  /// Số lượt đố vui đủ câu mà đúng hết.
  final int perfectQuizzes;

  /// Số lượt săn tìm đủ mọi đồ vật.
  final int fullHunts;

  /// Số ngôn ngữ đã có ít nhất 1 lần trả lời đúng.
  final int langsCorrect;
  final int reviews;
}

class BadgeStatus {
  const BadgeStatus(this.def, this.value);

  final BadgeDef def;

  /// Giá trị hiện tại (chưa cắt theo mục tiêu).
  final int value;

  bool get earned => value >= def.target;

  /// Tiến độ đã cắt về [0, target] để hiện "x / target".
  int get progress => value.clamp(0, def.target);
}

const badgeDefs = <BadgeDef>[
  BadgeDef(
    'first_word',
    Icons.bookmark_added_rounded,
    'Từ đầu tiên',
    'Lưu từ đầu tiên vào sổ',
    1,
  ),
  BadgeDef(
    'words_10',
    Icons.collections_bookmark_rounded,
    'Nhà sưu tầm',
    'Lưu 10 từ vào sổ',
    10,
  ),
  BadgeDef(
    'words_50',
    Icons.local_library_rounded,
    'Thư viện nhỏ',
    'Lưu 50 từ vào sổ',
    50,
  ),
  BadgeDef(
    'learned_10',
    Icons.verified_rounded,
    'Thuộc bài',
    'Đánh dấu đã thuộc 10 từ',
    10,
  ),
  BadgeDef(
    'streak_3',
    Icons.local_fire_department_rounded,
    'Khởi động',
    'Học 3 ngày liên tiếp',
    3,
  ),
  BadgeDef(
    'streak_7',
    Icons.whatshot_rounded,
    'Bền bỉ',
    'Học 7 ngày liên tiếp',
    7,
  ),
  BadgeDef(
    'quiz_perfect',
    Icons.emoji_events_rounded,
    'Điểm tuyệt đối',
    'Đúng hết một lượt đố vui',
    1,
  ),
  BadgeDef(
    'hunt_full',
    Icons.travel_explore_rounded,
    'Thợ săn',
    'Tìm đủ mọi đồ vật trong một lượt săn',
    1,
  ),
  BadgeDef(
    'three_langs',
    Icons.translate_rounded,
    'Đa ngôn ngữ',
    'Trả lời đúng ở 3 ngôn ngữ khác nhau',
    3,
  ),
  BadgeDef(
    'reviews_100',
    Icons.fitness_center_rounded,
    'Chăm chỉ',
    'Ôn tập 100 lượt',
    100,
  ),
];

List<BadgeStatus> computeBadges(BadgeInput i) => [
  for (final d in badgeDefs)
    BadgeStatus(d, switch (d.id) {
      'first_word' || 'words_10' || 'words_50' => i.saved,
      'learned_10' => i.learned,
      'streak_3' || 'streak_7' => i.longestStreak,
      'quiz_perfect' => i.perfectQuizzes,
      'hunt_full' => i.fullHunts,
      'three_langs' => i.langsCorrect,
      'reviews_100' => i.reviews,
      _ => 0,
    }),
];
