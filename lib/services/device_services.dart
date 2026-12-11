import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data/repository.dart';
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
    final dirs = {for (final c in _cameras ?? const <CameraDescription>[]) c.lensDirection};
    return dirs.contains(CameraLensDirection.back) && dirs.contains(CameraLensDirection.front);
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
    final c = CameraController(desc, ResolutionPreset.high, enableAudio: false);
    try {
      await c.initialize();
      await c.setFlashMode(FlashMode.off);
    } on CameraException catch (e) {
      await c.dispose();
      throw CameraFailure(_kindOf(e.code), e.description);
    }
    _controller = c;
  }

  static CameraFailureKind _kindOf(String code) => switch (code) {
    'CameraAccessDenied' || 'CameraAccessDeniedWithoutPrompt' || 'CameraAccessRestricted' => CameraFailureKind.denied,
    _ => CameraFailureKind.error,
  };

  @override
  Future<void> stop() async {
    final c = _controller;
    _controller = null;
    await c?.dispose();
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
    if (c == null) throw const CameraFailure(CameraFailureKind.error, 'Camera chưa sẵn sàng');
    try {
      return (await c.takePicture()).path;
    } on CameraException catch (e) {
      throw CameraFailure(CameraFailureKind.error, e.description);
    }
  }

  @override
  Widget buildPreview() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return const ColoredBox(color: Colors.black);
    final size = c.value.previewSize;
    // previewSize tính theo chiều ngang của cảm biến; xoay lại cho màn hình dọc rồi phủ kín.
    return ClipRect(
      child: OverflowBox(
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(width: size?.height ?? 1080, height: size?.width ?? 1920, child: CameraPreview(c)),
        ),
      ),
    );
  }
}

/// Nhận diện bằng ML Kit Image Labeling (mô hình gốc, có sẵn trong app, chạy offline).
class MlKitLabeler implements ImageLabelerService {
  MlKitLabeler({double threshold = 0.3}) : _labeler = ImageLabeler(options: ImageLabelerOptions(confidenceThreshold: threshold));

  final ImageLabeler _labeler;

  @override
  Future<List<Candidate>> label(String imagePath) async {
    final labels = await _labeler.processImage(InputImage.fromFilePath(imagePath));
    return [for (final l in labels) Candidate(l.label, l.confidence)];
  }

  @override
  Future<void> close() => _labeler.close();
}

/// Chọn ảnh bằng image_picker (Android 13+ dùng Photo Picker, không cần quyền đọc bộ nhớ).
class DeviceGallery implements GalleryService {
  final _picker = ImagePicker();

  @override
  Future<String?> pickImage() async {
    final f = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 1600, maxHeight: 1600, imageQuality: 88);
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
}

Services deviceServices() => Services(camera: DeviceCamera(), labeler: MlKitLabeler(), gallery: DeviceGallery(), settings: DeviceSettings());
