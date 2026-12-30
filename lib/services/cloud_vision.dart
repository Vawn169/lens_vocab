import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:firebase_ai/firebase_ai.dart' hide Candidate;
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../data/dictionary.dart';
import '../data/language.dart';
import '../data/repository.dart';
import '../data/word.dart';
import 'name_aliases.dart';

/// Nhận diện bằng AI trực tuyến (Gemini, Văn duyệt firebase_ai 16/12/2026).
/// Có mạng: lượt 1, Gemini xem ảnh, chọn tên trong danh sách đồ vật và gọi thêm tên tự do; app
/// dò tên tự do trong từ điển + bảng tên gọi khác ([findByName]). Chỉ khi vẫn không thấy, lượt 2
/// (chỉ gửi chữ, không gửi ảnh) nhờ Gemini tạo từ mới (tên + 7 thứ tiếng). Mất mạng, lỗi, hết
/// lượt hoặc Gemini không chắc: trả null để app dùng nhận diện offline (ML Kit + Lite4) như cũ.
abstract interface class CloudLabelerService {
  /// Đồ vật chính trong ảnh; null = không có câu trả lời dùng được.
  /// [region] = ảnh là vùng cắt quanh chỗ người dùng chạm: gọi tên thứ nằm giữa vùng đó
  /// (kể cả bàn tay), không phải đồ vật chính của cả ảnh.
  Future<CloudAnswer?> identify(
    String imagePath,
    Dictionary dict, {
    bool region = false,
  });
}

/// Câu trả lời của Gemini: [candidate] là khóa từ điển kèm độ chắc. [newWord] khác null khi
/// đồ vật chưa có trong từ điển: app phải thêm từ này vào từ điển trước khi hiện kết quả.
class CloudAnswer {
  const CloudAnswer(this.candidate, [this.newWord]);

  final Candidate candidate;
  final Word? newWord;
}

/// Không dùng AI trực tuyến (chưa cấu hình Firebase, hoặc trong test).
class NoCloudLabeler implements CloudLabelerService {
  const NoCloudLabeler();

  @override
  Future<CloudAnswer?> identify(
    String imagePath,
    Dictionary dict, {
    bool region = false,
  }) async => null;
}

/// Giá trị Gemini trả khi đồ vật không có trong danh sách.
const cloudNone = 'NONE';

/// Gemini phải chắc ít nhất mức này mới dùng (tự đánh giá của Gemini, không phải số đo).
const cloudMinConfidence = 0.5;

/// Chủ đề cho từ mới (khớp mã chủ đề trong tu_dien.json, trừ con người / cảnh vật / hoạt động).
const cloudTopics = [
  'kitchen',
  'food',
  'furniture',
  'study',
  'electronics',
  'clothing',
  'animal',
  'nature',
  'vehicle',
  'other',
];

/// Lượt 1 (kèm ảnh): chỉ gọi tên, câu trả lời ngắn để nhanh.
const cloudPrompt =
    'Identify the single main thing in this photo (the one the user is pointing the camera '
    'at). If a hand holds an object, answer the object, not the hand. If the photo is mainly a '
    'landscape or scene (beach, sunset, mountain, sky...) or a person (singer, baby...), that '
    'scene or person is the main thing. Set "object" to exactly one name from the allowed '
    'list, or "$cloudNone" if none fits. Always set "name" to the most specific common English '
    'name of the main thing (singular, lowercase, 1-3 words, no brand, e.g. "banana", "beach", '
    '"singer"), or "$cloudNone" only if the photo shows nothing clear. Give your confidence '
    'from 0 to 1.';

/// Lượt 1 cho vùng cắt quanh chỗ chạm: gọi tên đúng thứ ở giữa (chạm vào tay thì là tay).
const cloudRegionPrompt =
    'This image is a crop around the point the user tapped on a photo. Identify the single '
    'thing exactly at the center of this crop, even if it is a body part (hand, foot...), a '
    'person or part of a scene. Set "object" to exactly one name from the allowed list, or '
    '"$cloudNone" if none fits. Always set "name" to the most specific common English name '
    'of that thing (singular, lowercase, 1-3 words, no brand), or "$cloudNone" only if '
    'nothing is clear. Give your confidence from 0 to 1.';

