import 'dart:io';

import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:google_mlkit_object_detection/google_mlkit_object_detection.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:google_mlkit_translation/google_mlkit_translation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:timezone/timezone.dart' as tz;

import '../data/dictionary.dart';
import '../data/repository.dart';
import 'cloud_vision.dart';
import 'files.dart';
import 'image_tools.dart';
import 'imagenet_map.dart';
import 'objects.dart';
import 'recognition_tuning.dart';
import 'reminders.dart';
import 'speech.dart';
import 'translation.dart';
import 'vision.dart';

/// Camera thật qua gói `camera` (CameraX trên Android).
class DeviceCamera implements CameraService {
  List<CameraDescription>? _cameras;
  CameraController? _controller;
  CameraLensDirection _direction = CameraLensDirection.back;

  CameraDescription? get _current {
    final cams = _cameras ?? const [];
    for (final c in cams) {
      if (c.lensDirection == _direction) return c;
    }
    return cams.isEmpty ? null : cams.first;
  }

  @override
  bool get isReady => _controller?.value.isInitialized ?? false;

  @override
  bool get canSwitch {
    final dirs = {
      for (final c in _cameras ?? const <CameraDescription>[]) c.lensDirection,
    };
    return dirs.contains(CameraLensDirection.back) &&
        dirs.contains(CameraLensDirection.front);
  }

  @override
  bool get isFront => _current?.lensDirection == CameraLensDirection.front;

  // Camera sau thường có flash, camera trước thường không.
  @override
  bool get hasFlash => isReady && !isFront;

  @override
  Future<void> start() async {
    if (isReady) return;
    try {
      _cameras ??= await availableCameras();
    } on CameraException catch (e) {
      throw CameraFailure(CameraFailureKind.error, e.description);
    }
    final desc = _current;
    if (desc == null) throw const CameraFailure(CameraFailureKind.unavailable);
    final c = CameraController(
      desc,
      ResolutionPreset.high,
      enableAudio: false,
      // NV21: định dạng khung hình ML Kit đọc được trên Android (quét liên tục).
      imageFormatGroup: Platform.isAndroid
          ? ImageFormatGroup.nv21
          : ImageFormatGroup.bgra8888,
    );
    try {
      await c.initialize();
      await c.setFlashMode(FlashMode.off);
    } on CameraException catch (e) {
      await c.dispose();
      throw CameraFailure(_kindOf(e.code), e.description);
    }
    _controller = c;
    _zoom = 1;
    try {
      _minZoom = await c.getMinZoomLevel();
      // Phóng số quá 8 lần thì ảnh vỡ, nhận diện kém nên giới hạn lại.
      _maxZoom = (await c.getMaxZoomLevel()).clamp(_minZoom, maxZoomCap);
      _zoom = 1.0.clamp(_minZoom, _maxZoom);
    } on CameraException {
      _minZoom = _maxZoom = _zoom = 1;
    }
  }

  /// Mức phóng to tối đa app cho dùng.
  static const maxZoomCap = 8.0;

  double _minZoom = 1;
  double _maxZoom = 1;
  double _zoom = 1;

  @override
  double get minZoom => _minZoom;

  @override
  double get maxZoom => _maxZoom;

  @override
  double get zoom => _zoom;

