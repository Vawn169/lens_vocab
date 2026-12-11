import 'dart:io';

import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/services/reminders.dart';
import 'package:lens_vocab/services/speech.dart';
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
  }

  @override
  Future<void> setTorch(bool on) async => torch = on;

  @override
  Future<String> takePicture() async => '/fake/cam_${++shots}.jpg';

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

  @override
  Future<void> close() async {}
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

  @override
  Future<TtsOutcome> speak(String text, String lang) async {
    if (missing.contains(lang)) return TtsOutcome.missingVoice;
    spoken.add((text, lang));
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

  @override
  Future<void> scheduleDaily(TimeOfDay time) async => scheduled = time;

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
);