/// Câu hỏi kèm danh sách tên được phép. Không ép bằng enum trong schema: Gemini từ chối enum
/// 236 giá trị ("too much branching", đo trên điện thoại 16/12/2026).
///
/// [list] = `objects` (mặc định): bỏ các từ con người / cảnh vật / hoạt động cho câu hỏi ngắn
/// hơn (đo 16/12/2026: 29/29 ảnh đúng, ~955 thay vì ~1.095 token); các từ đó vẫn được nhận nhờ
/// tên tự do + [findByName]. `all`: gửi đủ.
String cloudPromptFor(
  Dictionary dict, {
  String list = CloudConfig.list,
  bool region = false,
}) {
  const skip = {'people', 'scenery', 'activity'};
  final names = [
    for (final w in dict.words)
      if (list != 'objects' || !skip.contains(w.topic)) w.id,
  ];
  final prompt = region ? cloudRegionPrompt : cloudPrompt;
  return '$prompt\nAllowed names: ${names.join(', ')}';
}

/// Schema lượt 1: {"object", "name", "confidence"}.
Schema cloudSchema() => Schema.object(
  properties: {
    'object': Schema.string(
      description: 'One name from the allowed list, or $cloudNone',
    ),
    'name': Schema.string(description: 'Common English name'),
    'confidence': Schema.number(),
  },
  propertyOrdering: ['object', 'name', 'confidence'],
);

/// Lượt 1 đọc được: [object] (tên trong danh sách hoặc NONE), [name] (tên tự do), độ chắc.
class CloudGuess {
  const CloudGuess(this.object, this.name, this.confidence);

  final String object;
  final String name;
  final double confidence;
}

/// Đọc câu trả lời lượt 1; null nếu sai định dạng hoặc kém chắc chắn.
CloudGuess? parseCloudGuess(String? text) {
  if (text == null) return null;
  final Object? j;
  try {
    j = jsonDecode(text);
  } on FormatException {
    return null;
  }
  if (j is! Map) return null;
  final object = j['object'];
  final name = j['name'];
  final conf = j['confidence'];
  if (object is! String) return null;
  final c = conf is num ? conf.toDouble().clamp(0.0, 1.0) : 0.0;
  if (c < cloudMinConfidence) return null;
  return CloudGuess(object.trim(), name is String ? name.trim() : '', c);
}

/// Từ trong từ điển ứng với lượt 1: tên trong danh sách, không thì dò tên tự do
/// ([findByName]: kể cả 67 từ con người / cảnh vật / hoạt động không gửi đi và tên gọi khác).
/// null = cần tạo từ mới cho [CloudGuess.name] (nếu tên đó dùng được, xem [newWordName]).
///
/// Tên tự do có trong từ điển thì ưu tiên (cụ thể hơn: ảnh chuối Gemini chọn "Fruit" nhưng
/// gọi tên "banana", đo 16/12/2026), không thì dùng tên chọn trong danh sách.
Word? resolveGuess(CloudGuess g, Dictionary dict) {
  final byName = findByName(g.name, dict);
  if (byName != null) return byName;
  if (g.object == cloudNone) return null;
  return dict.find(g.object) ?? findByName(g.object, dict);
}

/// Tên tự do dùng được để tạo từ mới; null nếu rỗng, là NONE hoặc quá dài.
String? newWordName(CloudGuess g) {
  final n = g.name.toLowerCase();
  if (n.isEmpty || n == cloudNone.toLowerCase() || n.length > 40) return null;
  return n;
}

/// Lượt 2 (chỉ gửi chữ): nhờ Gemini soạn từ mới cho đồ vật tên [name].
String newWordPrompt(String name) =>
    'Create a vocabulary entry for the object "$name" for a Vietnamese learner. '
    '"en" is its common English name (singular, lowercase, 1-3 words, no brand), "vi" is '
    'its natural Vietnamese name (e.g. "Cái bật lửa"), one emoji, topic, IPA for English, '
    'Japanese with romaji, Korean with Revised Romanization, Simplified Chinese with pinyin '
    '(tone marks), French, German and Spanish with the definite article, and one short '
    'simple English example sentence with its Vietnamese translation, plus the same sentence '
    'in natural Japanese, Korean, Simplified Chinese, French, German and Spanish.';

/// Các trường của từ mới (đều bắt buộc).
const _newWordFields = [
  'en',
  'vi',
  'emoji',
  'topic',
  'ipa',
  'ja',
  'ja_romaji',
  'ko',
  'ko_roman',
  'zh',
  'zh_pinyin',
  'fr',
  'de',
  'es',
  'example_en',
  'example_vi',
];