  @override
  Future<void> setZoom(double level) async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final v = level.clamp(_minZoom, _maxZoom);
    _zoom = v;
    try {
      await c.setZoomLevel(v);
    } on CameraException catch (e) {
      debugPrint('Không phóng to được: ${e.description}');
    }
  }

  static CameraFailureKind _kindOf(String code) => switch (code) {
    'CameraAccessDenied' ||
    'CameraAccessDeniedWithoutPrompt' ||
    'CameraAccessRestricted' => CameraFailureKind.denied,
    _ => CameraFailureKind.error,
  };

  @override
  Future<void> stop() async {
    final c = _controller;
    _controller = null;
    await c?.dispose();
  }

  @override
  bool get streaming => _controller?.value.isStreamingImages ?? false;

  @override
  Future<void> startFrames(void Function(CameraFrame frame) onFrame) async {
    final c = _controller;
    if (c == null || c.value.isStreamingImages) return;
    try {
      await c.startImageStream((img) {
        final input = _toInputImage(img, c);
        if (input == null) return;
        // NV21: width×height byte đầu tiên (mỗi dòng bytesPerRow byte) là kênh sáng Y.
        final plane = img.planes.first;
        onFrame(
          CameraFrame(
            input,
            luma: LumaPlane(
              plane.bytes,
              img.width,
              img.height,
              plane.bytesPerRow,
            ),
          ),
        );
      });
    } on CameraException catch (e) {
      throw CameraFailure(CameraFailureKind.error, e.description);
    }
  }

  @override
  Future<void> stopFrames() async {
    final c = _controller;
    if (c == null || !c.value.isStreamingImages) return;
    try {
      await c.stopImageStream();
    } on CameraException catch (e) {
      debugPrint('Không dừng được luồng khung hình: ${e.description}');
    }
  }

  static const _deviceRotation = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  /// Đổi khung hình NV21 của camera sang InputImage (theo ví dụ của google_mlkit_commons).
  static InputImage? _toInputImage(CameraImage img, CameraController c) {
    final sensor = c.description.sensorOrientation;
    final device = _deviceRotation[c.value.deviceOrientation] ?? 0;
    final deg = c.description.lensDirection == CameraLensDirection.front
        ? (sensor + device) % 360
        : (sensor - device + 360) % 360;
    final rotation = InputImageRotationValue.fromRawValue(deg);
    final format = InputImageFormatValue.fromRawValue(img.format.raw as int);
    if (rotation == null ||
        format != InputImageFormat.nv21 ||
        img.planes.length != 1) {
      return null;
    }
    final plane = img.planes.first;
    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(img.width.toDouble(), img.height.toDouble()),
        rotation: rotation,
        format: format!,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  @override
  Future<void> switchCamera() async {
    if (!canSwitch) return;
    _direction = isFront ? CameraLensDirection.back : CameraLensDirection.front;
    await stop();
    await start();
  }

  @override
  Future<void> setTorch(bool on) async {
    final c = _controller;
    if (c == null || !hasFlash) return;
    await c.setFlashMode(on ? FlashMode.torch : FlashMode.off);
  }

  @override
  Future<String> takePicture() async {
    final c = _controller;
    if (c == null) {
      throw const CameraFailure(
        CameraFailureKind.error,
        'Camera chưa sẵn sàng',
      );
    }
    try {
      return (await c.takePicture()).path;
    } on CameraException catch (e) {
      throw CameraFailure(CameraFailureKind.error, e.description);
    }
  }

  @override
  Widget buildPreview() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) {
      return const ColoredBox(color: Colors.black);
    }
    final size = c.value.previewSize;
    // previewSize tính theo chiều ngang của cảm biến; xoay lại cho màn hình dọc rồi phủ kín.
    return ClipRect(
      child: OverflowBox(
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: size?.height ?? 1080,
            height: size?.width ?? 1920,
            child: CameraPreview(c),
          ),
        ),
      ),
    );
  }
}

/// Nhận diện bằng ML Kit Image Labeling, chạy offline, gồm hai mô hình:
/// - mô hình gốc của ML Kit (432 nhãn: người, cảnh vật, đồ vật chung);
/// - EfficientNet-Lite4 (assets/ml, 1000 nhãn ImageNet, Apache 2.0) cho đồ vật ML Kit gốc
///   không có (bút, chai, laptop…), đổi sang khóa từ điển bằng [mergeLabels].
/// Lite4 lỗi (không chép/mở được mô hình) thì chỉ dùng mô hình gốc như trước.
class MlKitLabeler implements ImageLabelerService {
  MlKitLabeler({
    required this.dict,
    double threshold = Tuning.labelerThreshold,
    this.objectModel = objectModelAsset,
  }) : _labeler = ImageLabeler(
         options: ImageLabelerOptions(confidenceThreshold: threshold),
       );

