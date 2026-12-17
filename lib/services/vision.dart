import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../data/repository.dart';
import 'cloud_vision.dart';
import 'files.dart';
import 'image_tools.dart';
import 'objects.dart';
import 'reminders.dart';
import 'speech.dart';
import 'translation.dart';

/// Lý do camera không mở được.
enum CameraFailureKind {
  /// Người dùng từ chối quyền CAMERA (kể cả "không hỏi lại").
  denied,

  /// Máy không có camera.
  unavailable,

  /// Lỗi khác.
  error,
}

class CameraFailure implements Exception {
  const CameraFailure(this.kind, [this.message]);

  final CameraFailureKind kind;
  final String? message;

  @override
  String toString() => 'CameraFailure($kind, $message)';
}

/// Một khung hình từ camera để quét liên tục (CN 6). [data] là dữ liệu gốc của plugin
/// (bản thật: `InputImage` của ML Kit), chỉ [ImageLabelerService] tương ứng mới đọc được.
class CameraFrame {
  const CameraFrame(this.data, {this.luma});

  final Object data;

  /// Kênh sáng để đo độ nét (CN 35); null = không có, coi như khung nét.
  final LumaPlane? luma;
}

/// Camera của máy. Bản thật: [DeviceCamera]; test dùng bản giả.
abstract interface class CameraService {
  /// Mở camera (xin quyền nếu cần). Ném [CameraFailure] khi không mở được.
  Future<void> start();

  /// Đóng camera, giải phóng tài nguyên. Gọi nhiều lần không sao.
  Future<void> stop();

  bool get isReady;

  /// Máy có hơn một camera (trước/sau).
  bool get canSwitch;

  /// Camera đang dùng có đèn flash.
  bool get hasFlash;

  bool get isFront;

  /// Đổi giữa camera trước và sau.
  Future<void> switchCamera();

  /// Bật/tắt đèn (dạng đèn pin, sáng liên tục khi ngắm).
  Future<void> setTorch(bool on);

  /// Mức phóng to nhỏ nhất / lớn nhất camera đang dùng cho phép (1 = không phóng).
  double get minZoom;
  double get maxZoom;

  /// Mức phóng to hiện tại.
  double get zoom;

  /// Phóng to / thu nhỏ; giá trị ngoài khoảng [minZoom, maxZoom] bị kẹp lại.
  Future<void> setZoom(double level);

  /// Chụp ảnh, trả về đường dẫn file tạm. Phải dừng [startFrames] trước khi chụp.
  Future<String> takePicture();

  /// Bắt đầu nhận khung hình xem trước (quét liên tục). Không làm gì nếu đang nhận.
  Future<void> startFrames(void Function(CameraFrame frame) onFrame);

  /// Dừng nhận khung hình. Gọi nhiều lần không sao.
  Future<void> stopFrames();

  bool get streaming;

  /// Khung xem trước, phủ kín chỗ được cấp.
  Widget buildPreview();
}

/// Nhận diện đồ vật trong ảnh, chạy trên máy. Trả về nhãn tiếng Anh kèm độ tin cậy.
abstract interface class ImageLabelerService {
  Future<List<Candidate>> label(String imagePath);

  /// Nhận diện một khung hình của camera (quét liên tục).
  Future<List<Candidate>> labelFrame(CameraFrame frame);

  Future<void> close();
}

/// Đọc chữ trong ảnh (CN 7), chạy trên máy. Chỉ đọc chữ cái Latin (Anh, Pháp, Đức, Tây Ban Nha…).
abstract interface class TextRecognizerService {
  /// Toàn bộ chữ đọc được, mỗi dòng một hàng. Chuỗi rỗng nếu không thấy chữ.
  Future<String> read(String imagePath);

  Future<void> close();
}

/// Chọn ảnh có sẵn trong thư viện. null nếu người dùng hủy.
abstract interface class GalleryService {
  Future<String?> pickImage();
}

/// Mở các trang cài đặt hệ thống.
abstract interface class SystemSettingsService {
  /// Trang "Thông tin ứng dụng" (để cấp lại quyền đã từ chối).
  Future<void> openAppSettings();

  /// Trang cài đặt giọng đọc (Text-to-Speech) để tải giọng ngôn ngữ còn thiếu.
  Future<void> openTtsSettings();

  /// Trang cài đặt thông báo của app (để bật lại thông báo đã bị chặn).
  Future<void> openNotificationSettings();

  /// Mở app email với nội dung soạn sẵn (người dùng tự bấm gửi); false nếu máy không có app email.
  Future<bool> composeEmail({
    required String to,
    required String subject,
    required String body,
  });
}

enum ShareOutcome {
  shared,

  /// Người dùng đóng bảng chia sẻ.
  dismissed,

  /// Hệ thống không cho biết người dùng chọn gì (Android cũ).
  unknown,
}

/// Chia sẻ file qua các app khác (Zalo, Gmail, Drive, Files…).
abstract interface class ShareService {
  Future<ShareOutcome> shareFile(
    String path, {
    required String mimeType,
    String? subject,
  });
}

/// Gom các dịch vụ phần cứng để thay bằng bản giả khi test.
class Services {
  const Services({
    required this.camera,
    required this.labeler,
    required this.gallery,
    required this.settings,
    required this.tts,
    required this.stt,
    required this.share,
    required this.tempDir,
    required this.reminders,
    required this.text,
    required this.translator,
    required this.files,
    this.images = const DeviceImageTools(),
    this.detector = const NoObjectDetector(),
    this.cloud,
  });

  final CameraService camera;
  final ImageLabelerService labeler;
  final GalleryService gallery;
  final SystemSettingsService settings;
  final TtsService tts;
  final SttService stt;
  final ShareService share;

  /// Thư mục tạm để ghi file xuất (cache của app).
  final Future<Directory> Function() tempDir;

  final ReminderService reminders;
  final TextRecognizerService text;
  final TranslatorService translator;
  final BackupFileService files;

  /// Đo độ nét, cắt ảnh (CN 36, 38).
  final ImageToolsService images;

  /// Tìm nhiều đồ vật trong ảnh (CN 37).
  final ObjectDetectorService detector;

  /// AI trực tuyến (Gemini); null = chưa cấu hình, chỉ nhận diện offline.
  final CloudLabelerService? cloud;
}

class ServicesScope extends InheritedWidget {
  const ServicesScope({
    super.key,
    required this.services,
    required super.child,
  });

  final Services services;

  static Services of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ServicesScope>()!.services;

  @override
  bool updateShouldNotify(ServicesScope old) => old.services != services;
}
