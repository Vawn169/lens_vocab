import 'package:lens_vocab/data/repository.dart';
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
  Widget buildPreview() => const ColoredBox(key: Key('fake-preview'), color: Colors.black);
}

/// ML Kit giả: trả lần lượt các kết quả trong [results] (lặp lại khi hết).
class FakeLabeler implements ImageLabelerService {
  FakeLabeler([List<List<Candidate>>? results])
    : results =
          results ??
          const [
            [Candidate('cup', 0.94), Candidate('book', 0.41), Candidate('plant', 0.33)],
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

  @override
  Future<void> openAppSettings() async => opens++;
}

Services fakeServices({FakeCamera? camera, FakeLabeler? labeler, FakeGallery? gallery, FakeSettings? settings}) =>
    Services(camera: camera ?? FakeCamera(), labeler: labeler ?? FakeLabeler(), gallery: gallery ?? FakeGallery(), settings: settings ?? FakeSettings());
