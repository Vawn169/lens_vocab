import 'package:material_ui/material_ui.dart';

import '../app.dart';

/// CN 37: vẽ viền xanh quanh các đồ vật trên ảnh ở màn Kết quả.
class ObjectBoxesPainter extends CustomPainter {
  const ObjectBoxesPainter({
    required this.rects,
    required this.opacity,
    this.selected,
  });

  /// Vị trí các viền trên khung hiện ảnh.
  final List<Rect> rects;

  /// 0 = ẩn hẳn, 1 = rõ nhất.
  final double opacity;

  /// Viền của đồ vật đang chọn (vẽ đậm hơn).
  final int? selected;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    for (var i = 0; i < rects.length; i++) {
      final on = i == selected;
      final r = RRect.fromRectAndRadius(rects[i], const Radius.circular(10));
      canvas.drawRRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = on ? 5 : 3
          ..color = Colors.black.withValues(alpha: 0.35 * opacity),
      );
      canvas.drawRRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = on ? 3.5 : 2
          ..color = Brand.teal.withValues(alpha: opacity),
      );
    }
  }

  @override
  bool shouldRepaint(ObjectBoxesPainter old) =>
      old.opacity != opacity || old.selected != selected || old.rects != rects;
}
