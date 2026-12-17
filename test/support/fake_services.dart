import 'dart:async';
import 'dart:io';

import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/services/files.dart';
import 'package:lens_vocab/services/image_tools.dart';
import 'package:lens_vocab/services/objects.dart';
import 'package:lens_vocab/services/reminders.dart';
import 'package:lens_vocab/services/speech.dart';
import 'package:lens_vocab/services/translation.dart';
import 'package:lens_vocab/services/cloud_vision.dart';
import 'package:lens_vocab/services/vision.dart';
import 'package:material_ui/material_ui.dart';

/// Camera giả: không có phần cứng, chụp trả về đường dẫn giả.
class FakeCamera implements CameraService {
  FakeCamera({this.failure, this.cameras = 2});

  /// Lỗi ném ra khi start (vd. bị từ chối quyền). Đổi thành null để "cấp quyền".
  CameraFailure? failure;
  final int cameras;
  bool _ready = false;
  bool front = false;
  bool torch = false;
  int starts = 0;
  int stops = 0;
  int shots = 0;

  @override
  Future<void> start() async {
    starts++;
    if (failure != null) throw failure!;
    _ready = true;
  }

  @override
  Future<void> stop() async {
    if (_ready) stops++;
    _ready = false;
    torch = false;
    zoomLevel = 1;
  }

  @override
  bool get isReady => _ready;

  @override
  bool get canSwitch => cameras > 1;

  @override
  bool get hasFlash => _ready && !front;

  @override
  bool get isFront => front;

  @override
  Future<void> switchCamera() async {
    front = !front;
    torch = false;
    zoomLevel = 1;
  }

  @override
  Future<void> setTorch(bool on) async => torch = on;

  /// Mức phóng tối đa của camera giả (1 = camera không phóng được).
  double maxZoomLevel = 8;
  double zoomLevel = 1;

  @override
  double get minZoom => 1;

  @override
  double get maxZoom => maxZoomLevel;

  @override
  double get zoom => zoomLevel;

  @override
  Future<void> setZoom(double level) async =>
      zoomLevel = level.clamp(minZoom, maxZoom);

  @override
  Future<String> takePicture() async {
    if (streaming) {
      throw StateError('Phải dừng luồng khung hình trước khi chụp');
    }
    return '/fake/cam_${++shots}.jpg';
  }

  void Function(CameraFrame frame)? _onFrame;
  int frameStarts = 0;
  int frameStops = 0;

  @override
  bool get streaming => _onFrame != null;

  @override
  Future<void> startFrames(void Function(CameraFrame frame) onFrame) async {
    if (_onFrame != null) return;
    frameStarts++;
    _onFrame = onFrame;
  }

  @override
  Future<void> stopFrames() async {
    if (_onFrame == null) return;
    frameStops++;
    _onFrame = null;
  }

  /// Giả lập camera gửi một khung hình (không làm gì nếu chưa bật quét liên tục).
  void emitFrame([Object data = 'frame', LumaPlane? luma]) =>
      _onFrame?.call(CameraFrame(data, luma: luma));

  @override
  Widget buildPreview() =>
      const ColoredBox(key: Key('fake-preview'), color: Colors.black);
}

/// ML Kit giả: trả lần lượt các kết quả trong [results] (lặp lại khi hết).
class FakeLabeler implements ImageLabelerService {
  FakeLabeler([List<List<Candidate>>? results])
    : results =
          results ??
          const [
            [
              Candidate('cup', 0.94),
              Candidate('book', 0.41),
              Candidate('plant', 0.33),
            ],
            [Candidate('apple', 0.87), Candidate('plant', 0.3)],
          ];

  final List<List<Candidate>> results;
  final paths = <String>[];

  @override
  Future<List<Candidate>> label(String imagePath) async {
    paths.add(imagePath);
    return results[(paths.length - 1) % results.length];
  }

  /// Kết quả cho quét liên tục (lặp lại kết quả cuối khi hết).
  List<List<Candidate>> frameResults = const [
    [Candidate('cup', 0.81)],
  ];
  int frames = 0;

  @override
  Future<List<Candidate>> labelFrame(CameraFrame frame) async {
    frames++;
    return frameResults[(frames - 1).clamp(0, frameResults.length - 1)];
  }

  @override
  Future<void> close() async {}
}

/// Đọc chữ giả: trả về [text] cho mọi ảnh.
class FakeTextReader implements TextRecognizerService {
  FakeTextReader([
    this.text = 'FRESH MILK\nApple juice 1L\nKeep in a cool place',
  ]);

