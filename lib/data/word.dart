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
    this.examples = const {},
    this.alternatives = const [],
    this.translated = true,
    this.onlineOnly = false,
    this.aiMade = false,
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
      examples: {
        for (final e in (ex ?? const <String, dynamic>{}).entries)
          if (e.value is Map) e.key: Term((e.value as Map)['t'] as String, (e.value as Map)['r'] as String?),
      },
      alternatives: [for (final s in (j['similar'] as List? ?? const [])) s as String],
      onlineOnly: j['online'] == true,
      aiMade: j['ai'] == true,
    );
  }

  /// Cùng định dạng với `tu_dien.json` (đọc lại bằng [Word.fromJson]).
  Map<String, Object?> toJson() => {
    'vi': vi,
    'emoji': emoji,
    'topic': topic,
    'terms': {
      for (final e in terms.entries)
        e.key: {'t': e.value.text, 'r': ?e.value.reading},
    },
    if (example != null || exampleVi != null)
      'example': {
        'en': ?example,
        'vi': ?exampleVi,
        for (final e in examples.entries)
          e.key: {'t': e.value.text, 'r': ?e.value.reading},
      },
    'similar': alternatives,
    if (onlineOnly) 'online': true,
    if (aiMade) 'ai': true,
  };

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

  /// Câu ví dụ cùng nghĩa ở các tiếng khác tiếng Anh (khóa = mã ngôn ngữ), kèm phiên âm nếu có.
  /// Do AI soạn, chưa kiểm chứng. Từ AI lưu trước bản 1.0.2 không có.
  final Map<String, Term> examples;

  /// Nhãn gần giống, gợi ý khi máy đoán sai.
  final List<String> alternatives;

  /// false nếu nhãn chưa có trong từ điển.
  final bool translated;

  /// Máy không tự nhận diện được (không có trong ML Kit lẫn Lite4): chỉ nhận ra khi có mạng.
  final bool onlineOnly;

  /// Từ do AI trực tuyến (Gemini) tạo khi gặp đồ vật chưa có trong từ điển; bản dịch chưa kiểm chứng.
  final bool aiMade;

  /// Câu ví dụ trong [lang]; null nếu chưa có.
  Term? exampleIn(String lang) {
    final en = example;
    if (lang == 'en') return en == null ? null : Term(en);
    return examples[lang];
  }

  /// Tên trong [lang], hoặc tên tiếng Anh nếu chưa có bản dịch.
  String nameIn(String lang) => terms[lang]?.text ?? terms['en']?.text ?? id;
}
