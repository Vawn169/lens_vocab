import 'dart:io';
import 'dart:ui' as ui;

import '../data/dictionary.dart';
import '../data/photo_store.dart';
import '../data/repository.dart';
import '../data/word.dart';
import 'cloud_vision.dart';
import 'image_tools.dart';
import 'objects.dart';
import 'recognition_tuning.dart';
import 'vision.dart';

/// Số kết quả tối đa hiện cho người dùng chọn lại.
const maxCandidates = 5;

/// Gộp nhãn trùng (giữ độ tin cậy cao nhất), sắp giảm dần, lấy tối đa [max].
List<Candidate> topCandidates(List<Candidate> raw, {int max = maxCandidates}) {
  final best = <String, Candidate>{};
  for (final c in raw) {
    final k = c.label.toLowerCase();
    if (best[k] == null || best[k]!.confidence < c.confidence) best[k] = c;
  }
  final list = best.values.toList()
    ..sort((a, b) => b.confidence.compareTo(a.confidence));
  return list.take(max).toList();
}

/// Chọn kết quả chính: nhãn có độ tin cậy cao nhất. Nhưng nếu nhãn đó chưa có trong từ điển
/// mà có nhãn trong từ điển đạt ít nhất [ratio] lần độ tin cậy cao nhất, ưu tiên nhãn trong từ điển
/// (ví dụ ML Kit trả "Room" 0.80 và "Couch" 0.72 thì chọn "Couch").
Candidate? pickBest(
  List<Candidate> sorted,
  Dictionary dict, {
  double ratio = Tuning.preferDictionaryRatio,
}) {
  if (sorted.isEmpty) return null;
  final top = sorted.first;
  if (dict.find(top.label) != null) return top;
  for (final c in sorted) {
    if (c.confidence < top.confidence * ratio) break;
    if (dict.find(c.label) != null) return c;
  }
  return top;
}

/// Chủ đề không phải đồ vật: con người, cảnh vật, hoạt động.
const nonObjectTopics = {'people', 'scenery', 'activity'};

/// Kết quả chính của cả ảnh (chụp, thư viện, quét liên tục): như [pickBest], nhưng nếu kết quả
/// là con người / cảnh vật / hoạt động mà ảnh cũng có đồ vật trong từ điển đủ tin cậy
/// ([Tuning.minConfidence]) thì chọn đồ vật. Ví dụ tay cầm điện thoại: "Hand" 0.97 và
/// "Mobile phone" 0.70 thì chọn "Mobile phone".
/// Chạm vào một vùng trên ảnh (CN 38) vẫn dùng [pickBest]: chạm vào tay thì ra "Bàn tay".
Candidate? pickMain(List<Candidate> sorted, Dictionary dict) {
  final best = pickBest(sorted, dict);
  if (best == null) return null;
  if (!isPeopleOrScene(best.label, dict)) return unconfuse(best, sorted);
  for (final c in sorted) {
    if (c.confidence < Tuning.objectOverPeople) break;
    final o = dict.find(c.label);
    if (o != null && !nonObjectTopics.contains(o.topic)) {
      return unconfuse(c, sorted);
    }
  }
  return best;
}

/// Danh sách "Chọn tên khác": [best] rồi tới đồ vật có trong từ điển (kể cả chưa đủ tin cậy),
/// sau cùng là các nhãn còn lại. Ảnh tay cầm điện thoại nghiêng (15/12/2026): ML Kit ra
/// "Hand" 92%, "Mobile phone" chỉ 41% (đứng thứ 10, sau "Nail", "Flesh"…) nên trước đây
/// không có ô "Điện thoại" để chọn.
List<Candidate> suggestions(
  Candidate best,
  List<Candidate> sorted,
  Dictionary dict,
) {
  bool inDict(Candidate c) => dict.find(c.label) != null;
  bool isObject(Candidate c) => inDict(c) && !isPeopleOrScene(c.label, dict);
  final seen = {best.label.toLowerCase()};
  return [
    best,
    for (final c in [
      ...sorted.where(isObject),
      ...sorted.where(inDict),
      ...sorted,
    ])
      if (seen.add(c.label.toLowerCase())) c,
  ].take(maxSuggestions).toList();
}

