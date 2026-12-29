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

  /// Ngưỡng của mô hình Lite4 (1000 nhãn ImageNet). Thấp hơn vì điểm chia cho nhiều nhãn gần
  /// nhau ("ballpoint" / "fountain pen") rồi mới cộng lại theo từ (xem mergeLabels).
  static const objectModelThreshold = 0.1;

  // Các số dưới đây đo trên 275 ảnh có sẵn trong app (máy ảo, 17/12/2026), xem
  // tool/offline_benchmark.dart và mục "Đo nhận diện offline" trong docs/kiem_thu_tren_may.md.

  /// Nhân điểm ML Kit gốc trước khi so với Lite4 (ML Kit gốc hay chắc quá mức).
  static const baseWeight = 0.7;

  /// Như trên, cho nhãn chung chung ("Toy", "Tableware"…, xem genericBaseLabels).
  static const baseGenericWeight = 0.5;

  /// Như trên, cho nhãn không có trong từ điển ("Food", "Metal"…).
  static const baseUnknownWeight = 0.5;

  /// Hai mô hình cùng ra một từ: cộng thêm tỉ lệ này của điểm thấp hơn.
  static const bothModelsBonus = 0.5;

  /// Nhãn chưa có trong từ điển: ưu tiên nhãn có trong từ điển nếu đạt ít nhất tỉ lệ này
  /// so với nhãn cao nhất. Giá trị tạm, cần chỉnh khi thử trên máy thật.
  static const preferDictionaryRatio = 0.8;

  /// CN 36: từ ngưỡng này trở lên coi là "đủ tin cậy" để hiện kết quả.
  /// Theo thang điểm mới của mergeLabels (trước 17/12/2026 là 0.55 theo thang cũ).
  static const minConfidence = 0.45;

  /// Đồ vật phải đạt ngưỡng này mới được ưu tiên hơn con người / cảnh vật.
  /// Đo trên điện thoại thật 15/12/2026 (16 ảnh mẫu): điện thoại đang cầm 76–91%,
  /// còn đồ vật đoán sai trong ảnh tay cầm viên thuốc ("Fruit") chỉ 59–63% (điểm thô).
  /// 0.49 = 0.7 của thang cũ × [baseWeight]. Chưa đo lại trên 16 ảnh đó.
  static const objectOverPeople = 0.49;

  /// Hai đồ vật trong cùng khung chênh nhau dưới mức này coi là "sát nhau" (xem pickForBox).
  /// 0.07 = 0.1 của thang cũ × [baseWeight].
  static const closeObjects = 0.07;

  // ---- Độ nét (phương sai Laplacian trên ảnh xám 0–255) ----

  /// CN 36: ảnh chụp / ảnh thư viện có độ nét dưới ngưỡng này coi là mờ.
  /// Giá trị tạm, cần chỉnh khi thử trên máy thật.
  static const sharpPhoto = 80.0;

  /// Ảnh có độ nét dưới ngưỡng này coi là "trơn" (bức tường, mặt bàn…, xem isBlankScene).
  /// 275 ảnh có sẵn trong app (đo 29/12/2026): ảnh cảnh vật trơn nhất là 59–62 (cát, sa mạc).
  /// Chưa đo ảnh tường thật trên điện thoại: giá trị tạm.
  static const flatPhoto = 40.0;

  /// Ảnh trơn mà ra cảnh vật thì phải chắc trên mức này mới tin. Người thử 28/12/2026 chụp
  /// mặt phẳng nâu, app ra "Bầu trời" 60% và 62%. ML Kit gốc tối đa 0.7 ([baseWeight]) nên
  /// offline sẽ bỏ kết quả này; Gemini chắc hơn 0.7 (trời xanh không mây) thì vẫn nhận.
  static const flatSceneConfidence = 0.7;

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

  // ---- Nhiều đồ vật trong một ảnh (CN 37) ----

  /// Số đồ vật tối đa lấy từ Object Detection (thư viện cũng trả tối đa 5).
  static const maxObjects = 5;

  /// Bỏ đồ vật có khung nhỏ hơn tỉ lệ này của diện tích ảnh.
  /// Giá trị tạm, cần chỉnh khi thử trên máy thật.
  static const minObjectArea = 0.02;

  /// Nới khung mỗi bên thêm tỉ lệ này (theo cạnh khung) trước khi cắt để gắn nhãn.
  /// Giá trị tạm, cần chỉnh khi thử trên máy thật.
  static const objectCropPadding = 0.1;

  /// Độ "nổi bật" = độ tin cậy × √(diện tích) × (1 − [centerWeight] × khoảng cách tới giữa ảnh).
  /// Giá trị tạm, cần chỉnh khi thử trên máy thật.
  static const centerWeight = 0.5;

  /// Chờ Object Detection tối đa chừng này; quá thì coi như không tìm được khung
  /// (ví dụ mô hình chưa tải xong). Giá trị tạm, cần chỉnh khi thử trên máy thật.
  static const detectTimeout = Duration(seconds: 3);

  /// Viền quanh đồ vật hiện rõ trong khoảng này...
  static const boxShowDuration = Duration(milliseconds: 1000);

  /// ...rồi mờ dần trong khoảng này.
  static const boxFadeDuration = Duration(milliseconds: 600);
}

/// In số liệu để chỉnh ngưỡng (docs/kiem_thu_tren_may.md, Giai đoạn 8b).
/// Nằm trong assert nên chỉ chạy ở bản debug, bản release không in gì.
void tuningLog(String Function() message) {
  assert(() {
    debugPrint(message());
    return true;
  }());
}