  static const objectModelAsset = 'assets/ml/efficientnet_lite4.tflite';

  /// Từ điển, để hạ điểm nhãn không có bản dịch khi gộp (xem [mergeLabels]).
  final Dictionary dict;

  /// Đường dẫn asset của mô hình đồ vật; null = không dùng (chỉ mô hình gốc).
  final String? objectModel;

  final ImageLabeler _labeler;
  Future<ImageLabeler?>? _objects;

  Future<ImageLabeler?> _objectLabeler() => _objects ??= _openObjects();

  Future<ImageLabeler?> _openObjects() async {
    final asset = objectModel;
    if (asset == null) return null;
    try {
      // ML Kit cần đường dẫn file thật: chép asset ra thư mục app (chỉ lần đầu / khi đổi).
      final data = await rootBundle.load(asset);
      final dir = await getApplicationSupportDirectory();
      final file = File('${dir.path}/${asset.split('/').last}');
      if (!file.existsSync() || file.lengthSync() != data.lengthInBytes) {
        await file.writeAsBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          flush: true,
        );
      }
      return ImageLabeler(
        options: LocalLabelerOptions(
          modelPath: file.path,
          confidenceThreshold: Tuning.objectModelThreshold,
          maxCount: 10,
        ),
      );
    } on Object catch (e) {
      debugPrint('Không mở được mô hình đồ vật: $e');
      return null;
    }
  }

  Future<List<Candidate>> _run(InputImage input) async {
    final base = [
      for (final l in await _labeler.processImage(input))
        Candidate(l.label, l.confidence),
    ];
    final objects = await _objectLabeler();
    if (objects == null) return mergeLabels(base, const [], dict);
    try {
      final extra = [
        for (final l in await objects.processImage(input))
          Candidate(l.label, l.confidence),
      ];
      return mergeLabels(base, extra, dict);
    } on Object catch (e) {
      debugPrint('Mô hình đồ vật lỗi: $e');
      return mergeLabels(base, const [], dict);
    }
  }

  @override
  Future<List<Candidate>> label(String imagePath) =>
      _run(InputImage.fromFilePath(imagePath));

  @override
  Future<List<Candidate>> labelFrame(CameraFrame frame) =>
      _run(frame.data as InputImage);

  @override
  Future<void> close() async {
    await _labeler.close();
    await (await _objects)?.close();
  }
}

/// CN 37: tìm vị trí nhiều đồ vật bằng ML Kit Object Detection (mô hình cơ bản, xử lý trên máy).
/// Theo tài liệu Google, mô hình có thể phải tải qua Google Play services; chưa có thì
/// [detect] ném lỗi và app chạy như cũ (xem [findObjects]).
class MlKitObjectDetector implements ObjectDetectorService {
  ObjectDetector? _detector;

  @override
  Future<List<Rect>> detect(String imagePath) async {
    final d = _detector ??= ObjectDetector(
      options: ObjectDetectorOptions(
        mode: DetectionMode.single,
        classifyObjects: false,
        multipleObjects: true,
      ),
    );
    final objects = await d.processImage(InputImage.fromFilePath(imagePath));
    return [for (final o in objects) o.boundingBox];
  }

  @override
  Future<void> close() async => _detector?.close();
}

/// Chọn ảnh bằng image_picker (Android 13+ dùng Photo Picker, không cần quyền đọc bộ nhớ).
class DeviceGallery implements GalleryService {
  final _picker = ImagePicker();

  @override
  Future<String?> pickImage() async {
    final f = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 88,
    );
    return f?.path;
  }
}

/// Mở trang "Thông tin ứng dụng" qua kênh tự viết trong MainActivity.kt (không cần thêm thư viện).
class DeviceSettings implements SystemSettingsService {
  static const _channel = MethodChannel('lens_vocab/system');

  @override
  Future<void> openAppSettings() async {
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod<void>('openAppSettings');
  }

  @override
  Future<void> openTtsSettings() async {
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod<void>('openTtsSettings');
  }

