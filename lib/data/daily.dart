import 'language.dart';
import 'word.dart';

/// CN 29: các mức mục tiêu ôn mỗi ngày người dùng chọn được, và mức mặc định.
const dailyGoalOptions = [5, 10, 20];
const defaultDailyGoal = 10;

/// Khóa ngày dạng "yyyy-MM-dd" (giờ trên máy).
String dayKey(DateTime d) {
  final l = d.toLocal();
  return '${l.year.toString().padLeft(4, '0')}-${l.month.toString().padLeft(2, '0')}-${l.day.toString().padLeft(2, '0')}';
}

/// CN 25: chọn từ của ngày [day] trong [candidates] (đã xếp theo thứ tự cố định).
/// Cùng ngày và cùng danh sách thì luôn ra cùng một từ; ngày khác thì thường ra từ khác.
String? pickWordOfDay(DateTime day, List<String> candidates) {
  if (candidates.isEmpty) return null;
  final l = day.toLocal();
  // Trộn số ngày để các ngày liền nhau không ra các từ liền nhau trong danh sách.
  final n =
      DateTime.utc(l.year, l.month, l.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
  final h = (n * 2654435761) & 0x7fffffff;
  return candidates[h % candidates.length];
}

/// Nội dung thông báo nhắc học có kèm từ của ngày.
String reminderBodyFor(Word w, String lang) {
  final t = w.terms[lang];
  final name = t == null
      ? w.vi
      : '${t.text}${t.reading == null ? '' : ' (${t.reading})'}';
  return 'Từ của ngày: ${w.emoji} ${w.vi} · ${languageOf(lang).short}: $name. Mở app để học và ôn bài nhé!';
}
