import 'dart:io';

import '../data/dictionary.dart';
import '../data/photo_store.dart';
import '../data/repository.dart';
import 'image_tools.dart';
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

/// Kết quả một lần nhận diện.
class Recognition {
  const Recognition({
    required this.best,
    required this.candidates,
    required this.imagePath,
    this.blurry = false,
  });

  final Candidate best;

  /// Tối đa 5 nhãn, giảm dần theo độ tin cậy, [best] đứng đầu.
  final List<Candidate> candidates;

  /// Ảnh đã chép vào thư mục của app.
  final String imagePath;

  /// CN 36: đủ tin cậy nhưng ảnh hơi mờ → màn kết quả hiện thêm cảnh báo.
  final bool blurry;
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
    _ => null,
  };

  static const blurryWarning = 'Ảnh hơi mờ, kết quả có thể chưa chính xác';
  static const tooBlurryMessage =
      'Ảnh quá mờ, không nhận diện được. Hãy giữ máy yên rồi chụp lại';
  static const noResultMessage = 'Không tìm được kết quả';
}

/// Ảnh → (chép vào thư mục app) → ML Kit + đo độ nét → kết luận (CN 36).
class Recognizer {
  Recognizer({
    required this.labeler,
    required this.dict,
    this.photos,
    this.images,
  });

  final ImageLabelerService labeler;
  final Dictionary dict;
  final PhotoStore? photos;

  /// Đo độ nét; null = không đo (coi như ảnh nét).
  final ImageToolsService? images;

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
    final List<Candidate> sorted;
    final double? sharpness;
    try {
      final sharp = images?.sharpness(path);
      sorted = topCandidates(await labeler.label(path));
      sharpness = await sharp;
    } catch (_) {
      if (path != sourcePath) await store?.delete(path);
      rethrow;
    }
    final best = pickBest(sorted, dict);
    final verdict = judgePhoto(best, sharpness);
    tuningLog(
      () =>
          '[8b-anh] nhan=${best?.label} tin_cay=${best?.confidence.toStringAsFixed(2)} do_net=${sharpness?.toStringAsFixed(1)} ket_luan=${verdict.name} top=${sorted.map((c) => '${c.label}:${c.confidence.toStringAsFixed(2)}').join(',')}',
    );
    if (best == null || !verdict.hasResult) {
      if (path != sourcePath) await store?.delete(path);
      return RecognitionOutcome(verdict);
    }
    return RecognitionOutcome(
      verdict,
      Recognition(
        best: best,
        candidates: [best, ...sorted.where((c) => c != best)],
        imagePath: path,
        blurry: verdict == PhotoVerdict.okBlurry,
      ),
    );
  }
}