  @override
  Future<void> openNotificationSettings() async {
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod<void>('openNotificationSettings');
  }

  @override
  Future<bool> composeEmail({
    required String to,
    required String subject,
    required String body,
  }) async {
    if (!Platform.isAndroid) return false;
    return await _channel.invokeMethod<bool>('composeEmail', {
          'to': to,
          'subject': subject,
          'body': body,
        }) ??
        false;
  }
}

/// Phát âm bằng engine TTS của máy (thường là Google Text-to-Speech), chạy offline nếu đã tải giọng.
class DeviceTts implements TtsService {
  final _tts = FlutterTts();
  bool _configured = false;

  bool? _waiting;

  @override
  Future<TtsOutcome> speak(
    String text,
    String lang, {
    bool wait = false,
  }) async {
    final locale = speechLocale(lang);
    try {
      if (!_configured) {
        await _tts.setSpeechRate(0.45);
        _configured = true;
      }
      if (_waiting != wait) {
        await _tts.awaitSpeakCompletion(wait);
        _waiting = wait;
      }
      await _tts.stop();
      if (await _tts.isLanguageAvailable(locale) != true) {
        return TtsOutcome.missingVoice;
      }
      // Android: ngôn ngữ được "hỗ trợ" nhưng dữ liệu giọng có thể chưa tải về máy.
      if (Platform.isAndroid &&
          await _tts.isLanguageInstalled(locale) == false) {
        return TtsOutcome.missingVoice;
      }
      if (await _tts.setLanguage(locale) != 1) return TtsOutcome.missingVoice;
      return await _tts.speak(text) == 1 ? TtsOutcome.ok : TtsOutcome.error;
    } on PlatformException {
      return TtsOutcome.error;
    }
  }

  @override
  Future<void> stop() async {
    await _tts.stop();
  }
}

/// Nhận giọng nói qua dịch vụ của Android. onDevice = true: dùng bộ nhận diện trên máy
/// (Android 13+ khi có) hoặc yêu cầu ưu tiên offline, âm thanh không gửi đi.
class DeviceStt implements SttService {
  final _stt = SpeechToText();
  Completer<SttResult>? _pending;
  List<String> _heard = const [];
  bool _onDevice = true;

  @override
  Future<SttFailure?> init() async {
    try {
      if (await _stt.initialize(onError: _onError, onStatus: _onStatus)) {
        return null;
      }
      return await _stt.hasPermission
          ? SttFailure.unavailable
          : SttFailure.denied;
    } on PlatformException catch (e) {
      debugPrint('STT init: $e');
      return SttFailure.error;
    }
  }

  @override
  Future<SttResult> listen(String lang, {bool onDevice = true}) async {
    if (_pending != null || _stt.isListening) {
      return const SttResult.fail(SttFailure.busy);
    }
    final done = _pending = Completer<SttResult>();
    _heard = const [];
    _onDevice = onDevice;
    try {
      await _stt.listen(
        onResult: (r) {
          _heard = [
            for (final a in r.alternates)
              if (a.recognizedWords.trim().isNotEmpty) a.recognizedWords,
          ];
          if (r.finalResult) {
            _finish(
              _heard.isEmpty
                  ? const SttResult.fail(SttFailure.noMatch)
                  : SttResult(_heard),
            );
          }
        },
        listenOptions: SpeechListenOptions(
          localeId: speechLocale(lang),
          onDevice: onDevice,
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.confirmation,
          listenFor: const Duration(seconds: 8),
          pauseFor: const Duration(seconds: 3),
        ),
      );
    } on Object catch (e) {
      debugPrint('STT listen: $e');
      _finish(const SttResult.fail(SttFailure.error));
    }
    return done.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () {
        _stt.cancel();
        _pending = null;
        return _heard.isEmpty
            ? const SttResult.fail(SttFailure.noMatch)
            : SttResult(_heard);
      },
    );
  }

  void _finish(SttResult r) {
    final p = _pending;
    _pending = null;
    if (p != null && !p.isCompleted) p.complete(r);
  }

  void _onStatus(String status) {
    // "done": phiên nghe kết thúc. Chờ chút để kết quả cuối (nếu có) tới trước.
    if (status == SpeechToText.doneStatus) {
      Future<void>.delayed(const Duration(milliseconds: 400), () {
        _finish(
          _heard.isEmpty
              ? const SttResult.fail(SttFailure.noMatch)
              : SttResult(_heard),
        );
      });
    }
  }

  void _onError(SpeechRecognitionError e) {
    debugPrint('STT lỗi: ${e.errorMsg}');
    _finish(SttResult.fail(sttFailureOf(e.errorMsg, onDevice: _onDevice)));
  }

  @override
  Future<void> stop() async {
    await _stt.cancel();
    _finish(const SttResult.fail(SttFailure.noMatch));
  }
}

