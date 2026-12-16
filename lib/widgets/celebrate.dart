import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';

/// Rung nhẹ khi trả lời (Văn chọn 16/12/2026). Không cần thêm thư viện hay quyền.
void hapticAnswer(bool correct) {
  if (correct) {
    HapticFeedback.lightImpact();
  } else {
    HapticFeedback.heavyImpact();
  }
}

/// Bắn pháo giấy phủ lên mọi màn hình kèm lời chúc [message], tự tắt sau ~2,6 giây.
void celebrate(BuildContext context, String message) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  HapticFeedback.mediumImpact();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => Confetti(message: message, onDone: () => entry.remove()),
  );
  overlay.insert(entry);
}

/// Pháo giấy rơi từ trên xuống + lời chúc nảy ra giữa màn hình. Không chặn chạm.
class Confetti extends StatefulWidget {
  const Confetti({super.key, required this.message, this.onDone, this.seed});

  final String message;
  final VoidCallback? onDone;
  final int? seed;

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  late final List<_Piece> _pieces;

  @override
  void initState() {
    super.initState();
    final rng = Random(widget.seed);
    const colors = [Brand.teal, Brand.blue, Brand.orange, Color(0xFFE03131), Color(0xFF7048E8), Color(0xFFFCC419)];
    _pieces = [
      for (var i = 0; i < 90; i++)
        _Piece(
          x: rng.nextDouble(),
          delay: rng.nextDouble() * 0.25,
          speed: 0.7 + rng.nextDouble() * 0.6,
          drift: (rng.nextDouble() - 0.5) * 0.3,
          spin: (rng.nextDouble() - 0.5) * 14,
          size: 6 + rng.nextDouble() * 7,
          color: colors[rng.nextInt(colors.length)],
          round: rng.nextBool(),
        ),
    ];
    _c.forward().whenComplete(() {
      if (mounted) widget.onDone?.call();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          // Lời chúc: nảy ra trong 0,4 giây đầu, mờ đi ở 0,3 giây cuối.
          final inT = Curves.elasticOut.transform((t / 0.25).clamp(0.0, 1.0));
          final out = ((1 - t) / 0.12).clamp(0.0, 1.0);
          return Stack(
            children: [
              if (!reduce)
                Positioned.fill(
                  child: CustomPaint(painter: _ConfettiPainter(_pieces, t)),
                ),
              Center(
                child: Opacity(
                  opacity: out,
                  child: Transform.scale(
                    scale: 0.4 + 0.6 * inT,
                    child: Material(
                      key: const Key('celebration'),
                      color: Colors.transparent,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
                        decoration: BoxDecoration(
                          gradient: Brand.gradient,
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: const [
                            BoxShadow(color: Colors.black26, blurRadius: 20, offset: Offset(0, 8)),
                          ],
                        ),
                        child: Text(
                          widget.message,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Piece {
  const _Piece({
    required this.x,
    required this.delay,
    required this.speed,
    required this.drift,
    required this.spin,
    required this.size,
    required this.color,
    required this.round,
  });

  final double x, delay, speed, drift, spin, size;
  final Color color;
  final bool round;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.t);

  final List<_Piece> pieces;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in pieces) {
      final local = ((t - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (local == 0) continue;
      final y = -20 + local * p.speed * (size.height + 60);
      final x = (p.x + p.drift * local + 0.03 * sin(local * 12 + p.x * 10)) * size.width;
      paint.color = p.color.withValues(alpha: t > 0.85 ? (1 - t) / 0.15 : 1);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.spin * local);
      if (p.round) {
        canvas.drawCircle(Offset.zero, p.size / 2.4, paint);
      } else {
        canvas.drawRect(
          Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.5),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
