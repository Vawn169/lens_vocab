import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import '../data/dictionary.dart';
import '../data/repository.dart';
import 'image_tools.dart';
import 'recognition.dart';
import 'recognition_tuning.dart';
import 'vision.dart';

/// Tìm vị trí các đồ vật trong ảnh (CN 37). Bản thật dùng google_mlkit_object_detection.
abstract interface class ObjectDetectorService {
  /// Khung các đồ vật, tính bằng điểm ảnh của ảnh (đúng chiều như khi hiện).
  /// Có thể ném lỗi (ví dụ mô hình chưa tải về): bên gọi tự xử lý.
  Future<List<ui.Rect>> detect(String imagePath);

  Future<void> close();
}

/// Không tìm đồ vật: app chạy như trước CN 37.
class NoObjectDetector implements ObjectDetectorService {
  const NoObjectDetector();

  @override
  Future<List<ui.Rect>> detect(String imagePath) async => const [];

  @override
  Future<void> close() async {}
}

/// Một đồ vật giữ lại: khung (tọa độ 0..1 của ảnh), tên đã gắn, độ nổi bật.
class FoundObject {
  const FoundObject(this.box, this.label, this.score);

  final ui.Rect box;
  final Candidate label;
  final double score;
}

/// Độ nổi bật: khung lớn, gần giữa ảnh và độ tin cậy cao thì nổi bật hơn.
double prominence(
  ui.Rect box,
  double confidence, {
  double centerWeight = Tuning.centerWeight,
}) {
  final area = (box.width * box.height).clamp(0.0, 1.0);
  // Khoảng cách từ tâm khung tới giữa ảnh, chia cho khoảng cách xa nhất (góc ảnh) → 0..1.
  final d = (box.center - const ui.Offset(0.5, 0.5)).distance / math.sqrt(0.5);
  return confidence * math.sqrt(area) * (1 - centerWeight * d.clamp(0.0, 1.0));
}

/// Khung điểm ảnh → tọa độ 0..1, cắt phần thừa ra ngoài ảnh.
ui.Rect normalizeBox(ui.Rect px, ui.Size image) => ui.Rect.fromLTRB(
  (px.left / image.width).clamp(0.0, 1.0),
  (px.top / image.height).clamp(0.0, 1.0),
  (px.right / image.width).clamp(0.0, 1.0),
  (px.bottom / image.height).clamp(0.0, 1.0),
);

/// Nới khung mỗi bên [padding] × cạnh khung, không vượt ra ngoài ảnh.
ui.Rect padBox(ui.Rect norm, {double padding = Tuning.objectCropPadding}) {
  final px = norm.width * padding;
  final py = norm.height * padding;
  return ui.Rect.fromLTRB(
    (norm.left - px).clamp(0.0, 1.0),
    (norm.top - py).clamp(0.0, 1.0),
    (norm.right + px).clamp(0.0, 1.0),
    (norm.bottom + py).clamp(0.0, 1.0),
  );
}

/// Đồ vật nhỏ nhất chứa điểm [p] (tọa độ 0..1); null nếu không có.
int? objectAt(List<FoundObject> objects, ui.Offset p) {
  int? hit;
  for (var i = 0; i < objects.length; i++) {
    final b = objects[i].box;
    if (!b.contains(p)) continue;
    if (hit == null ||
        b.width * b.height < objects[hit].box.width * objects[hit].box.height) {
      hit = i;
    }
  }
  return hit;
}

/// CN 37: tìm khung đồ vật → cắt từng vùng → Image Labeling → chỉ giữ đồ vật có tên trong
/// từ điển, đủ tin cậy, không quá nhỏ. Sắp theo độ nổi bật giảm dần.
///
/// Không bao giờ ném lỗi: Object Detection lỗi / quá lâu (ví dụ mô hình chưa tải về, máy chưa
/// có mạng) thì trả danh sách rỗng và app chạy như cũ.
Future<List<FoundObject>> findObjects({
  required String path,
  required ui.Size image,
  required ObjectDetectorService detector,
  required ImageToolsService images,
  required ImageLabelerService labeler,
  required Dictionary dict,
  required Future<Directory> Function() tempDir,
  Duration timeout = Tuning.detectTimeout,
}) async {
  final List<ui.Rect> raw;
  try {
    raw = await detector.detect(path).timeout(timeout);
  } on Object catch (e) {
    tuningLog(() => '[8c-vat] khong tim duoc khung: $e');
    return const [];
  }
  final boxes = [
    for (final r in raw.take(Tuning.maxObjects))
      if (normalizeBox(r, image) case final b
          when b.width * b.height >= Tuning.minObjectArea)
        b,
  ];
  tuningLog(() => '[8c-vat] khung=${raw.length} du_lon=${boxes.length}');
  if (boxes.length < 2) return const [];

  final crops = <String>[];
  final found = <FoundObject>[];
  try {
    final dir = await tempDir();
    final stamp = DateTime.now().microsecondsSinceEpoch;
    for (var i = 0; i < boxes.length; i++) {
      crops.add('${dir.path}${Platform.pathSeparator}object_${stamp}_$i.bmp');
    }
    final ok = await images.cropAll(path, [
      for (final b in boxes) padBox(b),
    ], crops);
    final tops = <List<Candidate>?>[];
    for (var i = 0; i < boxes.length; i++) {
      if (!ok[i]) {
        tops.add(null);
        continue;
      }
      final raw = await labeler.label(crops[i]);
      tops.add(topCandidates(raw, max: raw.length));
    }
    // Lượt 1: tên riêng từng khung. Lượt 2: đồ vật sát điểm nhau thì theo tên khung khác.
    final firstPass = [
      for (final top in tops) top == null ? null : pickForBox(top, dict),
    ];
    for (var i = 0; i < boxes.length; i++) {
      final top = tops[i];
      if (top == null) continue;
      final prefer = {
        for (var j = 0; j < boxes.length; j++)
          if (j != i && firstPass[j] != null) firstPass[j]!.label.toLowerCase(),
      };
      final keep = pickForBox(top, dict, prefer: prefer);
      tuningLog(
        () =>
            '[8c-vat] khung=${boxes[i]} top=${top.map((c) => '${c.label}:${c.confidence.toStringAsFixed(2)}').join(',')} giu=${keep?.label}',
      );
      if (keep != null) {
        found.add(
          FoundObject(boxes[i], keep, prominence(boxes[i], keep.confidence)),
        );
      }
    }
  } on Object catch (e) {
    tuningLog(() => '[8c-vat] loi khi gan nhan: $e');
    return const [];
  } finally {
    for (final c in crops) {
      try {
        final f = File(c);
        if (f.existsSync()) f.deleteSync();
      } on FileSystemException {
        // Bỏ qua: không xóa được file tạm thì để hệ thống dọn.
      }
    }
  }
  found.sort((a, b) => b.score.compareTo(a.score));
  return found;
}