/// Mã lỗi của speech_to_text (Android) → [SttFailure].
SttFailure sttFailureOf(String code, {required bool onDevice}) =>
    switch (code) {
      'error_permission' => SttFailure.denied,
      'error_no_match' || 'error_speech_timeout' => SttFailure.noMatch,
      'error_busy' || 'error_too_many_requests' => SttFailure.busy,
      'error_language_unavailable' || 'error_language_not_supported' =>
        onDevice ? SttFailure.offlineUnavailable : SttFailure.unavailable,
      'error_network' ||
      'error_network_timeout' ||
      'error_server' ||
      'error_server_disconnected' =>
        onDevice ? SttFailure.offlineUnavailable : SttFailure.network,
      _ => SttFailure.error,
    };

Services deviceServices({
  required Dictionary dict,
  CloudLabelerService? cloud,
}) => Services(
  camera: DeviceCamera(),
  labeler: MlKitLabeler(dict: dict),
  gallery: DeviceGallery(),
  settings: DeviceSettings(),
  tts: DeviceTts(),
  stt: DeviceStt(),
  share: DeviceShare(),
  tempDir: getTemporaryDirectory,
  reminders: DeviceReminders(),
  text: MlKitTextReader(),
  translator: MlKitTranslator(),
  files: DeviceBackupFiles(),
  images: const DeviceImageTools(),
  detector: MlKitObjectDetector(),
  cloud: cloud,
);

/// Mở trình chọn file của Android (ACTION_OPEN_DOCUMENT) qua kênh tự viết trong MainActivity.kt.
/// Android chép file đã chọn vào thư mục tạm của app rồi trả về đường dẫn.
class DeviceBackupFiles implements BackupFileService {
  static const _channel = MethodChannel('lens_vocab/files');

  @override
  Future<String?> pickBackupFile() async {
    if (!Platform.isAndroid) return null;
    return _channel.invokeMethod<String>('pickBackupFile');
  }
}

/// Đọc chữ Latin bằng ML Kit Text Recognition (mô hình có sẵn trong app, chạy offline).
class MlKitTextReader implements TextRecognizerService {
  final _recognizer = TextRecognizer();

  @override
  Future<String> read(String imagePath) async {
    final r = await _recognizer.processImage(
      InputImage.fromFilePath(imagePath),
    );
    return [
      for (final b in r.blocks)
        for (final l in b.lines) l.text,
    ].join('\n');
  }

  @override
  Future<void> close() => _recognizer.close();
}

/// Dịch trên máy bằng ML Kit Translation. Gói ngôn ngữ (~30 MB) chỉ tải khi gọi [download].
class MlKitTranslator implements TranslatorService {
  final _models = OnDeviceTranslatorModelManager();

  static TranslateLanguage _lang(String code) => switch (code) {
    'vi' => TranslateLanguage.vietnamese,
    'en' => TranslateLanguage.english,
    'ja' => TranslateLanguage.japanese,
    'ko' => TranslateLanguage.korean,
    'zh' => TranslateLanguage.chinese,
    'fr' => TranslateLanguage.french,
    'de' => TranslateLanguage.german,
    'es' => TranslateLanguage.spanish,
    _ => throw ArgumentError.value(code, 'code', 'Ngôn ngữ chưa hỗ trợ dịch'),
  };

