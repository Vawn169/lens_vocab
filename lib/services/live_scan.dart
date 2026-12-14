import 'package:material_ui/material_ui.dart';

import '../data/dictionary.dart';
import '../data/repository.dart';
import 'image_tools.dart';
import 'recognition.dart';
import 'recognition_tuning.dart';
import 'vision.dart';

/// Kết quả của một khung hình đã nhận diện (CN 35).
class _Vote {
  const _Vote(this.at, this.best, this.top);

  final DateTime at;

  /// null = khung không thấy gì đủ tin cậy.
  final Candidate? best;
  final List<Candidate> top;
}

/// Quét liên tục (CN 6, 35): nhận khung hình từ camera, mỗi [interval] nhận diện một khung
/// (bỏ qua khung đến khi đang bận). Gộp các khung trong [window] gần nhất: bỏ khung mờ mà
/// không đủ tin cậy, nhãn xuất hiện nhiều nhất (ít nhất [minVotes] lần) là kết quả, để nhãn
/// không nhảy liên tục. Báo kết quả qua [onResult]. Không ghi vào lịch sử.
class LiveScanner {
  LiveScanner({
    required this.camera,
    required this.labeler,
    required this.dict,
    required this.onResult,
    this.interval = Tuning.liveFrameInterval,
    this.window = Tuning.liveWindow,
    this.minVotes = Tuning.liveMinVotes,
    this.minConfidence = Tuning.minConfidence,
    this.sharpThreshold = Tuning.sharpFrame,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final CameraService camera;
  final ImageLabelerService labeler;
  final Dictionary dict;

  /// [best] = null khi các khung gần đây không nhận ra gì. Chỉ gọi khi kết quả gộp đã rõ;
  /// chưa rõ (ít khung, mỗi khung một nhãn) thì giữ kết quả cũ.
  final void Function(Candidate? best, List<Candidate> top) onResult;
  final Duration interval;
  final Duration window;
  final int minVotes;
  final double minConfidence;
  final double sharpThreshold;
  final DateTime Function() _clock;

  bool _running = false;
  bool _busy = false;
  DateTime? _last;
  final _votes = <_Vote>[];

  bool get running => _running;

  Future<void> start() async {
    if (_running) return;
    _running = true;
    _last = null;
    _votes.clear();
    await camera.startFrames((f) => handle(f));
  }

  Future<void> stop() async {
    if (!_running) return;
    _running = false;
    _votes.clear();
    await camera.stopFrames();
  }

  /// Xử lý một khung hình. null nếu khung bị bỏ qua (đang bận hoặc chưa đủ [interval]).
  Future<void>? handle(CameraFrame frame) {
    if (!_running || _busy) return null;
    final now = _clock();
    if (_last != null && now.difference(_last!) < interval) return null;
    _last = now;
    _busy = true;
    return _process(frame, now);
  }

  Future<void> _process(CameraFrame frame, DateTime at) async {
    try {
      final raw = await labeler.labelFrame(frame);
      final top = topCandidates(raw, max: raw.length);
      if (!_running) return;
      final best = pickMain(top, dict);
      final confident = best != null && best.confidence >= minConfidence;
      final luma = frame.luma;
      final sharpness = luma == null ? null : frameSharpness(luma);
      final blurry = sharpness != null && sharpness < sharpThreshold;
      tuningLog(
        () =>
            '[8b-khung] nhan=${best?.label} tin_cay=${best?.confidence.toStringAsFixed(2)} do_net=${sharpness?.toStringAsFixed(1)} ${blurry && !confident ? 'BO' : 'tinh'}',
      );
      // CN 36: độ tin cậy là chính — khung mờ mà vẫn tin cậy thì vẫn tính.
      if (blurry && !confident) return;
      _votes
        ..add(_Vote(at, confident ? best : null, top))
        ..removeWhere((v) => at.difference(v.at) > window);
      _decide();
    } on Object catch (e) {
      debugPrint('Quét liên tục lỗi: $e');
    } finally {
      _busy = false;
    }
  }

  void _decide() {
    final count = <String, int>{};
    final sum = <String, double>{};
    for (final v in _votes) {
      final b = v.best;
      if (b == null) continue;
      final k = b.label.toLowerCase();
      count[k] = (count[k] ?? 0) + 1;
      sum[k] = (sum[k] ?? 0) + b.confidence;
    }
    if (count.isEmpty) {
      if (_votes.length >= minVotes) onResult(null, const []);
      return;
    }
    // Nhiều phiếu nhất; bằng phiếu thì tổng độ tin cậy cao hơn.
    final win = count.keys.reduce((a, b) {
      final c = count[a]!.compareTo(count[b]!);
      return c > 0 || (c == 0 && sum[a]! >= sum[b]!) ? a : b;
    });
    if (count[win]! < minVotes) return;
    final latest = _votes.lastWhere((v) => v.best?.label.toLowerCase() == win);
    onResult(
      Candidate(latest.best!.label, sum[win]! / count[win]!),
      latest.top,
    );
  }
}