/// Số ô tối đa trong "Chọn tên khác" khi ảnh có một kết quả (kể cả kết quả chính).
const maxSuggestions = 6;

/// Nhãn thuộc con người / cảnh vật / hoạt động (không phải đồ vật).
bool isPeopleOrScene(String label, Dictionary dict) {
  final w = dict.find(label);
  return w != null && nonObjectTopics.contains(w.topic);
}

/// Ảnh trơn, không có đồ vật rõ (bức tường, mặt bàn…) mà bị đoán thành cảnh vật ("Bầu trời")
/// với độ chắc không cao. [sharpness] = null (không đo được) thì coi như không trơn.
bool isBlankScene(Candidate? best, double? sharpness, Dictionary dict) =>
    best != null &&
    sharpness != null &&
    sharpness < Tuning.flatPhoto &&
    best.confidence <= Tuning.flatSceneConfidence &&
    dict.find(best.label)?.topic == 'scenery';

/// Nhãn ML Kit hay nhầm (đo trên điện thoại thật 15/12/2026, 16 ảnh mẫu): bàn phím laptop
/// ra "Musical instrument" 86–95%, còn "Computer" đứng sau 57–75%. ML Kit không có nhãn
/// "Laptop" nên khi có cả hai, "Computer" đủ tin cậy thì chọn "Computer". Từ 15/12/2026 có
/// thêm "Laptop" (từ mô hình Lite4): có thì ưu tiên "Laptop".
///
/// Nhãn chung chung của ML Kit gốc ("Tableware", "Fruit") cũng đổi sang đồ vật cụ thể của
/// Lite4 nếu có: ảnh chai nước ra "Tableware" 80%, "Bottle" 57% → chọn "Bottle".
const confusedLabels = {
  'musical instrument': ['laptop', 'keyboard', 'computer'],
  'tableware': ['bottle', 'cup', 'plate', 'bowl', 'spoon', 'teapot'],
  'fruit': ['banana', 'orange', 'lemon', 'pineapple', 'strawberry', 'apple'],
};

/// Đổi nhãn hay nhầm sang nhãn đúng hơn nếu nhãn đó cũng có mặt và đủ tin cậy.
Candidate unconfuse(Candidate c, List<Candidate> sorted) {
  final alts = confusedLabels[c.label.toLowerCase()];
  if (alts == null) return c;
  for (final alt in alts) {
    for (final o in sorted) {
      if (o.label.toLowerCase() == alt &&
          o.confidence >= Tuning.minConfidence) {
        return o;
      }
    }
  }
  return c;
}

/// Tên cho một khung đồ vật (CN 37): nhãn trong từ điển đủ tin cậy, ưu tiên đồ vật hơn
/// con người. Khung quanh điện thoại đang cầm thường có "Hand" 94% và "Mobile phone" 78%:
/// khung là của đồ vật nên chọn "Mobile phone". null nếu không có nhãn nào dùng được.
///
/// [prefer] = tên các khung khác trong cùng ảnh. Khi sau bàn tay có mấy đồ vật điểm sát nhau
/// (chênh dưới [Tuning.closeObjects]), chọn đồ vật trùng tên khung khác. Ảnh 2 tay cầm 2 iPhone
/// (15/12/2026): khung phải "Hand" 92%, "Paper" 78%, "Mobile phone" 74%; khung trái là
/// "Mobile phone" → chọn "Mobile phone". (Không dùng nhãn cả ảnh: ảnh bé cầm điện thoại
/// che mặt, cả ảnh ra "Glasses" 84% dù không có kính.)
Candidate? pickForBox(
  List<Candidate> sorted,
  Dictionary dict, {
  Set<String> prefer = const {},
}) {
  Candidate? first;
  for (final c in sorted) {
    if (c.confidence < Tuning.minConfidence) break;
    if (dict.find(c.label) == null) continue;
    if (!isPeopleOrScene(c.label, dict)) {
      if (first == null) return unconfuse(c, sorted);
      // Đồ vật đứng sau con người thì phải đủ chắc mới thay.
      if (c.confidence < Tuning.objectOverPeople) continue;
      for (final o in sorted) {
        if (o.confidence < Tuning.objectOverPeople ||
            o.confidence < c.confidence - Tuning.closeObjects) {
          break;
        }
        if (dict.find(o.label) == null || isPeopleOrScene(o.label, dict)) {
          continue;
        }
        if (prefer.contains(o.label.toLowerCase())) return unconfuse(o, sorted);
      }
      return unconfuse(c, sorted);
    }
    first ??= c;
  }
  return first;
}