  String text;
  final paths = <String>[];

  @override
  Future<String> read(String imagePath) async {
    paths.add(imagePath);
    return text;
  }

  @override
  Future<void> close() async {}
}

/// Dịch giả: [downloaded] là các gói đã có. Tải xong khi [downloadGate] (nếu có) hoàn tất.
class FakeTranslator implements TranslatorService {
  FakeTranslator({Set<String>? downloaded, this.downloadOk = true})
    : downloaded = downloaded ?? {};

  final Set<String> downloaded;
  bool downloadOk;
  Completer<void>? downloadGate;
  final downloads = <(String, bool)>[];
  final deletes = <String>[];
  final translations = <(String, String, String)>[];

  @override
  Future<bool> isDownloaded(String lang) async => downloaded.contains(lang);

  @override
  Future<bool> download(String lang, {required bool wifiOnly}) async {
    downloads.add((lang, wifiOnly));
    await downloadGate?.future;
    if (downloadOk) downloaded.add(lang);
    return downloadOk;
  }

  @override
  Future<bool> delete(String lang) async {
    deletes.add(lang);
    return downloaded.remove(lang);
  }

  @override
  Future<String> translate(
    String text, {
    required String from,
    required String to,
  }) async {
    for (final c in requiredModels(from, to)) {
      if (!downloaded.contains(c)) {
        throw StateError(
          'Gói $c chưa tải: plugin thật sẽ tự tải, app không được gọi',
        );
      }
    }
    translations.add((text, from, to));
    return '[$from→$to] $text';
  }
}

class FakeGallery implements GalleryService {
  FakeGallery([this.path = '/fake/gallery.jpg']);

  String? path;
  int opens = 0;

  @override
  Future<String?> pickImage() async {
    opens++;
    return path;
  }
}

class FakeSettings implements SystemSettingsService {
  int opens = 0;
  int ttsOpens = 0;
  int notifOpens = 0;

  /// Email đã soạn: (người nhận, nội dung). [hasEmailApp] = false: máy không có app email.
  final emails = <(String, String)>[];
  bool hasEmailApp = true;

  @override
  Future<bool> composeEmail({
    required String to,
    required String subject,
    required String body,
  }) async {
    if (hasEmailApp) emails.add((to, body));
    return hasEmailApp;
  }

  @override
  Future<void> openNotificationSettings() async => notifOpens++;

  @override
  Future<void> openAppSettings() async => opens++;

  @override
  Future<void> openTtsSettings() async => ttsOpens++;
}

/// TTS giả: ghi lại các câu đã đọc. Ngôn ngữ trong [missing] coi như máy chưa có giọng.
class FakeTts implements TtsService {
  FakeTts({this.missing = const {}, this.outcome = TtsOutcome.ok});

  Set<String> missing;
  TtsOutcome outcome;
  final spoken = <(String, String)>[];
  int stops = 0;

  /// Thời gian giả của một lần đọc khi gọi với wait = true.
  Duration speakTime = const Duration(milliseconds: 500);

  @override
  Future<TtsOutcome> speak(
    String text,
    String lang, {
    bool wait = false,
  }) async {
    if (missing.contains(lang)) return TtsOutcome.missingVoice;
    spoken.add((text, lang));
    if (wait) await Future<void>.delayed(speakTime);
    return outcome;
  }

  @override
  Future<void> stop() async => stops++;
}

/// Nhận giọng nói giả: [initFailure] mô phỏng từ chối quyền; mỗi lần [listen] lấy một kết quả
/// trong [results] (lặp lại kết quả cuối khi hết).
class FakeStt implements SttService {
  FakeStt({this.initFailure, List<SttResult>? results})
    : results =
          results ??
          [
            const SttResult(['cup']),
          ];

  SttFailure? initFailure;
  final List<SttResult> results;
  final calls = <(String, bool)>[];

  @override
  Future<SttFailure?> init() async => initFailure;

  @override
  Future<SttResult> listen(String lang, {bool onDevice = true}) async {
    calls.add((lang, onDevice));
    return results[(calls.length - 1).clamp(0, results.length - 1)];
  }

  @override
  Future<void> stop() async {}
}

/// Chia sẻ giả: đọc nội dung file ngay lúc chia sẻ (sau đó app sẽ xóa file tạm).
class FakeShare implements ShareService {
  FakeShare({this.outcome = ShareOutcome.shared, this.error});

