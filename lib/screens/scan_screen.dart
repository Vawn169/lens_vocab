import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/language.dart';
import '../data/repository.dart';
import '../data/review.dart';
import '../data/text_frame.dart';
import '../services/live_scan.dart';
import '../services/recognition.dart';
import '../services/vision.dart';
import '../state/app_state.dart';
import '../widgets/cloud_consent.dart';
import '../widgets/common.dart';
import 'history_screen.dart';
import 'language_screen.dart';
import 'result_screen.dart';
import 'text_result_screen.dart';

enum _Cam { idle, loading, ready, denied, unavailable, error }

/// Chụp để nhận diện đồ vật (CN 1–5) hay đọc chữ trên đồ vật (CN 7).
enum _Mode { object, text }

/// Việc làm ngay khi mở màn chụp từ Trang chủ.
enum ScanStart { camera, gallery, text }

/// Màn chụp (mở toàn màn hình từ nút Chụp giữa thanh dưới, Văn chốt 16/12/2026): xem trước
/// camera trong khung ngắm, chụp hoặc chọn ảnh thư viện, nhận diện rồi mở màn kết quả.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, this.active = true, this.start = ScanStart.camera});

  /// false khi bị che: tắt camera cho đỡ tốn pin và RAM.
  final bool active;

  /// [ScanStart.text] = mở sẵn chế độ Đọc chữ; [ScanStart.gallery] = mở thư viện ảnh ngay.
  final ScanStart start;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with WidgetsBindingObserver {
  late final Services _services = ServicesScope.of(context);
  _Cam _cam = _Cam.idle;
  bool _torch = false;

  /// Mức phóng to đang dùng; [_pinchBase] là mức lúc bắt đầu chụm hai ngón.
  double _zoom = 1;
  double _pinchBase = 1;
  bool _busy = false;

  /// Đang nhận diện đồ vật: hiện ảnh vừa chụp đứng yên (thay cho camera) kèm vạch quét.
  /// [_pendingPhoto] = byte của ảnh đó (null nếu không đọc được: chỉ hiện nền tối).
  bool _recognizing = false;
  Uint8List? _pendingPhoto;
  bool _foreground = true;
  late _Mode _mode = widget.start == ScanStart.text ? _Mode.text : _Mode.object;

  /// Khung đọc chữ trên màn hình, để chỉ đọc phần ảnh nằm trong khung.
  final _textFrame = GlobalKey();

  /// Mở từ lối tắt Đọc chữ: camera chỉ để đọc chữ (không có nút chuyển sang Đồ vật).
  bool get _textOnly => widget.start == ScanStart.text;

  /// CN 6: quét liên tục và kết quả mới nhất (null = khung hình chưa nhận ra gì).
  /// Tạo khi cần (lúc màn còn gắn trên cây widget); đóng màn thì chỉ dùng [_liveObj].
  LiveScanner? _liveObj;
  LiveScanner get _live => _liveObj ??= LiveScanner(
    camera: _services.camera,
    labeler: _services.labeler,
    dict: AppScope.read(context).dict,
    onResult: (best, _) {
      if (mounted && (_liveObj?.running ?? false)) {
        setState(() => _liveBest = best);
      }
    },
  );
  Candidate? _liveBest;

  /// Mở/tắt camera lần lượt, không chồng lên nhau.
  Future<void> _ops = Future.value();

  Future<void> _enqueue(Future<void> Function() op) {
    return _ops = _ops
        .then((_) => op())
        .catchError((Object e) => debugPrint('Camera: $e'));
  }

  bool get _liveWanted =>
      _wanted &&
      _cam == _Cam.ready &&
      !_busy &&
      _mode == _Mode.object &&
      AppScope.read(context).liveScan;

  /// Bật/tắt luồng khung hình cho đúng với trạng thái hiện tại.
  Future<void> _syncLive() {
    if (!mounted) return Future.value();
    return _enqueue(() async {
      if (mounted && _liveWanted && _services.camera.isReady) {
        await _live.start();
      } else {
        await _liveObj?.stop();
        if (mounted && _liveBest != null) setState(() => _liveBest = null);
      }
    });
  }

  void _toggleLive() {
    final state = AppScope.read(context);
    state.setLiveScan(!state.liveScan);
    _syncLive();
  }

  void _setMode(_Mode m) {
    if (_mode == m) return;
    setState(() => _mode = m);
    _syncLive();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (widget.start != ScanStart.gallery) {
        _syncCamera();
        return;
      }
      // Mở từ nút "Chọn ảnh": chưa bật camera (và chưa xin quyền camera) cho tới khi chọn ảnh
      // xong và rời màn kết quả (thử máy ảo 17/12: chỉ chọn ảnh mà vẫn bị hỏi quyền camera).
      await _pickFromGallery();
      if (!mounted) return;
      _holdCamera = false;
      _syncCamera();
    });
  }

  @override
  void didUpdateWidget(ScanScreen old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) _syncCamera();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    // Ra nền thì đóng camera; quay lại (vd. sau khi cấp quyền trong Cài đặt) thì mở lại.
    _foreground = s == AppLifecycleState.resumed;
    if (s == AppLifecycleState.resumed || s == AppLifecycleState.paused) {
      _syncCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final cam = _services.camera;
    final live = _liveObj;
    _ops.whenComplete(() async {
      await live?.stop();
      await cam.stop();
    });
    super.dispose();
  }

  /// Đang chọn ảnh lúc mở từ nút "Chọn ảnh": tạm chưa bật camera.
  late bool _holdCamera = widget.start == ScanStart.gallery;

  bool get _wanted => mounted && widget.active && _foreground && !_holdCamera;

  void _syncCamera() {
    if (!mounted) return;
    _enqueue(() async {
      final cam = _services.camera;
      if (!_wanted) {
        await _liveObj?.stop();
        _liveBest = null;
        await cam.stop();
        if (mounted) setState(() => _cam = _Cam.idle);
        return;
      }
      if (cam.isReady) {
        if (_cam != _Cam.ready) setState(() => _cam = _Cam.ready);
        unawaited(_syncLive());
        return;
      }
      setState(() => _cam = _Cam.loading);
      try {
        await cam.start();
        if (!_wanted) {
          await cam.stop();
          if (mounted) setState(() => _cam = _Cam.idle);
          return;
        }
        setState(() {
          _cam = _Cam.ready;
          _torch = false;
          _zoom = cam.zoom;
        });
        unawaited(_syncLive());
      } on CameraFailure catch (e) {
        if (!mounted) return;
        setState(
          () => _cam = switch (e.kind) {
            CameraFailureKind.denied => _Cam.denied,
            CameraFailureKind.unavailable => _Cam.unavailable,
            CameraFailureKind.error => _Cam.error,
          },
        );
      }
    });
  }

  void _toggleTorch() {
    final v = !_torch;
    _enqueue(() async {
      try {
        await _services.camera.setTorch(v);
        if (mounted) setState(() => _torch = v);
      } on Object {
        if (mounted) _snack('Không bật được đèn flash');
      }
    });
  }

  void _turnTorchOff() {
    _enqueue(() async {
      try {
        await _services.camera.setTorch(false);
      } on Object catch (e) {
        debugPrint('Tắt đèn flash lỗi: $e');
      }
      if (mounted) setState(() => _torch = false);
    });
  }

  void _switchCamera() {
    _enqueue(() async {
      await _liveObj?.stop();
      setState(() {
        _cam = _Cam.loading;
        _liveBest = null;
      });
      try {
        await _services.camera.switchCamera();
        if (mounted) {
          setState(() {
            _cam = _Cam.ready;
            _torch = false;
            _zoom = _services.camera.zoom;
          });
        }
      } on CameraFailure {
        if (mounted) setState(() => _cam = _Cam.error);
      }
    });
    _syncLive();
  }

  /// Phóng to / thu nhỏ camera (chụm hai ngón hoặc bấm nút 1×, 2×, 4×).
  void _setZoom(double level) {
    final cam = _services.camera;
    if (_cam != _Cam.ready || cam.maxZoom <= cam.minZoom) return;
    final v = level.clamp(cam.minZoom, cam.maxZoom);
    if ((v - _zoom).abs() < 0.01) return;
    setState(() => _zoom = v);
    unawaited(cam.setZoom(v).catchError((Object _) {}));
  }

  /// Hàng nút phóng nhanh, kèm mức đang dùng khi không trùng nút nào.
  Widget _zoomBar(CameraService cam) {
    final presets = [
      1.0,
      2.0,
      4.0,
    ].where((z) => z >= cam.minZoom && z <= cam.maxZoom).toList();
    final onPreset = presets.any((z) => (z - _zoom).abs() < 0.05);
    String fmt(double z) =>
        z == z.roundToDouble() ? '${z.round()}×' : '${z.toStringAsFixed(1)}×';
    Widget pill(String text, bool on, VoidCallback? tap, Key key) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Material(
        color: on ? Colors.white : Colors.black.withValues(alpha: 0.4),
        shape: const StadiumBorder(),
        child: InkWell(
          key: key,
          customBorder: const StadiumBorder(),
          onTap: tap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(
              text,
              style: TextStyle(
                color: on ? Brand.ink : Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
    return Row(
      key: const Key('zoom-bar'),
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final z in presets)
          pill(
            fmt(z),
            (z - _zoom).abs() < 0.05,
            () => _setZoom(z),
            Key('zoom-${z.round()}'),
          ),
        if (!onPreset) pill(fmt(_zoom), true, null, const Key('zoom-level')),
      ],
    );
  }

  Future<void> _capture() async {
    if (_busy || _cam != _Cam.ready) return;
    setState(() => _busy = true);
    try {
      // Camera không chụp được khi đang gửi khung hình cho quét liên tục.
      await _syncLive();
      final path = await _services.camera.takePicture();
      // Đèn flash chỉ dùng lúc chụp: chụp xong tự tắt (Văn báo 16/12/2026 đèn vẫn sáng).
      if (_torch) _turnTorchOff();
      _mode == _Mode.text
          ? await _readText(path, temp: true, frame: _frameOnScreen())
          : await _recognize(path, temp: true);
    } on CameraFailure {
      _snack('Không chụp được ảnh, thử lại nhé');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        unawaited(_syncLive());
      }
    }
  }

  Future<void> _pickFromGallery() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _syncLive();
      final path = await _services.gallery.pickImage();
      if (path != null) {
        _mode == _Mode.text
            ? await _readText(path, temp: false)
            : await _recognize(path, temp: false);
      }
    } on PlatformException {
      _snack('Không mở được thư viện ảnh');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        unawaited(_syncLive());
      }
    }
  }

  /// Vị trí khung đọc chữ và kích thước màn hình lúc bấm chụp.
  (Size, Rect)? _frameOnScreen() {
    final box = _textFrame.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    final at = box.localToGlobal(Offset.zero);
    return (MediaQuery.sizeOf(context), at & box.size);
  }

  /// Cắt phần ảnh trong khung đọc chữ ra file tạm; null nếu không cắt được (đọc cả ảnh).
  Future<String?> _cropToFrame(String path, (Size, Rect) frame) async {
    try {
      final size = await _services.images.size(path);
      final rect = size == null ? null : textCropRect(frame.$1, frame.$2, size);
      if (rect == null) return null;
      final dir = await _services.tempDir();
      final out =
          '${dir.path}${Platform.pathSeparator}text_crop_${DateTime.now().microsecondsSinceEpoch}.bmp';
      return await _services.images.crop(path, rect, out) ? out : null;
    } on Object catch (e) {
      debugPrint('Cắt khung đọc chữ lỗi: $e');
      return null;
    }
  }

  /// CN 7: đọc chữ trong ảnh rồi mở màn dịch. Ảnh tạm của camera bị xóa ngay, không lưu lại.
  /// [frame] = khung trên màn chụp: chỉ đọc chữ trong khung (ảnh thư viện thì đọc cả ảnh).
  Future<void> _readText(
    String path, {
    required bool temp,
    (Size, Rect)? frame,
  }) async {
    final String text;
    String? crop;
    try {
      crop = frame == null ? null : await _cropToFrame(path, frame);
      text = cleanReadText((await _services.text.read(crop ?? path)).trim());
      debugPrint('[doc-chu] ${crop == null ? 'ca anh' : 'trong khung'}: ${text.length} ky tu');
    } on Object catch (e) {
      debugPrint('Đọc chữ lỗi: $e');
      _snack('Đọc chữ bị lỗi, thử lại nhé');
      return;
    } finally {
      if (temp) {
        unawaited(File(path).delete().then((_) {}, onError: (Object _) {}));
      }
      if (crop != null) {
        unawaited(File(crop).delete().then((_) {}, onError: (Object _) {}));
      }
    }
    if (!mounted) return;
    if (text.isEmpty) {
      _snack('Chưa thấy chữ nào. Thử đưa lại gần, giữ máy thẳng và đủ sáng.');
      return;
    }
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => TextResultScreen(text: text)));
  }

  Future<void> _recognize(String path, {required bool temp}) async {
    final state = AppScope.read(context);
    // Đọc ngay (đồng bộ, ~vài ms): ảnh tạm bị xóa sau khi chép vào kho ảnh.
    Uint8List? bytes;
    try {
      bytes = File(path).readAsBytesSync();
    } on FileSystemException {
      bytes = null;
    }
    final cloud = await cloudWithConsent(context);
    if (!mounted) {
      if (temp) {
        unawaited(File(path).delete().then((_) {}, onError: (Object _) {}));
      }
      return;
    }
    setState(() {
      _recognizing = true;
      _pendingPhoto = bytes;
    });
    final recognizer = Recognizer(
      labeler: _services.labeler,
      dict: state.dict,
      photos: state.photos,
      images: _services.images,
      detector: _services.detector,
      tempDir: _services.tempDir,
      cloud: cloud,
    );
    final RecognitionOutcome outcome;
    try {
      outcome = await recognizer.recognize(path, sourceIsTemp: temp);
    } on Object catch (e) {
      debugPrint('Nhận diện lỗi: $e');
      _snack('Nhận diện bị lỗi, thử lại nhé');
      return;
    } finally {
      if (mounted) {
        setState(() {
          _recognizing = false;
          _pendingPhoto = null;
        });
      }
    }
    if (!mounted) return;
    final r = outcome.recognition;
    if (r == null) {
      // CN 36: ảnh quá mờ / không đủ tin cậy.
      _snack(outcome.message ?? RecognitionOutcome.noResultMessage);
      return;
    }
    // Từ mới Gemini tạo phải vào từ điển trước khi lưu lượt quét / mở màn kết quả.
    if (r.newWord case final w?) state.addAiWord(w);
    final scan = state.recordScan(
      r.best.label,
      r.best.confidence,
      candidates: r.candidates,
      imagePath: r.imagePath,
    );
    final messenger = ScaffoldMessenger.of(context);
    // CN 22: chỉ ảnh chụp bằng camera mới được tính khi săn đồ vật (ảnh thư viện thì không).
    final hits = temp ? state.huntCheck(r.candidates) : const <String>[];
    if (hits.isNotEmpty) {
      final h = state.hunt!;
      final names = hits.map((l) => state.dict.lookup(l).vi).join(', ');
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            key: const Key('hunt-hit'),
            content: Text(
              h.active
                  ? 'Săn được: $names! +${hits.length * huntPointsEach} điểm (${h.found.length}/${h.targets.length})'
                  : 'Săn được: $names! Hoàn thành lượt săn với ${h.score} điểm',
            ),
          ),
        );
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ResultScreen.fromScan(
          scan,
          state.dict,
          blurry: r.blurry,
          objects: r.objects,
          imageSize: r.imageSize,
          cloud: r.cloud,
        ),
      ),
    );
    // Thông báo của màn kết quả (vd. "Đã lưu…") không được che nút chụp khi quay lại.
    messenger.hideCurrentSnackBar();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final cam = _services.camera;
    final ready = _cam == _Cam.ready;
    // Màn chụp mở thành màn riêng (không còn nằm trong khung tab) nên cần Scaffold riêng.
    return Scaffold(
      backgroundColor: const Color(0xFF111A23),
      body: AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF263544), Color(0xFF111A23)],
          ),
        ),
        child: Stack(
          children: [
            if (ready)
              Positioned.fill(
                child: KeyedSubtree(
                  key: const Key('camera-preview'),
                  child: cam.buildPreview(),
                ),
              ),
            if (_recognizing)
              Positioned.fill(child: RecognizingPhoto(photo: _pendingPhoto)),
            // Lớp tối nhẹ phía trên và dưới cho dễ đọc chữ trên nền camera.
            if (ready)
              const Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x99000000),
                          Color(0x00000000),
                          Color(0x00000000),
                          Color(0xB3000000),
                        ],
                        stops: [0, 0.22, 0.7, 1],
                      ),
                    ),
                  ),
                ),
              ),
            // Chụm hai ngón trên khung camera để phóng to / thu nhỏ.
            if (ready)
              Positioned.fill(
                child: GestureDetector(
                  key: const Key('zoom-pinch'),
                  behavior: HitTestBehavior.opaque,
                  onScaleStart: (_) => _pinchBase = _zoom,
                  onScaleUpdate: (d) {
                    if (d.pointerCount >= 2) _setZoom(_pinchBase * d.scale);
                  },
                ),
              ),
            SafeArea(
              child: Column(
                children: [
                  // Thanh trên: ngôn ngữ đang chọn + đèn flash + đổi camera
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 8, 0),
                    child: Row(
                      children: [
                        if (Navigator.of(context).canPop())
                          IconButton(
                            key: const Key('scan-back'),
                            tooltip: 'Quay lại',
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              color: Colors.white,
                            ),
                          )
                        else
                          const SizedBox(width: 12),
                        if (_mode == _Mode.text)
                          const Expanded(
                            child: Text(
                              'Đọc chữ',
                              key: Key('text-title'),
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          )
                        else
                        Expanded(
                          child: InkWell(
                            key: const Key('scan-langs'),
                            borderRadius: BorderRadius.circular(20),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const LanguageScreen(),
                              ),
                            ),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final c in state.langs)
                                  LangChip(languageOf(c), dark: true),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.35),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Icon(
                                    Icons.add_rounded,
                                    size: 18,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_mode == _Mode.object)
                        IconButton(
                          key: const Key('live-toggle'),
                          tooltip: state.liveScan
                              ? 'Tắt quét liên tục'
                              : 'Bật quét liên tục',
                          onPressed: _mode == _Mode.object ? _toggleLive : null,
                          icon: Icon(
                            state.liveScan
                                ? Icons.motion_photos_on_rounded
                                : Icons.motion_photos_off_rounded,
                            color: _mode != _Mode.object
                                ? Colors.white38
                                : (state.liveScan ? Brand.teal : Colors.white),
                          ),
                        ),
                        IconButton(
                          key: const Key('torch'),
                          tooltip: _torch ? 'Tắt đèn flash' : 'Bật đèn flash',
                          onPressed: ready && cam.hasFlash
                              ? _toggleTorch
                              : null,
                          icon: Icon(
                            _torch
                                ? Icons.flash_on_rounded
                                : Icons.flash_off_rounded,
                            color: ready && cam.hasFlash
                                ? Colors.white
                                : Colors.white38,
                          ),
                        ),
                        IconButton(
                          key: const Key('switch-camera'),
                          tooltip: 'Đổi camera',
                          onPressed: ready && cam.canSwitch
                              ? _switchCamera
                              : null,
                          icon: Icon(
                            Icons.cameraswitch_rounded,
                            color: ready && cam.canSwitch
                                ? Colors.white
                                : Colors.white38,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (state.hunt case final h? when h.active && _mode == _Mode.object)
                    _huntBanner(state, h),
                  // Khung ngắm chỉ để nhìn: cho chạm xuyên qua để chụm hai ngón phóng to.
                  Expanded(
                    child: Center(
                      child: IgnorePointer(ignoring: ready, child: _viewfinder()),
                    ),
                  ),
                  if (_live.running && _liveBest != null) ...[
                    _liveCard(state, _liveBest!),
                    const SizedBox(height: 10),
                  ],
                  if (ready && cam.maxZoom > cam.minZoom) ...[
                    _zoomBar(cam),
                    const SizedBox(height: 10),
                  ],
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _busy
                          ? (_mode == _Mode.text
                                ? 'Đang đọc chữ…'
                                : 'Đang nhận diện…')
                          : !ready
                          ? 'Hoặc chọn ảnh có sẵn trong thư viện'
                          : _mode == _Mode.text
                          ? 'Đưa dòng chữ vào trong khung rồi bấm chụp'
                          : _live.running
                          ? (_liveBest == null
                                ? 'Đang quét… rê camera tới đồ vật'
                                : 'Bấm vào tên hoặc nút chụp để xem chi tiết')
                          : 'Đưa đồ vật vào khung rồi bấm chụp',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (!_textOnly) ...[
                    _modeSwitch(),
                    const SizedBox(height: 12),
                  ],
                  // Hàng nút chụp
                  Padding(
                    padding: const EdgeInsets.fromLTRB(32, 0, 32, 24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _RoundButton(
                          key: const Key('pick-gallery'),
                          icon: Icons.photo_library_rounded,
                          label: 'Thư viện',
                          onTap: _pickFromGallery,
                        ),
                        Opacity(
                          opacity: ready && !_busy ? 1 : 0.4,
                          child: GestureDetector(
                            key: const Key('shutter'),
                            onTap: _capture,
                            child: Container(
                              width: 84,
                              height: 84,
                              padding: const EdgeInsets.all(5),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: Brand.gradient,
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white,
                                  border: Border.all(
                                    color: const Color(0xFF111A23),
                                    width: 3,
                                  ),
                                ),
                                child: _busy
                                    ? const Padding(
                                        padding: EdgeInsets.all(20),
                                        child: CircularProgressIndicator(
                                          strokeWidth: 3,
                                        ),
                                      )
                                    : null,
                              ),
                            ),
                          ),
                        ),
                        _RoundButton(
                          key: const Key('open-history'),
                          icon: Icons.history_rounded,
                          label: 'Lịch sử',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const HistoryScreen(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }

  /// Chọn chụp đồ vật hay đọc chữ.
  Widget _modeSwitch() {
    Widget chip(_Mode m, String label, IconData icon) {
      final on = _mode == m;
      return ChoiceChip(
        key: Key(m == _Mode.object ? 'mode-object' : 'mode-text'),
        selected: on,
        onSelected: _busy ? null : (_) => _setMode(m),
        avatar: Icon(icon, size: 18, color: on ? Brand.ink : Colors.white),
        label: Text(label),
        showCheckmark: false,
        labelStyle: TextStyle(
          color: on ? Brand.ink : Colors.white,
          fontWeight: FontWeight.w600,
        ),
        selectedColor: Colors.white,
        backgroundColor: Colors.black.withValues(alpha: 0.35),
        side: const BorderSide(color: Colors.white24),
      );
    }

    return Wrap(
      spacing: 10,
      children: [
        chip(_Mode.object, 'Đồ vật', Icons.category_rounded),
        chip(_Mode.text, 'Đọc chữ', Icons.text_fields_rounded),
      ],
    );
  }

  /// CN 6: nhãn nhận ra trực tiếp khi quét liên tục. Bấm vào thì chụp để xem chi tiết.
  Widget _liveCard(AppState state, Candidate best) {
    final w = state.dict.lookup(best.label);
    final lang = state.langs.first;
    return Material(
      key: const Key('live-label'),
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: _capture,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(w.emoji, style: const TextStyle(fontSize: 26)),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    w.vi,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Brand.ink,
                    ),
                  ),
                  Text(
                    '${languageOf(lang).short}: ${w.nameIn(lang)} · ${(best.confidence * 100).round()}%',
                    style: const TextStyle(color: Colors.black54),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Đang săn đồ vật: hiện tiến độ và các đồ vật còn phải tìm.
  Widget _huntBanner(AppState state, HuntRecord h) {
    final left = [
      for (final l in h.targets)
        if (!h.found.contains(l)) state.dict.lookup(l).vi,
    ];
    return Container(
      key: const Key('hunt-banner'),
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Brand.orange.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.travel_explore_rounded,
            color: Colors.white,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Săn đồ vật ${h.found.length}/${h.targets.length} · Còn: ${left.join(', ')}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Khung ngắm khi camera chạy; thông báo + hướng dẫn khi không mở được.
  Widget _viewfinder() {
    if (_mode == _Mode.text && _cam == _Cam.ready) {
      // Khung chữ nhật dẹt cho dòng chữ; chỉ chữ trong khung được đọc.
      return LayoutBuilder(
        builder: (context, c) => SizedBox(
          key: _textFrame,
          width: (c.maxWidth * 0.88).clamp(200.0, 420.0),
          height: 180,
          child: const CustomPaint(
            key: Key('text-frame'),
            painter: ScanFramePainter(stroke: 4, arm: 30),
          ),
        ),
      );
    }
    switch (_cam) {
      case _Cam.ready:
        return const SizedBox(
          width: 260,
          height: 260,
          child: CustomPaint(painter: ScanFramePainter(stroke: 5, arm: 42)),
        );
      case _Cam.idle:
        return const SizedBox(
          width: 260,
          height: 260,
          child: CustomPaint(
            painter: ScanFramePainter(
              stroke: 5,
              arm: 42,
              color: Colors.white54,
            ),
          ),
        );
      case _Cam.loading:
        return const SizedBox(
          width: 260,
          height: 260,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: ScanFramePainter(
                    stroke: 5,
                    arm: 42,
                    color: Colors.white54,
                  ),
                ),
              ),
              CircularProgressIndicator(color: Colors.white),
            ],
          ),
        );
      case _Cam.denied:
        return _CameraMessage(
          key: const Key('camera-denied'),
          icon: Icons.no_photography_rounded,
          title: 'Chưa có quyền dùng camera',
          body:
              'LensVocab cần camera để chụp đồ vật. Ảnh chỉ xử lý trên máy, không gửi đi đâu.\n\n'
              'Nếu bạn đã chọn "Không cho phép" hai lần, hãy mở Cài đặt → Quyền → Camera → Cho phép.',
          actions: [
            OutlinedButton(
              key: const Key('camera-retry'),
              onPressed: _syncCamera,
              style: _lightOutline,
              child: const Text('Thử lại'),
            ),
            FilledButton(
              key: const Key('open-settings'),
              onPressed: () => _services.settings.openAppSettings(),
              child: const Text('Mở Cài đặt'),
            ),
          ],
        );
      case _Cam.unavailable:
        return const _CameraMessage(
          key: Key('camera-unavailable'),
          icon: Icons.videocam_off_rounded,
          title: 'Không tìm thấy camera',
          body: 'Máy này không có camera. Bạn vẫn có thể chọn ảnh có sẵn trong thư viện để nhận diện.',
        );
      case _Cam.error:
        return _CameraMessage(
          key: const Key('camera-error'),
          icon: Icons.error_outline_rounded,
          title: 'Không mở được camera',
          body: 'Có thể app khác đang dùng camera. Đóng app đó rồi thử lại.',
          actions: [
            OutlinedButton(
              key: const Key('camera-retry'),
              onPressed: _syncCamera,
              style: _lightOutline,
              child: const Text('Thử lại'),
            ),
          ],
        );
    }
  }
}

final _lightOutline = OutlinedButton.styleFrom(
  foregroundColor: Colors.white,
  side: const BorderSide(color: Colors.white54),
);

class _CameraMessage extends StatelessWidget {
  const _CameraMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.actions = const [],
  });

  final IconData icon;
  final String title;
  final String body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 56, color: Colors.white70),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, height: 1.4),
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: actions,
            ),
          ],
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: Colors.white.withValues(alpha: 0.14),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Icon(icon, color: Colors.white),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    );
  }
}

