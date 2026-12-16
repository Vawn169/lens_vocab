import 'dart:convert';

import 'package:flutter/services.dart';

import 'word.dart';

/// Từ điển offline: nhãn ML Kit (tiếng Anh) → tên tiếng Việt và 7 ngôn ngữ.
/// Đọc từ `assets/data/tu_dien.json`.
class Dictionary {
  Dictionary(Map<String, Word> words, {Map<String, String>? topics})
      : _words = {...words},
        _lower = {for (final k in words.keys) k.toLowerCase(): k},
        topics = topics ?? const {};

  factory Dictionary.fromJsonString(String source) {
    final j = jsonDecode(source) as Map<String, dynamic>;
    final words = <String, Word>{
      for (final e in (j['words'] as Map<String, dynamic>).entries) e.key: Word.fromJson(e.key, e.value as Map<String, dynamic>),
    };
    return Dictionary(words, topics: (j['topics'] as Map<String, dynamic>).cast<String, String>());
  }

  static const assetPath = 'assets/data/tu_dien.json';

  static Future<Dictionary> load([AssetBundle? bundle]) async =>
      Dictionary.fromJsonString(await (bundle ?? rootBundle).loadString(assetPath));

  final Map<String, Word> _words;
  final Map<String, String> _lower;

  /// Mã chủ đề → tên tiếng Việt.
  final Map<String, String> topics;

  List<Word> get words => _words.values.toList();

  int get length => _words.length;

  /// Tìm theo nhãn, không phân biệt hoa thường. null nếu chưa có.
  Word? find(String label) {
    final k = _lower[label.trim().toLowerCase()];
    return k == null ? null : _words[k];
  }

  /// Thêm từ mới (từ do Gemini tạo). Không ghi đè từ đã có; trả về false nếu đã có.
  bool add(Word w) {
    final k = w.id.trim().toLowerCase();
    if (k.isEmpty || _lower.containsKey(k)) return false;
    _words[w.id] = w;
    _lower[k] = w.id;
    return true;
  }

  /// Luôn trả về một [Word]: nhãn lạ thì chỉ có tên tiếng Anh ([Word.translated] = false).
  Word lookup(String label) => find(label) ?? Word.unknown(label);

  String topicName(String code) => topics[code] ?? 'Khác';
}
