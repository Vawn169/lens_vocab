import 'dart:math';

import 'word.dart';

/// Bài tập theo câu (Văn duyệt 16/12/2026, tham khảo Babbel / Clozemaster: điền từ vào câu
/// ví dụ; Duolingo: ghép câu bằng ô chữ). Dùng câu ví dụ tiếng Anh có sẵn trong từ điển
/// (275/275 từ có câu Anh–Việt), chạy offline.
enum SentenceKind {
  /// Điền từ: câu tiếng Anh có chỗ trống, chọn 1 trong 4 từ.
  cloze,

  /// Nghe câu (máy đọc cả câu), chọn từ còn thiếu.
  listen,

  /// Ghép câu: xem nghĩa tiếng Việt, chạm các ô chữ tiếng Anh theo đúng thứ tự.
  order,
}

/// Chỗ trống trong câu.
const blank = '_____';

/// Số câu mỗi lượt.
const sentenceLength = 8;

/// Câu ghép tối đa bao nhiêu ô chữ (dài quá thì khó chạm trên điện thoại).
const maxOrderTokens = 10;

/// Một câu hỏi. [answer] = từ đúng đúng như viết trong câu (vd. "dishes"); [options] gồm
/// [answer] và 3 từ khác (điền từ / nghe). [tokens] = các ô chữ đúng thứ tự (ghép câu).
class SentenceQuestion {
  const SentenceQuestion({
    required this.word,
    required this.kind,
    required this.sentence,
    required this.meaning,
    this.blanked = '',
    this.answer = '',
    this.options = const [],
    this.tokens = const [],
  });

  final Word word;
  final SentenceKind kind;

  /// Câu tiếng Anh đầy đủ và nghĩa tiếng Việt.
  final String sentence;
  final String meaning;

  final String blanked;
  final String answer;
  final List<String> options;
  final List<String> tokens;
}

/// Tên tiếng Anh của [w] xuất hiện trong câu ví dụ (kể cả số nhiều, viết hoa đầu câu).
/// Tên nhiều chữ không có nguyên cụm thì thử chữ cuối ("electric fan" → "fan").
/// null nếu không tìm được.
({int start, int end, bool plural})? findTerm(Word w) {
  final s = w.example;
  final en = w.terms['en']?.text;
  if (s == null || en == null || en.isEmpty) return null;
  final words = en.trim().split(RegExp(r'\s+'));
  for (final t in {en.trim(), if (words.length > 1) words.last}) {
    final m = RegExp(
      '\\b${RegExp.escape(t)}(es|s)?\\b',
      caseSensitive: false,
    ).firstMatch(s);
    if (m != null) return (start: m.start, end: m.end, plural: m.group(1) != null);
  }
  return null;
}

/// Chia câu thành ô chữ theo khoảng trắng (dấu câu đi liền chữ đứng trước, như "sink.").
List<String> tokenize(String sentence) =>
    sentence.trim().split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();

/// Từ dùng được cho điền từ / nghe (câu chứa tên tiếng Anh).
bool canCloze(Word w) => w.exampleVi != null && findTerm(w) != null;

/// Từ dùng được cho ghép câu (câu không quá dài).
bool canOrder(Word w) {
  final s = w.example;
  if (s == null || w.exampleVi == null) return false;
  final n = tokenize(s).length;
  return n >= 3 && n <= maxOrderTokens;
}

/// Tạo câu hỏi kiểu [kind] cho [w]. [pool] = các từ khác để lấy đáp án nhiễu (ưu tiên cùng
/// chủ đề). null nếu [w] không dùng được cho kiểu này.
SentenceQuestion? makeQuestion(
  Word w,
  SentenceKind kind,
  List<Word> pool,
  Random rng,
) {
  final sentence = w.example;
  final meaning = w.exampleVi;
  if (sentence == null || meaning == null) return null;
  if (kind == SentenceKind.order) {
    if (!canOrder(w)) return null;
    return SentenceQuestion(
      word: w,
      kind: kind,
      sentence: sentence,
      meaning: meaning,
      tokens: tokenize(sentence),
    );
  }
  final at = findTerm(w);
  if (at == null) return null;
  final answer = sentence.substring(at.start, at.end);
  final capital = answer[0] != answer[0].toLowerCase();
  // Đáp án nhiễu cùng dạng với đáp án đúng (số nhiều, viết hoa đầu câu).
  String shape(String en) {
    var x = !at.plural
        ? en
        : (RegExp(r'(s|x|z|ch|sh)$').hasMatch(en) ? '${en}es' : '${en}s');
    if (capital) x = x[0].toUpperCase() + x.substring(1);
    return x;
  }

  final others = [
    for (final o in pool)
      if (o.id != w.id && o.terms['en'] != null) o,
  ]..shuffle(rng);
  // Cùng chủ đề trước cho khó hơn một chút, rồi tới chủ đề khác.
  others.sort(
    (a, b) => (a.topic == w.topic ? 0 : 1).compareTo(b.topic == w.topic ? 0 : 1),
  );
  final opts = <String>[answer];
  for (final o in others) {
    final x = shape(o.terms['en']!.text);
    if (opts.every((y) => y.toLowerCase() != x.toLowerCase())) opts.add(x);
    if (opts.length == 4) break;
  }
  if (opts.length < 2) return null;
  opts.shuffle(rng);
  return SentenceQuestion(
    word: w,
    kind: kind,
    sentence: sentence,
    meaning: meaning,
    blanked: sentence.replaceRange(at.start, at.end, blank),
    answer: answer,
    options: opts,
  );
}

/// Một lượt bài tập: [words] theo thứ tự ưu tiên (từ đến hạn ôn trước). [kind] null = trộn
/// ba kiểu. Từ không dùng được cho kiểu đã chọn thì bỏ qua.
List<SentenceQuestion> makeSession(
  List<Word> words,
  List<Word> pool,
  Random rng, {
  SentenceKind? kind,
  int length = sentenceLength,
}) {
  final out = <SentenceQuestion>[];
  final seen = <String>{};
  for (final w in words) {
    if (out.length >= length) break;
    if (!seen.add(w.id)) continue;
    final k = kind ?? SentenceKind.values[rng.nextInt(SentenceKind.values.length)];
    final q = makeQuestion(w, k, pool, rng) ??
        (kind == null ? makeQuestion(w, SentenceKind.cloze, pool, rng) : null);
    if (q != null) out.add(q);
  }
  return out;
}

/// Ghép câu đúng khi các ô đã chạm trùng thứ tự câu gốc (so chữ, không phân biệt hoa thường).
bool orderCorrect(List<String> picked, List<String> tokens) =>
    picked.length == tokens.length &&
    [
      for (var i = 0; i < tokens.length; i++)
        picked[i].toLowerCase() == tokens[i].toLowerCase(),
    ].every((x) => x);
