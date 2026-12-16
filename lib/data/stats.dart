import 'repository.dart';

/// Thống kê học tập (CN 23), tính từ dữ liệu thật trong sổ từ và bảng `reviews`.

DateTime _day(DateTime d) {
  final l = d.toLocal();
  return DateTime(l.year, l.month, l.day);
}

/// Một ngày trong biểu đồ 7 ngày: số từ khác nhau đã học (lưu mới hoặc ôn) trong ngày đó.
class DayStat {
  const DayStat(this.day, this.words);

  final DateTime day;
  final int words;
}

/// [days] ngày gần nhất tính tới hôm nay (cũ trước). Một từ vừa lưu vừa ôn trong ngày chỉ tính 1.
List<DayStat> wordsPerDay({
  required Iterable<WordRecord> saved,
  required Iterable<ReviewRecord> reviews,
  required DateTime now,
  int days = 7,
}) {
  final today = _day(now);
  final byDay = <DateTime, Set<String>>{};
  void add(DateTime at, String label) =>
      byDay.putIfAbsent(_day(at), () => {}).add(label.toLowerCase());
  for (final w in saved) {
    add(w.createdAt, w.label);
  }
  for (final r in reviews) {
    if (r.mode.countsAsStudy) add(r.createdAt, r.label);
  }
  return [
    for (var i = days - 1; i >= 0; i--)
      DayStat(
        DateTime(today.year, today.month, today.day - i),
        byDay[DateTime(today.year, today.month, today.day - i)]?.length ?? 0,
      ),
  ];
}

/// Số lần đúng / tổng số lần trả lời. [rate] = null khi chưa có lần nào.
class Accuracy {
  const Accuracy(this.correct, this.total);

  final int correct;
  final int total;

  double? get rate => total == 0 ? null : correct / total;
}

/// Săn đồ vật luôn ghi là đúng, Đúng hay Sai đoán bừa cũng đúng một nửa: không tính vào tỉ lệ đúng.
bool _graded(ReviewRecord r) => r.mode != ReviewMode.hunt && r.mode.countsAsStudy;

/// Tỉ lệ trả lời đúng (mọi kiểu ôn, trừ săn đồ vật và Đúng hay Sai).
Accuracy accuracyOf(Iterable<ReviewRecord> reviews) {
  var c = 0, t = 0;
  for (final r in reviews.where(_graded)) {
    t++;
    if (r.correct) c++;
  }
  return Accuracy(c, t);
}

/// Thống kê theo một ngôn ngữ học.
class LangStat {
  const LangStat(this.lang, this.words, this.accuracy);

  final String lang;

  /// Số từ khác nhau đã ôn bằng ngôn ngữ này (kể cả săn đồ vật, trừ trò Đúng hay Sai).
  final int words;
  final Accuracy accuracy;
}

/// Theo ngôn ngữ, giữ thứ tự của [langs]; ngôn ngữ khác có trong dữ liệu xếp sau.
List<LangStat> statsByLanguage(
  Iterable<ReviewRecord> reviews,
  List<String> langs,
) {
  final byLang = <String, List<ReviewRecord>>{};
  for (final r in reviews) {
    if (r.mode.countsAsStudy) byLang.putIfAbsent(r.lang, () => []).add(r);
  }
  final order = [...langs, ...byLang.keys.where((k) => !langs.contains(k))];
  return [
    for (final l in order)
      LangStat(
        l,
        {
          for (final r in byLang[l] ?? const <ReviewRecord>[])
            r.label.toLowerCase(),
        }.length,
        accuracyOf(byLang[l] ?? const []),
      ),
  ];
}

/// Số lần ôn theo từng kiểu.
Map<ReviewMode, int> countsByMode(Iterable<ReviewRecord> reviews) {
  final m = {for (final mode in ReviewMode.values) mode: 0};
  for (final r in reviews) {
    m[r.mode] = m[r.mode]! + 1;
  }
  return m;
}
