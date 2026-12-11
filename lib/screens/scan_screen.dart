import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/language.dart';
import '../data/repository.dart';
import '../data/word.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'history_screen.dart';
import 'language_screen.dart';
import 'result_screen.dart';

/// Màn quét (màn chính). TẠM THỜI chưa mở camera thật (làm ở Giai đoạn 2):
/// khung giữa lần lượt hiện đồ vật trong từ điển, bấm chụp sẽ ghi một lần quét
/// vào lịch sử rồi mở kết quả của đồ vật đó.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  int _i = 0;
  bool _flash = false;

  Word _current(AppState state) {
    final words = state.dict.words;
    return words[_i % words.length];
  }

  void _capture() {
    final state = AppScope.read(context);
    // Lấy giá trị trước khi tăng _i: builder của route chạy sau setState.
    final w = _current(state);
    final confidence = 0.94 - (_i % 4) * 0.07;
    final scan = state.recordScan(w.id, confidence, candidates: [
      Candidate(w.id, confidence),
      for (final (k, a) in w.alternatives.indexed) Candidate(a, confidence * (0.6 - k * 0.1)),
    ]);
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ResultScreen(word: w, confidence: scan.confidence)));
    setState(() => _i++);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF263544), Color(0xFF111A23)]),
      ),
      child: SafeArea(
        child: Column(children: [
          // Thanh trên: ngôn ngữ đang chọn + đèn flash + đổi camera
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
            child: Row(children: [
              Expanded(
                child: InkWell(
                  key: const Key('scan-langs'),
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LanguageScreen())),
                  child: Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final c in state.langs) LangChip(languageOf(c), dark: true),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(20)),
                      child: const Icon(Icons.add_rounded, size: 18, color: Colors.white),
                    ),
                  ]),
                ),
              ),
              IconButton(
                tooltip: 'Đèn flash',
                onPressed: () => setState(() => _flash = !_flash),
                icon: Icon(_flash ? Icons.flash_on_rounded : Icons.flash_off_rounded, color: Colors.white),
              ),
              IconButton(
                tooltip: 'Đổi camera',
                onPressed: () => comingSoon(context, 'Đổi camera'),
                icon: const Icon(Icons.cameraswitch_rounded, color: Colors.white),
              ),
            ]),
          ),
          // Khung ngắm
          Expanded(
            child: Center(
              child: SizedBox(
                width: 260,
                height: 260,
                child: Stack(alignment: Alignment.center, children: [
                  Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.04)),
                  ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: Text(_current(state).emoji, key: ValueKey(_current(state).id), style: const TextStyle(fontSize: 110)),
                  ),
                  const Positioned.fill(child: CustomPaint(painter: ScanFramePainter(stroke: 5, arm: 42))),
                ]),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(20)),
            child: const Text('Đưa đồ vật vào khung rồi bấm chụp', style: TextStyle(color: Colors.white)),
          ),
          const SizedBox(height: 24),
          // Hàng nút chụp
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 0, 32, 24),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              _RoundButton(icon: Icons.photo_library_rounded, label: 'Thư viện', onTap: () => comingSoon(context, 'Chọn ảnh từ thư viện')),
              GestureDetector(
                key: const Key('shutter'),
                onTap: _capture,
                child: Container(
                  width: 84,
                  height: 84,
                  padding: const EdgeInsets.all(5),
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: Brand.gradient),
                  child: Container(
                    decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: const Color(0xFF111A23), width: 3)),
                  ),
                ),
              ),
              _RoundButton(key: const Key('open-history'), icon: Icons.history_rounded, label: 'Lịch sử', onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HistoryScreen()))),
            ]),
          ),
        ]),
      ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({super.key, required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Material(
        color: Colors.white.withValues(alpha: 0.14),
        shape: const CircleBorder(),
        child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: Padding(padding: const EdgeInsets.all(14), child: Icon(icon, color: Colors.white))),
      ),
      const SizedBox(height: 6),
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
    ]);
  }
}
