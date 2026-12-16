import 'package:material_ui/material_ui.dart';

/// Hiệu ứng chuyển động dùng chung (Văn yêu cầu thêm animation 16/12/2026). Tất cả chạy một
/// lần rồi dừng (không lặp mãi) cho đỡ tốn pin.

/// Hiện dần và trượt nhẹ lên khi mới xuất hiện. [index] = thứ tự để các khối lần lượt hiện
/// (mỗi khối chậm hơn khối trước 60 ms).
class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
    final delay = 70 * index;
    final total = 450 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 36 * (1 - t)), child: child),
      ),
      child: child,
    );
  }
}

/// Bọc từng khối trong [FadeSlideIn] để chúng lần lượt hiện lên (bỏ qua khoảng trống).
List<Widget> staggered(List<Widget> items) {
  var i = 0;
  return [
    for (final w in items)
      w is SizedBox && w.child == null ? w : FadeSlideIn(index: i++, child: w),
  ];
}

/// Thu nhỏ một chút khi đang nhấn, thả ra thì bật lại.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child});

  final Widget child;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => setState(() => _down = true),
      onPointerUp: (_) => setState(() => _down = false),
      onPointerCancel: (_) => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down ? 0.9 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Chuyển màn: trượt từ phải sang và hiện dần; màn cũ lùi nhẹ sang trái.
class SlideFadePageTransitionsBuilder extends PageTransitionsBuilder {
  const SlideFadePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final a = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    final b = CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeOutCubic);
    return SlideTransition(
      position: Tween(begin: Offset.zero, end: const Offset(-0.2, 0)).animate(b),
      child: SlideTransition(
        position: Tween(begin: const Offset(0.35, 0), end: Offset.zero).animate(a),
        child: FadeTransition(opacity: a, child: child),
      ),
    );
  }
}

/// Hiện dần + trượt lên mỗi khi [trigger] đổi (vd. đổi tab).
class SwitchIn extends StatelessWidget {
  const SwitchIn({super.key, required this.trigger, required this.child});

  final Object trigger;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(trigger),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: 0.3 + 0.7 * t,
        child: Transform.translate(offset: Offset(0, 24 * (1 - t)), child: child),
      ),
      child: child,
    );
  }
}

/// Mở màn mới bằng hiệu ứng phóng to + hiện dần từ giữa (dùng cho màn chụp).
Route<T> zoomRoute<T>(WidgetBuilder builder) => PageRouteBuilder<T>(
  transitionDuration: const Duration(milliseconds: 320),
  reverseTransitionDuration: const Duration(milliseconds: 240),
  pageBuilder: (context, _, _) => builder(context),
  transitionsBuilder: (context, anim, _, child) {
    final a = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: a,
      child: ScaleTransition(
        scale: Tween(begin: 0.85, end: 1.0).animate(a),
        alignment: Alignment.bottomCenter,
        child: child,
      ),
    );
  },
);

/// Rung ngang khi [trigger] đổi sang true (trả lời sai).
class Shake extends StatelessWidget {
  const Shake({super.key, required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(active),
      tween: Tween(begin: 0, end: active ? 1 : 0),
      duration: const Duration(milliseconds: 420),
      builder: (context, t, child) {
        // 3 lần rung, nhỏ dần.
        final dx = active ? 10 * (1 - t) * _wave(t) : 0.0;
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: child,
    );
  }

  static double _wave(double t) {
    final x = (t * 6) % 2;
    return x < 1 ? x * 2 - 1 : 3 - x * 2;
  }
}

/// Nảy lên một chút khi [active] đổi sang true (trả lời đúng).
class Pop extends StatelessWidget {
  const Pop({super.key, required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(active),
      tween: Tween(begin: 0, end: active ? 1 : 0),
      duration: const Duration(milliseconds: 380),
      builder: (context, t, child) => Transform.scale(
        scale: active ? 1 + 0.08 * Curves.easeOut.transform(1 - (2 * t - 1).abs()) : 1,
        child: child,
      ),
      child: child,
    );
  }
}
