import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../data/repository.dart';
import 'recognition_tuning.dart';

/// Đo độ nét và cắt ảnh (CN 36, 38). Bản thật: [DeviceImageTools] (chỉ dùng dart:ui,
/// không thêm thư viện); test dùng bản giả.
abstract interface class ImageToolsService {
  /// Độ nét của ảnh (phương sai Laplacian, xem [laplacianVariance]); null nếu không đọc được.
  Future<double?> sharpness(String path);

  /// Kích thước ảnh (điểm ảnh, đúng chiều như khi hiện lên màn hình); null nếu không đọc được.
  Future<ui.Size?> size(String path);

  /// Cắt vùng [rect] (tọa độ 0..1 theo chiều rộng/cao ảnh) rồi ghi ra [outPath] dạng PNG.
  /// false nếu không cắt được.
  Future<bool> crop(String path, ui.Rect rect, String outPath);

  /// Như [crop] nhưng cắt nhiều vùng một lần (chỉ giải mã ảnh một lần). Trả về từng kết quả.
  Future<List<bool>> cropAll(
    String path,
    List<ui.Rect> rects,
    List<String> outPaths,
  );
}

/// Độ nét = phương sai của bộ lọc Laplacian (4·giữa − trái − phải − trên − dưới) trên ảnh xám.
/// Ảnh mờ ít cạnh sắc nên phương sai nhỏ. [step] > 1 thì lấy mẫu thưa (cách [step] điểm ảnh).
double laplacianVariance(
  List<int> gray,
  int width,
  int height, {
  int? rowStride,
  int step = 1,
}) {
  final stride = rowStride ?? width;
  var n = 0;
  var sum = 0.0;
  var sumSq = 0.0;
  for (var y = step; y < height - step; y += step) {
    final row = y * stride;
    for (var x = step; x < width - step; x += step) {
      final i = row + x;
      final v =
          4 * gray[i] -
          gray[i - step] -
          gray[i + step] -
          gray[i - step * stride] -
          gray[i + step * stride];
      sum += v;
      sumSq += v * v;
      n++;
    }
  }
  if (n == 0) return 0;
  final mean = sum / n;
  return sumSq / n - mean * mean;
}

/// Độ nét của khung hình quét liên tục, đo trên kênh sáng (Y) và lấy mẫu thưa cho nhanh.
double frameSharpness(
  LumaPlane luma, {
  int sampleSize = Tuning.sharpnessSampleSize,
}) {
  final step = math.max(
    1,
    (math.max(luma.width, luma.height) / sampleSize).ceil(),
  );
  return laplacianVariance(
    luma.bytes,
    luma.width,
    luma.height,
    rowStride: luma.rowStride,
    step: step,
  );
}

/// Kênh sáng (Y) của một khung hình camera: [width]×[height] điểm, mỗi dòng [rowStride] byte.
class LumaPlane {
  const LumaPlane(this.bytes, this.width, this.height, this.rowStride);

  final Uint8List bytes;
  final int width;
  final int height;
  final int rowStride;
}

/// Kết luận cho một ảnh chụp/ảnh thư viện (CN 36). Độ tin cậy là chính, độ nét là phụ.
enum PhotoVerdict {
  /// Đủ tin cậy, ảnh nét.
  ok,

  /// Đủ tin cậy nhưng ảnh hơi mờ: vẫn hiện kết quả, kèm cảnh báo.
  okBlurry,

  /// Mờ và không đủ tin cậy.
  tooBlurry,

  /// Nét nhưng không đủ tin cậy (hoặc không có nhãn nào).
  noResult;

  bool get hasResult => this == ok || this == okBlurry;
}

/// [sharpness] = null (không đo được) thì coi như ảnh nét.
PhotoVerdict judgePhoto(
  Candidate? best,
  double? sharpness, {
  double minConfidence = Tuning.minConfidence,
  double sharpThreshold = Tuning.sharpPhoto,
}) {
  final confident = best != null && best.confidence >= minConfidence;
  final blurry = sharpness != null && sharpness < sharpThreshold;
  if (confident) return blurry ? PhotoVerdict.okBlurry : PhotoVerdict.ok;
  return blurry ? PhotoVerdict.tooBlurry : PhotoVerdict.noResult;
}

/// CN 38: điểm chạm [tap] trên khung [box] đang hiện ảnh cỡ [image] kiểu BoxFit.cover (căn giữa)
/// → vùng vuông quanh điểm đó, tính bằng điểm ảnh của ảnh gốc, luôn nằm trong ảnh.
/// null nếu chạm ra ngoài phần ảnh.
ui.Rect? tapCropRect(
  ui.Offset tap,
  ui.Size box,
  ui.Size image, {
  double fraction = Tuning.tapCropFraction,
  double minPx = Tuning.tapCropMinPx,
}) {
  final at = coverToImage(tap, box, image);
  if (at == null) return null;
  final x = at.dx;
  final y = at.dy;
  final shortSide = math.min(image.width, image.height);
  final side = math.min(shortSide, math.max(shortSide * fraction, minPx));
  final left = (x - side / 2).clamp(0.0, image.width - side);
  final top = (y - side / 2).clamp(0.0, image.height - side);
  return ui.Rect.fromLTWH(left, top, side, side);
}