/// Câu ví dụ ở các tiếng khác. Thiếu hoặc quá dài thì chỉ bỏ câu đó, vẫn nhận từ mới.
const _exampleLangs = ['ja', 'ko', 'zh', 'fr', 'de', 'es'];

/// Schema lượt 2: các trường của từ mới.
Schema newWordSchema() => Schema.object(
  properties: {
    for (final f in _newWordFields)
      f: f == 'topic'
          ? Schema.enumString(enumValues: cloudTopics)
          : Schema.string(),
    for (final l in _exampleLangs) 'example_$l': Schema.string(),
  },
  optionalProperties: [for (final l in _exampleLangs) 'example_$l'],
  propertyOrdering: [
    ..._newWordFields,
    for (final l in _exampleLangs) 'example_$l',
  ],
);

/// Đọc câu trả lời lượt 2; null nếu sai định dạng hoặc thiếu trường.
Word? parseNewWord(String? text) {
  if (text == null) return null;
  try {
    final j = jsonDecode(text);
    return j is Map ? newWordFromJson(j) : null;
  } on FormatException {
    return null;
  }
}

/// Từ mới từ câu trả lời lượt 2; null nếu thiếu trường, quá dài hoặc chủ đề lạ.
Word? newWordFromJson(Map<dynamic, dynamic> j) {
  final v = <String, String>{};
  for (final f in _newWordFields) {
    final x = j[f];
    if (x is! String) return null;
    final t = x.trim();
    // Câu ví dụ được dài hơn (đo 16/12/2026: câu tiếng Việt 81 ký tự bị loại oan).
    final max = f.startsWith('example') ? 160 : 80;
    if (t.isEmpty || t.length > max) return null;
    v[f] = t;
  }
  final en = v['en']!.toLowerCase();
  if (en.length > 40 || en == cloudNone.toLowerCase()) return null;
  final examples = <String, Term>{};
  for (final l in _exampleLangs) {
    final x = j['example_$l'];
    final t = x is String ? x.trim() : '';
    if (t.isNotEmpty && t.length <= 160) examples[l] = Term(t);
  }
  final topic = v['topic']!;
  if (!cloudTopics.contains(topic)) return null;
  return Word(
    id: en[0].toUpperCase() + en.substring(1),
    emoji: v['emoji']!,
    // Gemini có lúc viết thường ("cái ống nghe"): viết hoa chữ đầu như các từ có sẵn.
    vi: v['vi']![0].toUpperCase() + v['vi']!.substring(1),
    topic: topic,
    terms: {
      'en': Term(en, v['ipa']),
      'ja': Term(v['ja']!, v['ja_romaji']),
      'ko': Term(v['ko']!, v['ko_roman']),
      'zh': Term(v['zh']!, v['zh_pinyin']),
      'fr': Term(v['fr']!),
      'de': Term(v['de']!),
      'es': Term(v['es']!),
    },
    example: v['example_en'],
    exampleVi: v['example_vi'],
    examples: examples,
    onlineOnly: true,
    aiMade: true,
  );
}

/// Cấu hình Firebase lấy từ `--dart-define-from-file` lúc build (file không đưa lên GitHub).
/// Thiếu giá trị nào thì không dùng AI trực tuyến.
class CloudConfig {
  static const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

  /// Mô hình Gemini; mặc định bản Flash-Lite (rẻ, nhanh). Đo 16/12/2026: 3.1 Flash-Lite chậm
  /// hơn rõ; 2.5 Flash-Lite không cho dự án mới dùng.
  static const model = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-3.5-flash-lite',
  );

  /// App Check: `debug` (mặc định, cho bản cài tay khi demo) hoặc `playIntegrity` (bản CH Play).
  static const appCheck = String.fromEnvironment(
    'FIREBASE_APP_CHECK',
    defaultValue: 'debug',
  );

  /// Mã debug App Check tạo trong Firebase console (Bảo vệ → App Check → Quản lý mã gỡ lỗi).
  /// Trống thì thư viện tự sinh mã và in ra log.
  static const appCheckDebugToken = String.fromEnvironment(
    'FIREBASE_APPCHECK_DEBUG_TOKEN',
  );

  /// Làm nóng khi mở app (lấy sẵn mã App Check, phân giải tên máy chủ) để lần chụp đầu
  /// không chậm hơn các lần sau. Tắt bằng --dart-define=GEMINI_WARMUP=false (để đo so sánh).
  static const warmUp = bool.fromEnvironment(
    'GEMINI_WARMUP',
    defaultValue: true,
  );

  /// Danh sách tên gửi kèm câu hỏi: `objects` (mặc định) hoặc `all` (xem [cloudPromptFor]).
  static const list = String.fromEnvironment(
    'GEMINI_LIST',
    defaultValue: 'objects',
  );

  static bool get configured =>
      apiKey.isNotEmpty &&
      appId.isNotEmpty &&
      senderId.isNotEmpty &&
      projectId.isNotEmpty;
}