/// Kết quả khi chạm vào một vùng (CN 38). Lấy nhãn tốt nhất của vùng, nhưng nếu nhãn đó
/// trùng kết quả đang xem ([current]) thì lấy nhãn kế tiếp trong từ điển: đang xem "Bàn tay"
/// mà chạm vào điện thoại (vùng cắt dính ngón tay) thì ra "Điện thoại"; chạm lại thì đổi qua lại.
Candidate? pickTap(List<Candidate> sorted, Dictionary dict, {String? current}) {
  final raw = pickBest(sorted, dict);
  if (raw == null) return null;
  final best = unconfuse(raw, sorted);
  final cur = current?.toLowerCase();
  if (cur == null || best.label.toLowerCase() != cur) return best;
  // Chạm lại: chỉ đổi sang một đồ vật khác (không đổi sang "Lông mi", "Miệng"… vô nghĩa).
  for (final c in sorted) {
    if (c.confidence < Tuning.minConfidence) break;
    if (c.label.toLowerCase() == cur || dict.find(c.label) == null) continue;
    if (isPeopleOrScene(c.label, dict)) continue;
    final next = unconfuse(c, sorted);
    if (next.label.toLowerCase() != cur) return next;
  }
  return best;
}

/// Kết quả một lần nhận diện.
class Recognition {
  const Recognition({
    required this.best,
    required this.candidates,
    required this.imagePath,
    this.blurry = false,
    this.objects = const [],
    this.imageSize,
    this.cloud = false,
    this.newWord,
  });

  final Candidate best;

  /// Tối đa 5 nhãn, giảm dần theo độ tin cậy, [best] đứng đầu.
  final List<Candidate> candidates;

  /// Ảnh đã chép vào thư mục của app.
  final String imagePath;

  /// CN 36: đủ tin cậy nhưng ảnh hơi mờ → màn kết quả hiện thêm cảnh báo.
  final bool blurry;

  /// CN 37: các đồ vật trong ảnh (từ 2 trở lên, nổi bật nhất đứng đầu = [best]); rỗng = như cũ.
  final List<FoundObject> objects;

  /// Kích thước ảnh, để vẽ viền đồ vật đúng chỗ; null khi không có [objects].
  final ui.Size? imageSize;

  /// [best] do AI trực tuyến (Gemini) chọn; false = nhận diện offline trên máy.
  final bool cloud;

  /// Từ mới Gemini tạo cho [best] (chưa có trong từ điển): phải thêm vào từ điển
  /// (AppState.addAiWord) trước khi lưu lượt quét và mở màn kết quả.
  final Word? newWord;
}

/// Kết luận của một lần nhận diện ảnh: [recognition] chỉ có khi [verdict] có kết quả.
class RecognitionOutcome {
  const RecognitionOutcome(this.verdict, [this.recognition]);

  final PhotoVerdict verdict;
  final Recognition? recognition;

  /// Câu báo cho người dùng khi không có kết quả (CN 36).
  String? get message => switch (verdict) {
    PhotoVerdict.tooBlurry => tooBlurryMessage,
    PhotoVerdict.noResult => noResultMessage,
    PhotoVerdict.blank => blankMessage,
    _ => null,
  };