/// Điểm [tap] trên khung [box] đang hiện ảnh cỡ [image] kiểu BoxFit.cover (căn giữa)
/// → tọa độ trên ảnh gốc (cùng đơn vị với [image]). null nếu ra ngoài phần ảnh.
ui.Offset? coverToImage(ui.Offset tap, ui.Size box, ui.Size image) {
  if (box.isEmpty || image.isEmpty) return null;
  final scale = math.max(box.width / image.width, box.height / image.height);
  final dx = (box.width - image.width * scale) / 2;
  final dy = (box.height - image.height * scale) / 2;
  final x = (tap.dx - dx) / scale;
  final y = (tap.dy - dy) / scale;
  if (x < 0 || y < 0 || x > image.width || y > image.height) return null;
  return ui.Offset(x, y);
}

/// Ngược lại với [coverToImage]: vùng [norm] (tọa độ 0..1 của ảnh) → vị trí trên khung [box].
ui.Rect imageToCover(ui.Rect norm, ui.Size box, ui.Size image) {
  final scale = math.max(box.width / image.width, box.height / image.height);
  final dx = (box.width - image.width * scale) / 2;
  final dy = (box.height - image.height * scale) / 2;
  final w = image.width * scale;
  final h = image.height * scale;
  return ui.Rect.fromLTRB(
    dx + norm.left * w,
    dy + norm.top * h,
    dx + norm.right * w,
    dy + norm.bottom * h,
  );
}

/// Bản thật: giải mã bằng bộ giải mã ảnh của Flutter (giống khi hiện ảnh nên đúng chiều xoay).
class DeviceImageTools implements ImageToolsService {
  const DeviceImageTools();

  /// Giải mã ảnh, thu nhỏ cho cạnh dài không quá [maxSide] (giữ tỉ lệ).
  static Future<ui.Image> _decode(String path, int maxSide) async {
    final buffer = await ui.ImmutableBuffer.fromFilePath(path);
    final desc = await ui.ImageDescriptor.encoded(buffer);
    try {
      final longSide = math.max(desc.width, desc.height);
      final codec = longSide > maxSide
          ? await desc.instantiateCodec(
              targetWidth: math.max(
                1,
                (desc.width * maxSide / longSide).round(),
              ),
            )
          : await desc.instantiateCodec();
      try {
        return (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
    } finally {
      desc.dispose();
      buffer.dispose();
    }
  }

  @override
  Future<double?> sharpness(String path) async {
    try {
      final img = await _decode(path, Tuning.sharpnessSampleSize);
      try {
        final data = await img.toByteData();
        if (data == null) return null;
        final w = img.width;
        final h = img.height;
        final rgba = data.buffer.asUint8List();
        final gray = Uint8List(w * h);
        for (var i = 0, j = 0; i < gray.length; i++, j += 4) {
          gray[i] =
              (rgba[j] * 299 + rgba[j + 1] * 587 + rgba[j + 2] * 114) ~/ 1000;
        }
        return laplacianVariance(gray, w, h);
      } finally {
        img.dispose();
      }
    } on Object {
      return null;
    }
  }

  @override
  Future<ui.Size?> size(String path) async {
    try {
      final buffer = await ui.ImmutableBuffer.fromFilePath(path);
      final desc = await ui.ImageDescriptor.encoded(buffer);
      final w = desc.width;
      final h = desc.height;
      desc.dispose();
      buffer.dispose();
      // Ảnh camera có thể ghi chiều xoay trong EXIF: giải mã bản rất nhỏ để biết chiều thật.
      final small = await _decode(path, 32);
      final flipped = w != h && (small.width > small.height) != (w > h);
      small.dispose();
      return flipped
          ? ui.Size(h.toDouble(), w.toDouble())
          : ui.Size(w.toDouble(), h.toDouble());
    } on Object {
      return null;
    }
  }

  @override
  Future<bool> crop(String path, ui.Rect rect, String outPath) async =>
      (await cropAll(path, [rect], [outPath])).single;

  @override
  Future<List<bool>> cropAll(
    String path,
    List<ui.Rect> rects,
    List<String> outPaths,
  ) async {
    final ok = List.filled(rects.length, false);
    final ui.Image img;
    try {
      img = await _decode(path, Tuning.cropDecodeMaxPx);
    } on Object {
      return ok;
    }
    try {
      for (var i = 0; i < rects.length; i++) {
        ok[i] = await _cropOne(img, rects[i], outPaths[i]);
      }
    } finally {
      img.dispose();
    }
    return ok;
  }

  static Future<bool> _cropOne(
    ui.Image img,
    ui.Rect rect,
    String outPath,
  ) async {
    try {
      final src =
          ui.Rect.fromLTRB(
            rect.left * img.width,
            rect.top * img.height,
            rect.right * img.width,
            rect.bottom * img.height,
          ).intersect(
            ui.Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          );
      final w = src.width.round();
      final h = src.height.round();
      if (w < 1 || h < 1) return false;
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawImageRect(
        img,
        src,
        ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
        ui.Paint(),
      );
      final picture = recorder.endRecording();
      final out = await picture.toImage(w, h);
      picture.dispose();
      try {
        final png = await out.toByteData(format: ui.ImageByteFormat.png);
        if (png == null) return false;
        await File(outPath).writeAsBytes(png.buffer.asUint8List(), flush: true);
        return true;
      } finally {
        out.dispose();
      }
    } on Object {
      return false;
    }
  }
}