/// Màn chờ khi nhận diện: ảnh vừa chụp đứng yên, tối đi một chút, vạch quét chạy lên xuống và
/// dòng "Đang nhận diện…" ở giữa.
class RecognizingPhoto extends StatefulWidget {
  const RecognizingPhoto({super.key, this.photo});

  /// Ảnh vừa chụp; null thì chỉ hiện nền tối.
  final Uint8List? photo;

  @override
  State<RecognizingPhoto> createState() => _RecognizingPhotoState();
}

class _RecognizingPhotoState extends State<RecognizingPhoto>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scan = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _scan.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photo;
    return Stack(
      key: const Key('recognizing-photo'),
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF111A23)),
        if (photo != null)
          Image.memory(
            photo,
            fit: BoxFit.cover,
            cacheWidth: 1080,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        const ColoredBox(color: Color(0x59000000)),
        // Vạch quét: dải sáng chạy từ trên xuống rồi ngược lại.
        AnimatedBuilder(
          animation: _scan,
          builder: (context, _) => Align(
            alignment: Alignment(0, -0.85 + 1.7 * Curves.easeInOut.transform(_scan.value)),
            child: Container(
              height: 3,
              margin: const EdgeInsets.symmetric(horizontal: 24),
              decoration: BoxDecoration(
                color: const Color(0xFF7FD1FF),
                borderRadius: BorderRadius.circular(2),
                boxShadow: const [
                  BoxShadow(color: Color(0xAA7FD1FF), blurRadius: 18, spreadRadius: 4),
                ],
              ),
            ),
          ),
        ),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xCC111A23),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_awesome_rounded, color: Color(0xFF7FD1FF), size: 20),
                SizedBox(width: 10),
                Text(
                  'Đang nhận diện…',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
