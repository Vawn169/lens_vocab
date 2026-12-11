import 'dart:math';

/// Mức đánh giá khi luyện nói.
enum Verdict { correct, close, wrong }

class PronunciationResult {
  const PronunciationResult(this.verdict, this.heard, this.similarity);

  final Verdict verdict;

  /// Câu máy nghe được gần với đáp án nhất.
  final String heard;

  /// 0..1
  final double similarity;
}

const _articles = {
  'en': ['a', 'an', 'the'],
  'fr': ['le', 'la', 'les', 'l', 'un', 'une', 'des'],
  'de': ['der', 'die', 'das', 'ein', 'eine'],
  'es': ['el', 'la', 'los', 'las', 'un', 'una'],
};

const _cjk = {'ja', 'ko', 'zh'};

const _accents = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'ç': 'c', 'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', //
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ñ': 'n', 'ò': 'o', 'ó': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o', //
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ÿ': 'y', 'ß': 'ss', 'œ': 'oe', 'æ': 'ae',
};

/// Chuẩn hóa để so sánh: chữ thường, bỏ dấu câu, bỏ mạo từ (fr/de/es/en), bỏ dấu
/// phụ (é → e), Katakana → Hiragana, bỏ khoảng trắng với ja/ko/zh.
String normalizeSpeech(String s, String lang) {
  var t = s.toLowerCase().trim();
  t = t.replaceAll(RegExp(r"""[.,!?;:¿¡。、！？「」『』'’"\-–()]"""), ' ');
  if (_cjk.contains(lang)) {
    final b = StringBuffer();
    for (final r in t.runes) {
      // Katakana (ァ..ヶ) → Hiragana: "リンゴ" và "りんご" coi như nhau.
      b.writeCharCode(r >= 0x30A1 && r <= 0x30F6 ? r - 0x60 : r);
    }
    return b.toString().replaceAll(RegExp(r'\s+'), '');
  }
  t = t.split('').map((c) => _accents[c] ?? c).join();
  final words = t.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  final arts = _articles[lang] ?? const [];
  while (words.length > 1 && arts.contains(words.first)) {
    words.removeAt(0);
  }
  return words.join(' ');
}

int _levenshtein(String a, String b) {
  final x = a.runes.toList(), y = b.runes.toList();
  var prev = List<int>.generate(y.length + 1, (i) => i);
  for (var i = 1; i <= x.length; i++) {
    final cur = List<int>.filled(y.length + 1, 0)..[0] = i;
    for (var j = 1; j <= y.length; j++) {
      cur[j] = min(min(cur[j - 1] + 1, prev[j] + 1), prev[j - 1] + (x[i - 1] == y[j - 1] ? 0 : 1));
    }
    prev = cur;
  }
  return prev[y.length];
}

/// Độ giống nhau 0..1 sau khi chuẩn hóa.
double similarity(String a, String b) {
  if (a == b) return 1;
  final n = max(a.runes.length, b.runes.length);
  return n == 0 ? 1 : 1 - _levenshtein(a, b) / n;
}

/// So câu máy nghe được với đáp án [target]:
/// - đúng: trùng khớp, hoặc câu nghe được có chứa đáp án (vd. "it's a cup" khi đáp án "cup");
/// - gần đúng: giống từ 60% trở lên;
/// - chưa đúng: còn lại.
PronunciationResult judgePronunciation(String target, String lang, List<String> heard) {
  final want = normalizeSpeech(target, lang);
  var best = const PronunciationResult(Verdict.wrong, '', 0);
  for (final h in heard) {
    final got = normalizeSpeech(h, lang);
    if (got.isEmpty) continue;
    final contains = _cjk.contains(lang) ? got.contains(want) : ' $got '.contains(' $want ');
    if (got == want || contains) return PronunciationResult(Verdict.correct, h, 1);
    final sim = similarity(want, got);
    if (sim > best.similarity) best = PronunciationResult(sim >= 0.6 ? Verdict.close : Verdict.wrong, h, sim);
  }
  return best;
}
