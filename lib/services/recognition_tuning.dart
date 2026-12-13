import 'package:material_ui/material_ui.dart' show debugPrint;

/// Các ngưỡng nhận diện (Giai đoạn 8b: CN 35, 36, 38) đặt chung một chỗ.
///
/// TẤT CẢ ĐỀU LÀ GIÁ TRỊ TẠM, CẦN CHỈNH KHI THỬ TRÊN MÁY THẬT.
/// Cách thu số liệu để chỉnh: xem docs/kiem_thu_tren_may.md, mục Giai đoạn 8b.
abstract final class Tuning {
  // ---- Độ tin cậy (ML Kit) ----

  /// ML Kit bỏ các nhãn dưới ngưỡng này (trước 8b đặt thẳng trong MlKitLabeler).
  /// Giá trị tạm, cần chỉnh khi thử trên máy thật.
  static const labelerThreshold = 0.3;

  /// Nhãn chưa có trong từ điển: ưu tiên nhãn có trong từ điển nếu đạt ít nhất tỉ lệ này
  /// so với nhãn cao nhất. Giá trị tạm, cần chỉnh khi thử trên máy thật.
  static const preferDictionaryRatio = 0.8;

  /// CN 36: từ ngưỡng này trở lên coi là "đủ tin cậy" để hiện kết quả.
  /// Giá trị tạm, cần chỉnh khi thử trên máy thật.
  static const minConfidence = 0.55;

  // ---- Độ nét (phương sai Laplacian trên ảnh xám 0–255) ----

  /// CN 36: ảnh chụp / ảnh thư viện có độ nét dưới ngưỡng này coi là mờ.
  /// Giá trị tạm, cần chỉnh khi thử trên máy thật.
  static const sharpPhoto = 80.0;

  /// CN 35: khung hình quét liên tục có độ nét dưới ngưỡng này coi là mờ
  /// (khung hình nhỏ và nhiễu hơn ảnh chụp nên ngưỡng riêng).
  /// Giá trị tạm, cần chỉnh khi thử trên máy thật.
  static const sharpFrame = 50.0;

  /// Thu ảnh về cạnh dài khoảng chừng này (điểm ảnh) rồi mới đo độ nét, cho nhanh.
  /// Đổi giá trị này thì phải đo lại hai ngưỡng độ nét ở trên.
  /// Giá trị tạm, cần chỉnh khi thử trên máy thật.
  static const sharpnessSampleSize = 512;

  // ---- Quét liên tục: gộp nhiều khung hình (CN 35) ----

  /// Khoảng cách tối thiểu giữa hai khung hình được nhận diện.
  /// Giá trị tạm, cần chỉnh khi thử trên máy thật.
  static const liveFrameInterval = Duration(milliseconds: 250);

  /// Chỉ gộp các khung hình trong khoảng thời gian gần nhất này.
  /// Giá trị tạm, cần chỉnh khi thử trên máy thật.
  static const liveWindow = Duration(milliseconds: 900);

  /// Số khung hình tối thiểu (trong [liveWindow]) cùng ra một nhãn thì mới hiện nhãn đó;
  /// cũng là số khung "không thấy gì" liên tiếp để ẩn nhãn.
  /// Giá trị tạm, cần chỉnh khi thử trên máy thật.
  static const liveMinVotes = 2;

  // ---- Chạm vào ảnh để nhận diện vùng đó (CN 38) ----

  /// Cạnh vùng cắt quanh điểm chạm = tỉ lệ này × cạnh ngắn của ảnh.
  /// Giá trị tạm, cần chỉnh khi thử trên máy thật.
  static const tapCropFraction = 0.35;

  /// Cạnh vùng cắt không nhỏ hơn số điểm ảnh này (tính trên ảnh gốc).
  /// Giá trị tạm, cần chỉnh khi thử trên máy thật.
  static const tapCropMinPx = 160.0;

  /// Khi cắt, giải mã ảnh gốc ở cạnh dài tối đa chừng này để đỡ tốn RAM.
  /// Giá trị tạm, cần chỉnh khi thử trên máy thật.
  static const cropDecodeMaxPx = 1600;
}

/// In số liệu để chỉnh ngưỡng (docs/kiem_thu_tren_may.md, Giai đoạn 8b).
/// Nằm trong assert nên chỉ chạy ở bản debug, bản release không in gì.
void tuningLog(String Function() message) {
  assert(() {
    debugPrint(message());
    return true;
  }());
}