  static const blurryWarning = 'Ảnh hơi mờ, kết quả có thể chưa chính xác';
  static const tooBlurryMessage =
      'Ảnh quá mờ, không nhận diện được. Hãy giữ máy yên rồi chụp lại';
  static const noResultMessage = 'Không tìm được kết quả';
  static const blankMessage =
      'Không thấy đồ vật rõ trong ảnh. Hãy đưa đồ vật vào giữa khung rồi chụp lại';
}

/// Ảnh → (chép vào thư mục app) → ML Kit + đo độ nét → kết luận (CN 36).
class Recognizer {
  Recognizer({
    required this.labeler,
    required this.dict,
    this.photos,
    this.images,
    this.detector,
    this.tempDir,
    this.cloud,
  });

  final ImageLabelerService labeler;
  final Dictionary dict;
  final PhotoStore? photos;

  /// Đo độ nét; null = không đo (coi như ảnh nét).
  final ImageToolsService? images;

  /// CN 37: tìm nhiều đồ vật; null (hoặc thiếu [images]/[tempDir]) = không tìm.
  final ObjectDetectorService? detector;

  /// Thư mục tạm để ghi các vùng cắt.
  final Future<Directory> Function()? tempDir;

  /// AI trực tuyến; null = chỉ nhận diện offline. Chia rõ hai chế độ (Văn chốt 16/12/2026):
  /// có mạng thì chỉ dùng Gemini (không chạy nhận diện offline, không trộn kết quả); mất mạng,
  /// Gemini lỗi / quá giờ / không chắc thì mới chạy nhận diện offline (ML Kit + Lite4).
  final CloudLabelerService? cloud;

