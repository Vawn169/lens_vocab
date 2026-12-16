import 'dart:math';

import 'dictionary.dart';
import 'word.dart';

/// Bài tập theo từ (Văn chọn 16/12/2026): A1 gõ từ, A2 xếp chữ cái, A3 đúng/sai tốc độ,
/// và B2 album sưu tập theo chủ đề. Chỉ là logic, không phụ thuộc giao diện.

/// Số câu mỗi lượt gõ từ / xếp chữ.
const spellLength = 8;

/// Thời gian một lượt Đúng/Sai tốc độ.
const speedRound = Duration(seconds: 60);

/// Tên tiếng Anh dùng để gõ / xếp chữ.
String spellAnswer(Word w) => w.terms['en']?.text ?? w.id.toLowerCase();

/// Chuẩn hóa câu trả lời gõ tay: chữ thường, bỏ khoảng trắng thừa, coi gạch nối như dấu cách.
String normalizeAnswer(String s) =>
    s.toLowerCase().replaceAll(RegExp(r"[-_]"), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

bool answerMatches(String typed, Word w) => normalizeAnswer(typed) == normalizeAnswer(spellAnswer(w));

/// Từ dùng được cho gõ / xếp chữ: chỉ chữ cái Latin, dấu cách hoặc gạch nối, 3–14 chữ cái.
bool canSpell(Word w) {
  if (!w.translated) return false;
  final a = spellAnswer(w);
  if (!RegExp(r"^[A-Za-z][A-Za-z \-]*[A-Za-z]$").hasMatch(a)) return false;
  final letters = a.replaceAll(RegExp(r'[ \-]'), '').length;
  return letters >= 3 && letters <= 14;
}

/// Gợi ý dạng "c _ _" : lộ [revealed] chữ cái đầu, dấu cách giữ nguyên (hiện thành khoảng rộng).
String spellHint(String answer, int revealed) {
  final out = <String>[];
  var n = 0;
  for (final ch in answer.split('')) {
    if (ch == ' ' || ch == '-') {
      out.add(' ');
      continue;
    }
    out.add(n < revealed ? ch : '_');
    n++;
  }
  return out.join(' ');
}

/// Số chữ cái (không tính dấu cách, gạch nối).
int letterCount(String answer) => answer.replaceAll(RegExp(r'[ \-]'), '').length;

/// Chữ cái của [answer] (không có dấu cách) đã xáo, chắc chắn khác thứ tự gốc khi có thể.
List<String> scrambleLetters(String answer, Random rng) {
  final letters = answer.toLowerCase().replaceAll(RegExp(r'[ \-]'), '').split('');
  final original = letters.join();
  final shuffled = [...letters];
  if (letters.toSet().length < 2) return shuffled;
  for (var i = 0; i < 20; i++) {
    shuffled.shuffle(rng);
    if (shuffled.join() != original) break;
  }
  return shuffled;
}

/// Ghép các chữ đã chọn thành từ, chèn lại dấu cách đúng chỗ như [answer].
String fillGaps(String answer, List<String> picked) {
  final b = StringBuffer();
  var i = 0;
  for (final ch in answer.split('')) {
    if (ch == ' ' || ch == '-') {
      b.write(ch);
    } else if (i < picked.length) {
      b.write(picked[i++]);
    } else {
      break;
    }
  }
  return b.toString();
}

/// Một thẻ của lượt Đúng/Sai: ảnh của [word] kèm tên [shown] trong ngôn ngữ đang học.
class SpeedCard {
  const SpeedCard({required this.word, required this.shown, required this.isTrue});

  final Word word;
  final String shown;
  final bool isTrue;
}

/// Tạo thẻ Đúng/Sai: khoảng một nửa là tên đúng, còn lại là tên của từ khác (ưu tiên cùng chủ đề
/// để khó hơn). [pool] là các từ có tên trong [lang].
SpeedCard makeSpeedCard(Word w, List<Word> pool, String lang, Random rng) {
  final right = w.nameIn(lang);
  if (rng.nextBool()) return SpeedCard(word: w, shown: right, isTrue: true);
  final others = [
    for (final o in pool)
      if (o.id != w.id && o.terms.containsKey(lang) && o.nameIn(lang) != right) o,
  ];
  if (others.isEmpty) return SpeedCard(word: w, shown: right, isTrue: true);
  final same = others.where((o) => o.topic == w.topic).toList();
  final from = same.isNotEmpty && rng.nextDouble() < 0.7 ? same : others;
  return SpeedCard(word: w, shown: from[rng.nextInt(from.length)].nameIn(lang), isTrue: false);
}

/// Một chủ đề trong album sưu tập.
class AlbumTopic {
  const AlbumTopic({required this.code, required this.name, required this.words, required this.collected});

  final String code;
  final String name;

  /// Các đồ vật trong chủ đề, đã sưu tập đứng trước.
  final List<Word> words;
  final Set<String> collected;

  int get have => words.where((w) => collected.contains(w.id)).length;
  int get total => words.length;
  bool get complete => total > 0 && have == total;
}

/// Album theo chủ đề của từ điển. Đồ vật được tính là đã sưu tập khi có trong [collected]
/// (đã lưu vào sổ, xem [AppState.collectedIds]). Từ do AI tạo không vào album vì không cố định.
/// Thứ tự: chủ đề có nhiều đồ vật đã sưu tập hơn đứng trước, rồi theo tên.
List<AlbumTopic> albumTopics(Dictionary dict, Set<String> collected) {
  final byTopic = <String, List<Word>>{};
  for (final w in dict.words) {
    if (!w.translated || w.aiMade) continue;
    byTopic.putIfAbsent(w.topic, () => []).add(w);
  }
  final list = [
    for (final e in byTopic.entries)
      AlbumTopic(
        code: e.key,
        name: dict.topics[e.key] ?? e.key,
        words: [...e.value]..sort((a, b) {
            final ca = collected.contains(a.id) ? 0 : 1;
            final cb = collected.contains(b.id) ? 0 : 1;
            return ca != cb ? ca - cb : a.vi.compareTo(b.vi);
          }),
        collected: collected,
      ),
  ]..sort((a, b) => a.have != b.have ? b.have - a.have : a.name.compareTo(b.name));
  return list;
}
