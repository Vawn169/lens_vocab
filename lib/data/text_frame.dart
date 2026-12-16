import 'dart:math';
import 'dart:ui';

/// Khung đọc chữ (Văn góp ý 16/12/2026: đọc cả màn hình thì lẫn nhiều chữ rác ngoài khung).
/// Chỉ đọc chữ nằm trong khung chữ nhật trên màn chụp.

/// Phần ảnh (tọa độ 0..1) ứng với [frame] trên màn hình, khi xem trước camera phủ kín
/// [screen] kiểu BoxFit.cover và ảnh chụp có kích thước [image].
/// [margin] = nới thêm mỗi bên (theo tỉ lệ ảnh) vì ảnh chụp và hình xem trước có thể lệch
/// nhau một chút. null nếu khung nằm ngoài ảnh.
Rect? textCropRect(Size screen, Rect frame, Size image, {double margin = 0.03}) {
  if (screen.isEmpty || image.isEmpty) return null;
  final scale = max(screen.width / image.width, screen.height / image.height);
  final shown = Size(image.width * scale, image.height * scale);
  final ox = (screen.width - shown.width) / 2;
  final oy = (screen.height - shown.height) / 2;
  final r = Rect.fromLTRB(
    ((frame.left - ox) / shown.width - margin).clamp(0.0, 1.0),
    ((frame.top - oy) / shown.height - margin).clamp(0.0, 1.0),
    ((frame.right - ox) / shown.width + margin).clamp(0.0, 1.0),
    ((frame.bottom - oy) / shown.height + margin).clamp(0.0, 1.0),
  );
  return r.width <= 0.01 || r.height <= 0.01 ? null : r;
}

/// Bỏ dòng rác hay gặp khi đọc chữ: dòng không có chữ cái nào, hoặc chỉ 1 ký tự.
String cleanReadText(String text) => [
  for (final l in text.split('\n'))
    if (l.trim().length > 1 && RegExp(r'\p{L}', unicode: true).hasMatch(l)) l.trim(),
].join('\n');
