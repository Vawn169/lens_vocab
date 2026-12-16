import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../widgets/common.dart';
import 'language_screen.dart';

class _Slide {
  const _Slide(this.icon, this.title, this.body);

  final IconData icon;
  final String title;
  final String body;
}

const _slides = [
  _Slide(Icons.center_focus_strong_rounded, 'Chụp đồ vật', 'Hướng camera vào bất kỳ đồ vật nào quanh bạn: cái cốc, quả táo, chiếc ghế…'),
  _Slide(Icons.translate_rounded, 'Thấy tên bằng nhiều thứ tiếng', 'App nhận ra đồ vật và hiện tên bằng tiếng Anh, Nhật, Hàn, Trung, Pháp… kèm phát âm.'),
  _Slide(Icons.auto_stories_rounded, 'Lưu và ôn tập', 'Lưu từ vào sổ tay, ôn lại bằng trò đố vui với chính ảnh bạn đã chụp.'),
];

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _page = PageController();
  int _index = 0;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _next() {
    if (_index < _slides.length - 1) {
      _page.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    } else {
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const LanguageScreen(firstRun: true)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = _index == _slides.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
            child: Row(children: [
              const AppLogo(size: 40),
              const SizedBox(width: 10),
              Text('LensVocab', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: context.ink)),
              const Spacer(),
              if (!last)
                TextButton(
                  onPressed: () => _page.animateToPage(_slides.length - 1, duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
                  child: const Text('Bỏ qua'),
                ),
            ]),
          ),
          Expanded(
            child: PageView.builder(
              controller: _page,
              itemCount: _slides.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) => _SlideView(_slides[i], first: i == 0),
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < _slides.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: i == _index ? 24 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: i == _index ? Brand.teal : Brand.teal.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(key: const Key('onboarding-next'), onPressed: _next, child: Text(last ? 'Bắt đầu' : 'Tiếp tục')),
            ),
          ),
        ]),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView(this.slide, {this.first = false});

  final _Slide slide;
  final bool first;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          width: 240,
          height: 240,
          decoration: BoxDecoration(gradient: Brand.gradient, borderRadius: BorderRadius.circular(48), boxShadow: [
            BoxShadow(color: Brand.blue.withValues(alpha: 0.25), blurRadius: 30, offset: const Offset(0, 14)),
          ]),
          child: Stack(alignment: Alignment.center, children: [
            const SizedBox(width: 170, height: 170, child: CustomPaint(painter: ScanFramePainter(stroke: 6, arm: 40))),
            Icon(slide.icon, size: 84, color: Colors.white),
            if (first) ...[
              const Positioned(top: 18, left: 16, child: _FloatLabel('cái cốc')),
              const Positioned(top: 40, right: 12, child: _FloatLabel('cup')),
              const Positioned(bottom: 34, left: 10, child: _FloatLabel('カップ')),
              const Positioned(bottom: 16, right: 18, child: _FloatLabel('tasse')),
            ],
          ]),
        ),
        const SizedBox(height: 40),
        Text(slide.title, textAlign: TextAlign.center, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: context.ink)),
        const SizedBox(height: 12),
        Text(slide.body, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, height: 1.45, color: context.ink.withValues(alpha: 0.7))),
      ]),
    );
  }
}

class _FloatLabel extends StatelessWidget {
  const _FloatLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(12), boxShadow: [
        BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 8, offset: const Offset(0, 3)),
      ]),
      child: Text(text, style: TextStyle(fontWeight: FontWeight.w700, color: context.ink, fontSize: 13)),
    );
  }
}
