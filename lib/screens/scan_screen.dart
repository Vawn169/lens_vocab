import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/language.dart';
import '../data/repository.dart';
import '../data/review.dart';
import '../services/recognition.dart';
import '../services/vision.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'history_screen.dart';
import 'language_screen.dart';
import 'result_screen.dart';

enum _Cam { idle, loading, ready, denied, unavailable, error }

/// Màn quét (màn chính): xem trước camera trong khung ngắm, chụp hoặc chọn ảnh thư viện,
/// nhận diện trên máy bằng ML Kit rồi mở màn kết quả.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, this.active = true});

  /// false khi đang ở tab khác: tắt camera cho đỡ tốn pin và RAM.
  final bool active;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with WidgetsBindingObserver {
  late final Services _services = ServicesScope.of(context);
  _Cam _cam = _Cam.idle;
  bool _torch = false;
  bool _busy = false;
  bool _foreground = true;

  /// Mở/tắt camera lần lượt, không chồng lên nhau.
  Future<void> _ops = Future.value();

  void _enqueue(Future<void> Function() op) {
    _ops = _ops
        .then((_) => op())
        .catchError((Object e) => debugPrint('Camera: $e'));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncCamera());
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
    _ops.whenComplete(cam.stop);
    super.dispose();
  }

  bool get _wanted => mounted && widget.active && _foreground;

  void _syncCamera() {
    if (!mounted) return;
    _enqueue(() async {
      final cam = _services.camera;
      if (!_wanted) {
        await cam.stop();
        if (mounted) setState(() => _cam = _Cam.idle);
        return;
      }
      if (cam.isReady) {
        if (_cam != _Cam.ready) setState(() => _cam = _Cam.ready);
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
        });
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

  void _switchCamera() {
    _enqueue(() async {
      setState(() => _cam = _Cam.loading);
      try {
        await _services.camera.switchCamera();
        if (mounted) {
          setState(() {
            _cam = _Cam.ready;
            _torch = false;
          });
        }
      } on CameraFailure {
        if (mounted) setState(() => _cam = _Cam.error);
      }
    });
  }

  Future<void> _capture() async {
    if (_busy || _cam != _Cam.ready) return;
    setState(() => _busy = true);
    try {
      final path = await _services.camera.takePicture();
      await _recognize(path, temp: true);
    } on CameraFailure {
      _snack('Không chụp được ảnh, thử lại nhé');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickFromGallery() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final path = await _services.gallery.pickImage();
      if (path != null) await _recognize(path, temp: false);
    } on PlatformException {
      _snack('Không mở được thư viện ảnh');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _recognize(String path, {required bool temp}) async {
    final state = AppScope.read(context);
    final recognizer = Recognizer(
      labeler: _services.labeler,
      dict: state.dict,
      photos: state.photos,
    );
    final Recognition? r;
    try {
      r = await recognizer.recognize(path, sourceIsTemp: temp);
    } on Object catch (e) {
      debugPrint('Nhận diện lỗi: $e');
      _snack('Nhận diện bị lỗi, thử lại nhé');
      return;
    }
    if (!mounted) return;
    if (r == null) {
      _snack('Chưa nhận ra đồ vật nào. Thử đưa lại gần và đủ sáng hơn.');
      return;
    }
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
        builder: (_) => ResultScreen.fromScan(scan, state.dict),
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
    return AnnotatedRegion<SystemUiOverlayStyle>(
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
            SafeArea(
              child: Column(
                children: [
                  // Thanh trên: ngôn ngữ đang chọn + đèn flash + đổi camera
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                    child: Row(
                      children: [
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
                  if (state.hunt case final h? when h.active)
                    _huntBanner(state, h),
                  Expanded(child: Center(child: _viewfinder())),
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
                          ? 'Đang nhận diện…'
                          : (ready
                                ? 'Đưa đồ vật vào khung rồi bấm chụp'
                                : 'Hoặc chọn ảnh có sẵn trong thư viện'),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 24),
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