/// Mở Firebase + App Check. Trả về null (không dùng AI trực tuyến) nếu chưa cấu hình hoặc lỗi.
Future<CloudLabelerService?> startCloud() async {
  if (!CloudConfig.configured) return null;
  try {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: CloudConfig.apiKey,
        appId: CloudConfig.appId,
        messagingSenderId: CloudConfig.senderId,
        projectId: CloudConfig.projectId,
      ),
    );
    await FirebaseAppCheck.instance.activate(
      providerAndroid: CloudConfig.appCheck == 'playIntegrity'
          ? const AndroidPlayIntegrityProvider()
          : AndroidDebugProvider(
              debugToken: CloudConfig.appCheckDebugToken.isEmpty
                  ? null
                  : CloudConfig.appCheckDebugToken,
            ),
    );
    final g = GeminiLabeler();
    // Không chờ: app mở bình thường, việc làm nóng chạy nền.
    if (CloudConfig.warmUp) unawaited(g.warmUp());
    return g;
  } on Object catch (e) {
    debugPrint('Không mở được AI trực tuyến: $e');
    return null;
  }
}

/// Gọi Gemini qua Firebase AI Logic.
class GeminiLabeler implements CloudLabelerService {
  GeminiLabeler({this.timeout = const Duration(seconds: 12)});

  /// Quá thời gian này (tính cả 2 lượt) thì bỏ, dùng kết quả offline (mạng yếu không làm app
  /// đứng). Tạo từ mới cần 2 lượt nên để 12 giây. Từng thử giới hạn riêng lượt 1 là 8 giây
  /// (17/12) nhưng Gemini lúc đó trả lời mất 6–8,5 giây nên bị bỏ oan; đã bỏ giới hạn đó.
  /// Trường hợp có sóng mà hết data đã có [online] chặn sớm (≤ 2,5 giây).
  final Duration timeout;

  /// Lượt 1: xem ảnh, gọi tên (câu trả lời ngắn).
  late final GenerativeModel _model = _make(cloudSchema(), 120, image: true);

  /// Lượt 2: chỉ gửi chữ, soạn từ mới.
  late final GenerativeModel _wordModel = _make(newWordSchema(), 1200);

  static GenerativeModel _make(
    Schema schema,
    int maxTokens, {
    bool image = false,
  }) => FirebaseAI.googleAI().generativeModel(
    model: CloudConfig.model,
    generationConfig: GenerationConfig(
      temperature: 0,
      maxOutputTokens: maxTokens,
      mediaResolution: image ? MediaResolution.low : null,
      // Chỉ cần gọi tên / dịch: suy nghĩ ít nhất để trả lời nhanh (đo 16/12/2026: mặc định
      // mất 4,6–8 giây mỗi ảnh). Gemini 2.x không có mức suy nghĩ: tắt bằng ngân sách 0.
      thinkingConfig: CloudConfig.model.startsWith('gemini-2.')
          ? ThinkingConfig.withThinkingBudget(0)
          : ThinkingConfig.withThinkingLevel(ThinkingLevel.minimal),
      responseMimeType: 'application/json',
      responseSchema: schema,
    ),
  );

  /// Máy chủ Gemini của Firebase AI Logic.
  static const host = 'firebasevertexai.googleapis.com';

  /// Lấy sẵn mã App Check (lần gọi đầu khỏi phải chờ đổi mã) và chạm máy chủ một lần để máy
  /// phân giải sẵn tên miền. Không gửi ảnh, không tốn lượt Gemini. Lỗi thì bỏ qua.
  Future<void> warmUp() async {
    final watch = Stopwatch()..start();
    _model; // tạo sẵn đối tượng mô hình
    try {
      await FirebaseAppCheck.instance.getToken();
      final c = HttpClient()..connectionTimeout = const Duration(seconds: 5);
      try {
        final res = await (await c.headUrl(Uri.https(host, '/'))).close();
        await res.drain<void>();
      } finally {
        c.close();
      }
      debugPrint('[gemini] lam nong xong ${watch.elapsedMilliseconds}ms');
    } on Object catch (e) {
      debugPrint('[gemini] lam nong loi ${watch.elapsedMilliseconds}ms: $e');
    }
  }

