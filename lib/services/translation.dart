import 'package:material_ui/material_ui.dart';

import '../data/dictionary.dart';
import '../data/language.dart';
import '../data/word.dart';

/// Tiếng Việt: không nằm trong danh sách ngôn ngữ học, nhưng là đích dịch mặc định.
const vietnamese = Language('vi', 'Tiếng Việt', 'VI', Color(0xFF2B8A3E));

/// Như [languageOf] nhưng nhận cả 'vi'.
Language anyLanguageOf(String code) =>
    code == 'vi' ? vietnamese : languageOf(code);

/// Ngôn ngữ của chữ trên ảnh mà app đọc được (bộ đọc chữ Latin của ML Kit đọc được cả chữ
/// Việt có dấu). Thêm 'vi' ngày 17/12/2026: thử máy 16/12 chụp chữ Việt mà chỉ chọn được nguồn
/// tiếng Anh, bản dịch ra chữ vô nghĩa.
const ocrSourceLangs = ['en', 'vi', 'fr', 'de', 'es'];

/// Chữ cái chỉ tiếng Việt mới có (không có trong tiếng Pháp, Đức, Tây Ban Nha).
final _vietnameseOnly = RegExp(
  '[ăđơưạảãằắẳẵặầấẩẫậẹẻẽềếểễệỉĩịọỏồốổỗộờớởỡợụủũừứửữựỳỷỹỵ]',
  caseSensitive: false,
);

/// Đoán chữ đọc được là tiếng Việt: có ít nhất 2 chữ cái riêng của tiếng Việt.
bool looksVietnamese(String text) => _vietnameseOnly.allMatches(text).length >= 2;

/// Các gói dịch có thể tải: tiếng Việt trước, rồi 7 ngôn ngữ học.
final translateLangs = ['vi', for (final l in languages) l.code];

/// Dung lượng ước tính mỗi gói dịch, theo tài liệu của Google (chưa đo trên máy).
const translateModelMb = 30;

/// Dịch trên máy bằng ML Kit Translation (CN 7). Gói ngôn ngữ chỉ được tải khi người dùng bấm tải.
abstract interface class TranslatorService {
  Future<bool> isDownloaded(String lang);

  /// Tải gói ngôn ngữ. [wifiOnly] = true: chỉ tải khi có Wi-Fi (chưa có thì chờ).
  /// true nếu tải xong.
  Future<bool> download(String lang, {required bool wifiOnly});

  /// Xóa gói ngôn ngữ đã tải. true nếu xóa được.
  Future<bool> delete(String lang);

  /// Dịch [text]. Chỉ gọi khi [missingModels] rỗng (nếu thiếu gói, plugin sẽ tự tải).
  Future<String> translate(
    String text, {
    required String from,
    required String to,
  });
}

/// Gói cần có để dịch [from] → [to]. ML Kit dịch qua tiếng Anh nên luôn cần cả gói tiếng Anh.
List<String> requiredModels(String from, String to) =>
    {from, to, 'en'}.toList();

/// Các gói còn thiếu để dịch [from] → [to].
Future<List<String>> missingModels(
  TranslatorService t,
  String from,
  String to,
) async => [
  for (final code in requiredModels(from, to))
    if (!await t.isDownloaded(code)) code,
];

const _articles = [
  'the ',
  'a ',
  'an ',
  'le ',
  'la ',
  'les ',
  "l'",
  'der ',
  'die ',
  'das ',
  'el ',
  'los ',
  'las ',
];

String _norm(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r"[^\p{L}\p{N}']+", unicode: true), ' ')
    .trim();

String _stripArticle(String s) {
  for (final a in _articles) {
    if (s.startsWith(a) && s.length > a.length) {
      return s.substring(a.length).trim();
    }
  }
  return s;
}

/// Tìm trong [text] những từ có trong từ điển (không cần mạng, không cần gói dịch).
/// So theo tên của đồ vật trong ngôn ngữ [source] (bỏ mạo từ), với tiếng Anh thì so cả nhãn.
/// Trả về theo thứ tự xuất hiện trong [text], mỗi từ một lần.
List<Word> dictionaryMatches(String text, Dictionary dict, String source) {
  final hay = ' ${_norm(text)} ';
  final hits = <(int, Word)>[];
  for (final w in dict.words) {
    if (!w.translated) continue;
    final keys = {
      if (w.terms[source] case final t?) _stripArticle(_norm(t.text)),
      if (source == 'en') _norm(w.id),
      // Tên Việt nằm ở [Word.vi]; bỏ chữ "cái" đứng đầu (ví dụ "Cái ghế" → "ghế").
      if (source == 'vi') ...{_norm(w.vi), _norm(w.vi).replaceFirst(RegExp(r'^cái '), '')},
    }..removeWhere((k) => k.length < 2);
    var at = -1;
    for (final k in keys) {
      final i = hay.indexOf(' $k ');
      if (i >= 0 && (at < 0 || i < at)) at = i;
    }
    if (at >= 0) hits.add((at, w));
  }
  hits.sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final h in hits) h.$2];
}
