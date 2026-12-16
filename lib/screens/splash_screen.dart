import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/language.dart';
import '../widgets/common.dart';

/// Màn chờ khi mở app (Văn yêu cầu 16/12/2026: lúc load phải sinh động, đẹp mắt).
///
/// App vẽ màn này ngay, còn từ điển, sổ từ, ảnh và AI trực tuyến nạp song song phía sau.
/// Nạp xong (và đã chạy hết hiệu ứng mở đầu [minShow]) thì mờ dần sang app chính.
class Bootstrap extends StatefulWidget {
  const Bootstrap({
    super.key,
    required this.load,
    required this.builder,
    this.minShow = const Duration(milliseconds: 1800),
  });

  /// Nạp dữ liệu; gọi `step` để báo đang làm gì (hiện dưới màn chờ).
  final Future<Object> Function(void Function(String step) step) load;

  /// Dựng app chính từ kết quả nạp.
  final Widget Function(Object loaded) builder;

  /// Màn chờ hiện tối thiểu bấy lâu để hiệu ứng mở đầu chạy trọn (bỏ qua nếu máy tắt
  /// hiệu ứng chuyển động).
  final Duration minShow;

  @override
  State<Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<Bootstrap> {
  final _step = ValueNotifier<String>('Đang khởi động…');
  Object? _loaded;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() => _error = null);
    final watch = Stopwatch()..start();
    try {
      final reduce = WidgetsBinding
          .instance.platformDispatcher.accessibilityFeatures.disableAnimations;
      final min = Future<void>.delayed(reduce ? Duration.zero : widget.minShow);
      final loaded = await widget.load((s) => _step.value = s);
      debugPrint('[khoi-dong] nap xong ${watch.elapsedMilliseconds}ms');
      _step.value = 'Sẵn sàng!';
      await min;
      if (mounted) setState(() => _loaded = loaded);
    } on Object catch (e, st) {
      debugPrint('[khoi-dong] loi: $e\n$st');
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  void dispose() {
    _step.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loaded = _loaded;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 500),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: loaded != null
          ? KeyedSubtree(key: const ValueKey('main-app-root'), child: widget.builder(loaded))
          : MaterialApp(
              key: const ValueKey('splash-app'),
              debugShowCheckedModeBanner: false,
              home: SplashView(
                step: _step,
                error: _error == null ? null : 'Không mở được dữ liệu. Thử lại nhé.',
                onRetry: _start,
              ),
            ),
    );
  }
}

/// Lời chào bằng các thứ tiếng app dạy, bay quanh logo.
const _hellos = [
  ('en', 'Hello'),
  ('ja', 'こんにちは'),
  ('ko', '안녕하세요'),
  ('zh', '你好'),
  ('fr', 'Bonjour'),
  ('de', 'Hallo'),
  ('es', 'Hola'),
];

/// Hình màn chờ: nền tối có đốm sáng trôi, logo bật ra trong khung ngắm, vạch quét chạy qua,
/// lời chào 7 thứ tiếng xoay quanh, tên app hiện từng chữ, dòng trạng thái ở dưới.
class SplashView extends StatefulWidget {
  const SplashView({super.key, required this.step, this.error, this.onRetry});