  @override
  Future<CloudAnswer?> identify(
    String imagePath,
    Dictionary dict, {
    bool region = false,
  }) async {
    final watch = Stopwatch()..start();
    try {
      // Mất mạng thì biết ngay (tra tên máy chủ thất bại) để chuyển sang offline, khỏi chờ
      // hết [timeout].
      if (!await online()) {
        debugPrint('[gemini] khong co mang ${watch.elapsedMilliseconds}ms');
        return null;
      }
      final (mime, bytes) = await _image(imagePath);
      final res = await _model
          .generateContent([
            Content.multi([
              TextPart(cloudPromptFor(dict, region: region)),
              InlineDataPart(mime, bytes),
            ]),
          ])
          .timeout(timeout - watch.elapsed);
      _log('luot1', watch, res);
      final g = parseCloudGuess(res.text);
      if (g == null) return null;
      final known = resolveGuess(g, dict);
      if (known != null) return CloudAnswer(Candidate(known.id, g.confidence));
      final name = newWordName(g);
      if (name == null) return null;
      // Đồ vật thật sự mới: lượt 2 soạn từ (thời gian còn lại trong [timeout]).
      final left = timeout - watch.elapsed;
      if (left <= Duration.zero) return null;
      final res2 = await _wordModel
          .generateContent([Content.text(newWordPrompt(name))])
          .timeout(left);
      _log('luot2', watch, res2);
      final w = parseNewWord(res2.text);
      if (w == null) return null;
      // Gemini đặt tên trùng từ đã có thì dùng từ đó.
      final same = findByName(w.id, dict);
      if (same != null) return CloudAnswer(Candidate(same.id, g.confidence));
      return CloudAnswer(Candidate(w.id, g.confidence), w);
    } on Object catch (e) {
      // Mất mạng, quá giờ, hết lượt (QuotaExceeded), App Check từ chối…: dùng offline.
      debugPrint('[gemini] ${watch.elapsedMilliseconds}ms loi: $e');
      return null;
    }
  }

  static void _log(String step, Stopwatch w, GenerateContentResponse r) {
    final u = r.usageMetadata;
    debugPrint(
      '[gemini] $step ${w.elapsedMilliseconds}ms token_vao=${u?.promptTokenCount} '
      'token_ra=${u?.candidatesTokenCount} tra_loi=${r.text?.replaceAll('\n', ' ')}',
    );
  }

  /// Có internet thật: gửi một yêu cầu HEAD nhỏ tới máy chủ Gemini và nhận được trả lời
  /// (mã nào cũng được) trong [limit]. Chỉ tra tên miền (DNS) là chưa đủ: máy có sóng nhưng
  /// hết data vẫn tra được tên miền, khi đó app từng phải chờ Gemini hết 12 giây (thử máy 16/12).
  static Future<bool> online({Duration limit = const Duration(milliseconds: 2500)}) async {
    final c = HttpClient()..connectionTimeout = limit;
    try {
      Future<bool> probe() async {
        final res = await (await c.headUrl(Uri.https(host, '/'))).close();
        await res.drain<void>();
        return true;
      }

      return await probe().timeout(limit);
    } on Object {
      return false;
    } finally {
      c.close(force: true);
    }
  }

  /// Ảnh gửi Gemini. Vùng cắt khi chạm vào ảnh là BMP (Gemini không nhận) nên đổi sang PNG.
  static Future<(String, Uint8List)> _image(String path) async {
    final bytes = await File(path).readAsBytes();
    final p = path.toLowerCase();
    if (p.endsWith('.png')) return ('image/png', bytes);
    if (p.endsWith('.webp')) return ('image/webp', bytes);
    if (!p.endsWith('.bmp')) return ('image/jpeg', bytes);
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final frame = await codec.getNextFrame();
      try {
        final png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
        if (png == null) throw const FormatException('Không đổi được ảnh sang PNG');
        return ('image/png', png.buffer.asUint8List());
      } finally {
        frame.image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }
}
