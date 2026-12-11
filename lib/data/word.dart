import 'language.dart';

/// Một từ vựng gắn với một đồ vật. [id] là nhãn tiếng Anh của ML Kit (khóa trong từ điển).
class Word {
  const Word({
    required this.id,
    required this.emoji,
    required this.vi,
    required this.terms,
    this.topic = 'other',
    this.example,
    this.exampleVi,
    this.alternatives = const [],
    this.translated = true,
  });

  /// Nhãn không có trong từ điển: chỉ có tên tiếng Anh.
  factory Word.unknown(String label) => Word(
        id: label,
        emoji: '🔎',
        vi: label,
        terms: {'en': Term(label.toLowerCase())},
        translated: false,
      );

  factory Word.fromJson(String label, Map<String, dynamic> j) {
    final terms = <String, Term>{
      for (final e in (j['terms'] as Map<String, dynamic>).entries)
        e.key: Term((e.value as Map)['t'] as String, (e.value as Map)['r'] as String?),
    };
    final ex = j['example'] as Map<String, dynamic>?;
    return Word(
      id: label,
      emoji: j['emoji'] as String? ?? '🔎',
      vi: j['vi'] as String,
      terms: terms,
      topic: j['topic'] as String? ?? 'other',
      example: ex?['en'] as String?,
      exampleVi: ex?['vi'] as String?,
      alternatives: [for (final s in (j['similar'] as List? ?? const [])) s as String],
    );
  }

  /// Nhãn ML Kit (tiếng Anh).
  String get label => id;

  final String id;
  final String emoji;
  final String vi;
  final Map<String, Term> terms;
  final String topic;

  /// Câu ví dụ tiếng Anh và bản dịch tiếng Việt.
  final String? example;
  final String? exampleVi;

  /// Nhãn gần giống, gợi ý khi máy đoán sai.
  final List<String> alternatives;

  /// false nếu nhãn chưa có trong từ điển.
  final bool translated;

  /// Tên trong [lang], hoặc tên tiếng Anh nếu chưa có bản dịch.
  String nameIn(String lang) => terms[lang]?.text ?? terms['en']?.text ?? id;
}