  @override
  Future<bool> isDownloaded(String lang) =>
      _models.isModelDownloaded(_lang(lang).bcpCode);

  @override
  Future<bool> download(String lang, {required bool wifiOnly}) =>
      _models.downloadModel(_lang(lang).bcpCode, isWifiRequired: wifiOnly);

  @override
  Future<bool> delete(String lang) => _models.deleteModel(_lang(lang).bcpCode);

  @override
  Future<String> translate(
    String text, {
    required String from,
    required String to,
  }) async {
    final t = OnDeviceTranslator(
      sourceLanguage: _lang(from),
      targetLanguage: _lang(to),
    );
    try {
      return await t.translateText(text);
    } finally {
      await t.close();
    }
  }
}

/// Nhắc học bằng flutter_local_notifications. Hẹn kiểu inexact (không cần quyền
/// SCHEDULE_EXACT_ALARM): Android có thể dời thông báo vài phút để tiết kiệm pin.
class DeviceReminders implements ReminderService {
  static const _id = 1;
  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'daily_reminder',
      'Nhắc học hằng ngày',
      channelDescription: 'Nhắc ôn từ vựng mỗi ngày theo giờ bạn chọn',
    ),
  );

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  Future<void> _init() => _ready ??= _plugin
      .initialize(
        settings: const InitializationSettings(
          // Icon trắng đơn sắc tạo từ lớp monochrome của icon app (drawable-*/ic_stat_lensvocab.png).
          android: AndroidInitializationSettings('ic_stat_lensvocab'),
        ),
      )
      .then((_) {});

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<bool> requestPermission() async {
    if (!Platform.isAndroid) return false;
    await _init();
    final android = _android;
    if (android == null) return false;
    // Android 13+: hiện hộp thoại xin quyền (nếu chưa bị từ chối hẳn). Android cũ hơn: không cần xin.
    if (await android.requestNotificationsPermission() == true) return true;
    return await android.areNotificationsEnabled() ?? false;
  }

  @override
  Future<void> scheduleDaily(
    TimeOfDay time, {
    List<String> bodies = const [],
  }) async {
    if (!Platform.isAndroid) return;
    await _init();
    // Xóa mọi lịch cũ (bản trước chỉ có id 1; bản này dùng id 1..n+1).
    await _plugin.cancelAll();
    final first = nextReminder(time, DateTime.now());
    // Mỗi ngày kế tiếp một thông báo riêng kèm từ của ngày đó (hẹn một lần).
    for (var i = 0; i < bodies.length; i++) {
      await _plugin.zonedSchedule(
        id: _id + i,
        title: reminderTitle,
        body: bodies[i],
        scheduledDate: tz.TZDateTime.from(first.add(Duration(days: i)), tz.UTC),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
    // Sau đó nhắc lặp lại mỗi ngày với nội dung chung (app hẹn lại mỗi lần mở).
    await _plugin.zonedSchedule(
      id: _id + bodies.length,
      title: reminderTitle,
      body: reminderBody,
      scheduledDate: tz.TZDateTime.from(
        first.add(Duration(days: bodies.length)),
        tz.UTC,
      ),
      notificationDetails: _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  @override
  Future<void> cancel() async {
    if (!Platform.isAndroid) return;
    await _init();
    await _plugin.cancelAll();
  }
}

/// Chia sẻ bằng share_plus. Trên Android, share_plus tự chép file vào thư mục chia sẻ riêng
/// trước khi gửi, nên app có thể xóa file tạm của mình ngay sau đó.
class DeviceShare implements ShareService {
  @override
  Future<ShareOutcome> shareFile(
    String path, {
    required String mimeType,
    String? subject,
  }) async {
    final r = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path, mimeType: mimeType)],
        subject: subject,
        title: subject,
      ),
    );
    return switch (r.status) {
      ShareResultStatus.success => ShareOutcome.shared,
      ShareResultStatus.dismissed => ShareOutcome.dismissed,
      ShareResultStatus.unavailable => ShareOutcome.unknown,
    };
  }
}