  /// [sourceIsTemp] = ảnh tạm của camera: chép xong thì xóa bản tạm.
  /// Không có kết quả (mờ quá / không đủ tin cậy) thì ảnh cũng bị xóa.
  Future<RecognitionOutcome> recognize(
    String sourcePath, {
    bool sourceIsTemp = false,
  }) async {
    final store = photos;
    final path = store == null ? sourcePath : await store.keep(sourcePath);
    if (sourceIsTemp && path != sourcePath) {
      try {
        await File(sourcePath).delete();
      } on FileSystemException {
        // Bỏ qua: file tạm có thể đã bị hệ thống dọn.
      }
    }
    final c = cloud;
    if (c != null) {
      final sharp = images?.sharpness(path);
      final answer = await c.identify(path, dict);
      if (answer != null) {
        final sharpness = await sharp;
        tuningLog(
          () =>
              '[gemini] chon=${answer.candidate.label} moi=${answer.newWord != null}',
        );
        if (isBlankScene(answer.candidate, sharpness, dict)) {
          if (path != sourcePath) await store?.delete(path);
          return const RecognitionOutcome(PhotoVerdict.blank);
        }
        return _cloudOutcome(answer.candidate, path, sharpness, answer.newWord);
      }
      tuningLog(() => '[gemini] khong co ket qua -> nhan dien offline');
    }
    final List<Candidate> sorted;
    final double? sharpness;
    try {
      final sharp = images?.sharpness(path);
      // Giữ mọi nhãn (không chỉ 5 nhãn đầu) để tìm được đồ vật xếp sau con người / cảnh vật.
      final raw = await labeler.label(path);
      sorted = topCandidates(raw, max: raw.length);
      sharpness = await sharp;
    } catch (_) {
      if (path != sourcePath) await store?.delete(path);
      rethrow;
    }
    final best = pickMain(sorted, dict);
    final judged = judgePhoto(best, sharpness);
    final verdict = judged.hasResult && isBlankScene(best, sharpness, dict)
        ? PhotoVerdict.blank
        : judged;
    tuningLog(
      () =>
          '[8b-anh] nhan=${best?.label} tin_cay=${best?.confidence.toStringAsFixed(2)} do_net=${sharpness?.toStringAsFixed(1)} ket_luan=${verdict.name} top=${sorted.map((c) => '${c.label}:${c.confidence.toStringAsFixed(2)}').join(',')}',
    );
    final multi = await _objects(path);
    if (multi != null) {
      // Kết quả chính: đồ vật cả ảnh tin nhất nếu cũng có khung mang tên đó; không thì
      // đồ vật nổi bật nhất, ưu tiên đồ vật hơn con người (khung bàn tay to hơn điện thoại).
      // Có khung là con người (bàn tay…) thì đồ vật phải đủ chắc mới được lên đầu.
      final hasPeople = multi.objects.any(
        (o) => isPeopleOrScene(o.label.label, dict),
      );
      bool isObject(FoundObject o) =>
          !isPeopleOrScene(o.label.label, dict) &&
          o.label.confidence >=
              (hasPeople ? Tuning.objectOverPeople : Tuning.minConfidence);
      final whole = best != null &&
              !isPeopleOrScene(best.label, dict) &&
              best.confidence >= Tuning.objectOverPeople
          ? multi.objects
                .where(
                  (o) =>
                      o.label.label.toLowerCase() == best.label.toLowerCase(),
                )
                // Nhiều khung cùng tên thì lấy khung chắc nhất.
                .fold<FoundObject?>(
                  null,
                  (m, o) =>
                      m == null || o.label.confidence > m.label.confidence
                      ? o
                      : m,
                )
          : null;
      final main = whole ??
          multi.objects.where(isObject).firstOrNull ??
          multi.objects.first;
      final objects = [main, ...multi.objects.where((o) => o != main)];
      final first = main.label;
      final blurry = sharpness != null && sharpness < Tuning.sharpPhoto;
      final seen = <String>{};
      return RecognitionOutcome(
        blurry ? PhotoVerdict.okBlurry : PhotoVerdict.ok,
        Recognition(
          best: first,
          candidates: [
            for (final c in [for (final o in objects) o.label, ...sorted])
              if (seen.add(c.label.toLowerCase())) c,
          ].take(maxCandidates).toList(),
          imagePath: path,
          blurry: blurry,
          objects: objects,
          imageSize: multi.size,
        ),
      );
    }
    if (best == null || !verdict.hasResult) {
      if (path != sourcePath) await store?.delete(path);
      return RecognitionOutcome(verdict);
    }
    return RecognitionOutcome(
      verdict,
      Recognition(
        best: best,
        candidates: suggestions(best, sorted, dict),
        imagePath: path,
        blurry: verdict == PhotoVerdict.okBlurry,
      ),
    );
  }

  /// Kết quả khi Gemini trả lời được: chỉ tên Gemini, không kèm nhãn hay khung offline.
  RecognitionOutcome _cloudOutcome(
    Candidate hit,
    String path,
    double? sharpness,
    Word? newWord,
  ) {
    final blurry = sharpness != null && sharpness < Tuning.sharpPhoto;
    return RecognitionOutcome(
      blurry ? PhotoVerdict.okBlurry : PhotoVerdict.ok,
      Recognition(
        best: hit,
        candidates: [hit],
        imagePath: path,
        blurry: blurry,
        cloud: true,
        newWord: newWord,
      ),
    );
  }

  /// CN 37: chỉ dùng khi giữ được từ 2 đồ vật trở lên; còn lại chạy như cũ (null).
  Future<({List<FoundObject> objects, ui.Size size})?> _objects(
    String path,
  ) async {
    final d = detector;
    final tools = images;
    final tmp = tempDir;
    if (d == null || tools == null || tmp == null) return null;
    final size = await tools.size(path);
    if (size == null) return null;
    final objects = await findObjects(
      path: path,
      image: size,
      detector: d,
      images: tools,
      labeler: labeler,
      dict: dict,
      tempDir: tmp,
    );
    return objects.length < 2 ? null : (objects: objects, size: size);
  }
}
