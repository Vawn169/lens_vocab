import 'package:material_ui/material_ui.dart';

import '../data/dictionary.dart';
import '../data/repository.dart';
import 'recognition.dart';
import 'vision.dart';

/// Quét liên tục (CN 6): nhận khung hình từ camera, mỗi [interval] nhận diện một khung
/// (bỏ qua khung đến khi đang bận) rồi báo kết quả qua [onResult]. Không ghi vào lịch sử.
class LiveScanner {
  LiveScanner({
    required this.camera,
    required this.labeler,
    required this.dict,
    required this.onResult,
    this.interval = const Duration(milliseconds: 700),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final CameraService camera;
  final ImageLabelerService labeler;
  final Dictionary dict;

  /// [best] = null khi khung hình không nhận ra gì.
  final void Function(Candidate? best, List<Candidate> top) onResult;
  final Duration interval;
  final DateTime Function() _clock;

  bool _running = false;
  bool _busy = false;
  DateTime? _last;

  bool get running => _running;

  Future<void> start() async {
    if (_running) return;
    _running = true;
    _last = null;
    await camera.startFrames((f) => handle(f));
  }

  Future<void> stop() async {
    if (!_running) return;
    _running = false;
    await camera.stopFrames();
  }

  /// Xử lý một khung hình. null nếu khung bị bỏ qua (đang bận hoặc chưa đủ [interval]).
  Future<void>? handle(CameraFrame frame) {
    if (!_running || _busy) return null;
    final now = _clock();
    if (_last != null && now.difference(_last!) < interval) return null;
    _last = now;
    _busy = true;
    return _process(frame);
  }

  Future<void> _process(CameraFrame frame) async {
    try {
      final top = topCandidates(await labeler.labelFrame(frame));
      if (_running) onResult(pickBest(top, dict), top);
    } on Object catch (e) {
      debugPrint('Quét liên tục lỗi: $e');
    } finally {
      _busy = false;
    }
  }
}