  ShareOutcome outcome;
  Object? error;
  final paths = <String>[];
  final contents = <List<int>>[];
  final mimeTypes = <String>[];

  @override
  Future<ShareOutcome> shareFile(
    String path, {
    required String mimeType,
    String? subject,
  }) async {
    paths.add(path);
    mimeTypes.add(mimeType);
    contents.add(File(path).readAsBytesSync());
    if (error != null) throw error!;
    return outcome;
  }
}

/// Nhắc học giả: [granted] = người dùng có cho phép thông báo không.
class FakeReminders implements ReminderService {
  FakeReminders({this.granted = true});

  bool granted;
  int requests = 0;
  int cancels = 0;

  /// Giờ đang hẹn (null = không hẹn).
  TimeOfDay? scheduled;

  @override
  Future<bool> requestPermission() async {
    requests++;
    return granted;
  }

  /// Nội dung từng ngày đã hẹn.
  List<String> bodies = [];

  @override
  Future<void> scheduleDaily(
    TimeOfDay time, {
    List<String> bodies = const [],
  }) async {
    scheduled = time;
    this.bodies = bodies;
  }

  @override
  Future<void> cancel() async {
    cancels++;
    scheduled = null;
  }
}

Services fakeServices({
  FakeCamera? camera,
  FakeLabeler? labeler,
  FakeGallery? gallery,
  FakeSettings? settings,
  FakeTts? tts,
  FakeStt? stt,
  FakeShare? share,
  Directory? tempDir,
  FakeReminders? reminders,
  FakeTextReader? text,
  FakeTranslator? translator,
  FakeBackupFiles? files,
  FakeImageTools? images,
  ObjectDetectorService? detector,
  CloudLabelerService? cloud,
}) => Services(
  camera: camera ?? FakeCamera(),
  labeler: labeler ?? FakeLabeler(),
  gallery: gallery ?? FakeGallery(),
  settings: settings ?? FakeSettings(),
  tts: tts ?? FakeTts(),
  stt: stt ?? FakeStt(),
  share: share ?? FakeShare(),
  tempDir: () async => tempDir ?? Directory.systemTemp,
  reminders: reminders ?? FakeReminders(),
  text: text ?? FakeTextReader(),
  translator: translator ?? FakeTranslator(),
  files: files ?? FakeBackupFiles(),
  images: images ?? FakeImageTools(),
  detector: detector ?? FakeObjectDetector(),
  cloud: cloud,
);

/// Object Detection giả: trả [boxes] (điểm ảnh); [error] khác null thì ném lỗi
/// (giả lập mô hình chưa tải về); [hang] = không bao giờ trả lời.
class FakeObjectDetector implements ObjectDetectorService {
  FakeObjectDetector([this.boxes = const []]);

  List<Rect> boxes;
  Object? error;
  bool hang = false;
  int calls = 0;

  @override
  Future<List<Rect>> detect(String imagePath) {
    calls++;
    if (hang) return Completer<List<Rect>>().future;
    if (error != null) return Future.error(error!);
    return Future.value(boxes);
  }

  @override
  Future<void> close() async {}
}

/// Đo độ nét / cắt ảnh giả: không đọc file thật.
class FakeImageTools implements ImageToolsService {
  FakeImageTools({this.sharp = 1000, this.imageSize = const Size(400, 300)});

  /// Độ nét trả về cho mọi ảnh (null = không đo được).
  double? sharp;
  Size? imageSize;
  bool cropOk = true;
  final crops = <Rect>[];
  final cropPaths = <String>[];

  @override
  Future<double?> sharpness(String path) async => sharp;

  @override
  Future<Size?> size(String path) async => imageSize;

  @override
  Future<bool> crop(String path, Rect rect, String outPath) async {
    crops.add(rect);
    cropPaths.add(outPath);
    return cropOk;
  }

  @override
  Future<List<bool>> cropAll(
    String path,
    List<Rect> rects,
    List<String> outPaths,
  ) async => [
    for (var i = 0; i < rects.length; i++)
      await crop(path, rects[i], outPaths[i]),
  ];
}

/// Trình chọn file giả: trả về [path] (null = người dùng hủy).
class FakeBackupFiles implements BackupFileService {
  FakeBackupFiles([this.path]);

  String? path;
  int picks = 0;

  @override
  Future<String?> pickBackupFile() async {
    picks++;
    return path;
  }
}