  final ValueListenable<String> step;
  final String? error;
  final VoidCallback? onRetry;

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView> with TickerProviderStateMixin {
  /// Hiệu ứng mở đầu (chạy 1 lần).
  late final _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..forward();

  /// Chuyển động lặp: xoay, vạch quét, đốm sáng, chấm chờ.
  late final _loop = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();

  @override
  void dispose() {
    _intro.dispose();
    _loop.dispose();
    super.dispose();
  }

  Animation<double> _part(double from, double to, [Curve curve = Curves.easeOutCubic]) =>
      CurvedAnimation(parent: _intro, curve: Interval(from, to, curve: curve));

  @override
  Widget build(BuildContext context) {
    final logoIn = _part(0, 0.45, Curves.elasticOut);
    final frameIn = _part(0.1, 0.5);
    final ringIn = _part(0.3, 0.8);
    final titleIn = _part(0.45, 0.85);
    final footIn = _part(0.7, 1);
    const title = 'LensVocab';

    return Scaffold(
      key: const Key('splash'),
      backgroundColor: const Color(0xFF0F1A24),
      body: AnimatedBuilder(
        animation: Listenable.merge([_intro, _loop]),
        builder: (context, _) {
          final t = _loop.value * 2 * pi;
          return Stack(
            fit: StackFit.expand,
            children: [
              // Nền: chuyển màu nhẹ + 3 đốm sáng trôi chậm.
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF0F1A24), Color(0xFF12314A), Color(0xFF0E2A2A)],
                  ),
                ),
              ),
              _Glow(
                align: Alignment(-0.8 + 0.25 * sin(t), -0.7 + 0.15 * cos(t)),
                color: Brand.teal,
                size: 320,
              ),
              _Glow(
                align: Alignment(0.9 + 0.2 * cos(t), 0.6 + 0.2 * sin(t)),
                color: Brand.blue,
                size: 360,
              ),
              _Glow(
                align: Alignment(0.2 * sin(2 * t), 0.15),
                color: Brand.orange,
                size: 180,
                alpha: 0.12,
              ),
              SafeArea(
                child: Column(
                  children: [
                    const Spacer(flex: 3),
                    // Logo + khung ngắm + lời chào xoay quanh.
                    SizedBox(
                      width: 320,
                      height: 320,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          for (var i = 0; i < _hellos.length; i++)
                            _hello(i, t, ringIn.value),
                          Opacity(
                            opacity: frameIn.value,
                            child: Transform.scale(
                              scale: 1.6 - 0.6 * frameIn.value,
                              child: const SizedBox(
                                width: 170,
                                height: 170,
                                child: CustomPaint(
                                  painter: ScanFramePainter(stroke: 5, arm: 34),
                                ),
                              ),
                            ),
                          ),
                          Transform.scale(
                            scale: logoIn.value,
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(34),
                                boxShadow: [
                                  BoxShadow(
                                    color: Brand.teal.withValues(
                                      alpha: 0.35 + 0.15 * sin(3 * t),
                                    ),
                                    blurRadius: 40,
                                    spreadRadius: 4,
                                  ),
                                ],
                              ),
                              child: const AppLogo(size: 120),
                            ),
                          ),
                          // Vạch quét chạy lên xuống qua logo.
                          if (frameIn.value > 0.9)
                            Transform.translate(
                              offset: Offset(0, 70 * sin(2 * t)),
                              child: Container(
                                width: 150,
                                height: 3,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(2),
                                  gradient: LinearGradient(
                                    colors: [
                                      Brand.teal.withValues(alpha: 0),
                                      Brand.teal,
                                      Brand.teal.withValues(alpha: 0),
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Brand.teal.withValues(alpha: 0.8),
                                      blurRadius: 12,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Tên app hiện từng chữ.
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < title.length; i++)
                          _letter(title[i], i, title.length, titleIn.value),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Opacity(
                      opacity: titleIn.value,
                      child: const Text(
                        'Chụp đồ vật · Học 7 thứ tiếng',
                        style: TextStyle(color: Colors.white70, fontSize: 16),
                      ),
                    ),
                    const Spacer(flex: 2),
                    Opacity(
                      opacity: footIn.value,
                      child: widget.error == null ? _status(t) : _errorBox(),
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Một lời chào trên vòng quanh logo: lần lượt bật ra, rồi cả vòng xoay chậm.
  Widget _hello(int i, double t, double ringIn) {
    final n = _hellos.length;
    final show = ((ringIn * (n + 2)) - i).clamp(0.0, 1.0);
    if (show == 0) return const SizedBox.shrink();
    final (code, text) = _hellos[i];
    final a = -pi / 2 + i * 2 * pi / n + t / 3;
    final r = 118 + 10 * (1 - show) + 4 * sin(t * 2 + i);
    final color = languageOf(code).color;
    return Transform.translate(
      offset: Offset(r * cos(a), r * sin(a)),
      child: Opacity(
        opacity: show,
        child: Transform.scale(
          scale: Curves.easeOutBack.transform(show),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 10),
              ],
            ),
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _letter(String c, int i, int n, double v) {
    final x = ((v * (n + 3)) - i).clamp(0.0, 3.0) / 3;
    return Opacity(
      opacity: x,
      child: Transform.translate(
        offset: Offset(0, 18 * (1 - Curves.easeOutBack.transform(x))),
        child: Text(
          c,
          style: TextStyle(
            fontSize: 38,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.5,
            color: i < 4 ? Brand.teal : Colors.white,
          ),
        ),
      ),
    );
  }

  /// Dòng trạng thái và 3 chấm nhảy.
  Widget _status(double t) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: 9,
                height: 9,
                transform: Matrix4.translationValues(
                  0,
                  -6 * max(0, sin(t * 6 - i * 0.8)),
                  0,
                ),
                decoration: BoxDecoration(
                  color: [Brand.teal, Brand.blue, Brand.orange][i],
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        ValueListenableBuilder(
          valueListenable: widget.step,
          builder: (_, s, _) => AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Text(
              s,
              key: ValueKey(s),
              style: const TextStyle(color: Colors.white60),
            ),
          ),
        ),
      ],
    );
  }

  Widget _errorBox() {
    return Column(
      children: [
        Text(
          widget.error!,
          key: const Key('splash-error'),
          style: const TextStyle(color: Colors.white),
        ),
        const SizedBox(height: 10),
        FilledButton(
          key: const Key('splash-retry'),
          onPressed: widget.onRetry,
          child: const Text('Thử lại'),
        ),
      ],
    );
  }
}

/// Đốm sáng mờ trên nền.
class _Glow extends StatelessWidget {
  const _Glow({
    required this.align,
    required this.color,
    required this.size,
    this.alpha = 0.22,
  });

  final Alignment align;
  final Color color;
  final double size;
  final double alpha;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: align,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color.withValues(alpha: alpha), color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}
