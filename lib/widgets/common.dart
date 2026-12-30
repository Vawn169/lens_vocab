import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/language.dart';
import '../data/photos.dart';
import '../data/word.dart';
import '../services/speech.dart';
import '../services/vision.dart';

/// Ô vuông bo góc chứa hình đồ vật: ảnh người dùng chụp nếu có, không thì ảnh thật
/// gói sẵn trong app (assets/photos), cuối cùng mới tới emoji.
class ObjectThumb extends StatelessWidget {
  const ObjectThumb(this.word, {super.key, this.imagePath, this.size = 64, this.radius = 16});

  final Word word;
  final String? imagePath;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final path = imagePath;
    if (path != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.file(
          File(path),
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
          errorBuilder: (_, _, _) => _bundled(context),
        ),
      );
    }
    return _bundled(context);
  }

  Widget _bundled(BuildContext context) {
    final asset = bundledPhoto(word.id);
    if (asset == null) return _emoji();
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.asset(
        asset,
        key: Key('photo-${word.id}'),
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
        errorBuilder: (_, _, _) => _emoji(),
      ),
    );
  }

  Widget _emoji() {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Brand.teal.withValues(alpha: 0.14), Brand.blue.withValues(alpha: 0.18)],
        ),
      ),
      alignment: Alignment.center,
      child: Text(word.emoji, style: TextStyle(fontSize: size * 0.5)),
    );
  }
}

/// Nhãn ngôn ngữ nhỏ có chấm màu.
class LangChip extends StatelessWidget {
  const LangChip(this.lang, {super.key, this.dark = false});

  final Language lang;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: dark ? Colors.black.withValues(alpha: 0.35) : lang.color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: lang.color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            lang.short,
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: dark ? Colors.white : lang.color),
          ),
        ],
      ),
    );
  }
}

/// Logo app (lấy từ icon đã thiết kế).
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 88});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.26),
      child: Image.asset('assets/logo.png', width: size, height: size, fit: BoxFit.cover),
    );
  }
}

/// Thông báo cho các nút chưa làm chức năng thật.
void comingSoon(BuildContext context, String what) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$what sẽ làm ở bước sau')));
}

/// Vẽ 4 góc khung ngắm.
class ScanFramePainter extends CustomPainter {
  const ScanFramePainter({this.color = Colors.white, this.stroke = 5, this.arm = 36});

  final Color color;
  final double stroke;
  final double arm;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = stroke
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const r = 18.0;
    final w = size.width, h = size.height;
    final corners = [
      Path()
        ..moveTo(0, arm)
        ..lineTo(0, r)
        ..arcToPoint(const Offset(r, 0), radius: const Radius.circular(r))
        ..lineTo(arm, 0),
      Path()
        ..moveTo(w - arm, 0)
        ..lineTo(w - r, 0)
        ..arcToPoint(Offset(w, r), radius: const Radius.circular(r))
        ..lineTo(w, arm),
      Path()
        ..moveTo(w, h - arm)
        ..lineTo(w, h - r)
        ..arcToPoint(Offset(w - r, h), radius: const Radius.circular(r))
        ..lineTo(w - arm, h),
      Path()
        ..moveTo(arm, h)
        ..lineTo(r, h)
        ..arcToPoint(Offset(0, h - r), radius: const Radius.circular(r))
        ..lineTo(0, h - arm),
    ];
    for (final c in corners) {
      canvas.drawPath(c, p);
    }
  }

  @override
  bool shouldRepaint(covariant ScanFramePainter old) => old.color != color || old.stroke != stroke || old.arm != arm;
}

/// Câu ví dụ theo các ngôn ngữ đang học [langs], kèm bản dịch tiếng Việt (CN 12).
/// Từ chưa có câu ở các tiếng đó (từ AI lưu từ trước) thì hiện câu tiếng Anh, ghi rõ là tiếng Anh.
class ExampleCard extends StatelessWidget {
  const ExampleCard(this.word, {super.key, required this.langs});

  final Word word;
  final List<String> langs;

  @override
  Widget build(BuildContext context) {
    final found = [
      for (final l in langs)
        if (word.exampleIn(l) case final t?) (l, t),
    ];
    final fallback = found.isEmpty;
    final lines = fallback ? [('en', Term(word.example ?? ''))] : found;
    return Container(
      key: const Key('example-card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Brand.blue.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(16)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.format_quote_rounded, color: Brand.blue),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (fallback)
                  Text('Ví dụ tiếng Anh', key: const Key('example-fallback'), style: TextStyle(fontSize: 12, color: context.muted)),
                for (final (i, (lang, t)) in lines.indexed) ...[
                  if (i > 0) const SizedBox(height: 10),
                  if (lines.length > 1)
                    Text(
                      languageOf(lang).name,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: context.muted),
                    ),
                  Text(
                    t.text,
                    key: Key('example-$lang'),
                    style: TextStyle(fontStyle: FontStyle.italic, fontWeight: FontWeight.w600, color: context.ink),
                  ),
                  if (t.reading != null) Text(t.reading!, style: TextStyle(fontSize: 13, color: context.muted)),
                ],
                if (word.exampleVi != null) ...[SizedBox(height: lines.length > 1 ? 10 : 4), Text(word.exampleVi!, style: TextStyle(color: context.muted))],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tên ngôn ngữ để hiển thị (gồm cả tiếng Việt).
String langName(String code) => code == 'vi' ? 'Tiếng Việt' : languageOf(code).name;

/// Phát âm [text] bằng giọng của [lang] (CN 10). Nếu máy chưa có giọng đọc ngôn ngữ đó thì
/// không im lặng: hiện hướng dẫn cài. [quiet] = tự đọc khi mở màn hình: chỉ báo bằng thanh
/// thông báo nhỏ có nút "Cách cài" thay vì hộp thoại.
Future<TtsOutcome> speakText(BuildContext context, String text, String lang, {bool quiet = false}) async {
  final services = ServicesScope.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final outcome = await services.tts.speak(text, lang);
  if (!context.mounted) return outcome;
  switch (outcome) {
    case TtsOutcome.ok:
      break;
    case TtsOutcome.missingVoice:
      if (quiet) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text('Máy chưa có giọng đọc ${langName(lang)}'),
            action: SnackBarAction(label: 'Cách cài', onPressed: () => showMissingVoiceDialog(context, lang)),
          ));
      } else {
        await showMissingVoiceDialog(context, lang);
      }
    case TtsOutcome.error:
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Không phát âm được. Kiểm tra âm lượng và thử lại.')));
  }
  return outcome;
}

/// Hướng dẫn tải giọng đọc còn thiếu (thường gặp với tiếng Nhật, Hàn, Trung).
Future<void> showMissingVoiceDialog(BuildContext context, String lang) {
  final services = ServicesScope.of(context);
  final name = langName(lang);
  return showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      key: const Key('missing-voice'),
      icon: const Icon(Icons.record_voice_over_rounded),
      title: Text('Máy chưa có giọng đọc $name'),
      content: Text(
        'Để nghe phát âm $name, hãy tải giọng đọc về máy (chỉ cần làm một lần, sau đó đọc được khi không có mạng):\n\n'
        '1. Bấm "Mở cài đặt giọng đọc" bên dưới.\n'
        '2. Chọn công cụ Google (biểu tượng bánh răng) → Cài đặt dữ liệu giọng nói.\n'
        '3. Chọn $name rồi bấm tải xuống.\n\n'
        'Tên mục có thể khác một chút tùy hãng điện thoại.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Để sau')),
        FilledButton(
          key: const Key('open-tts-settings'),
          onPressed: () {
            Navigator.pop(c);
            services.settings.openTtsSettings();
          },
          child: const Text('Mở cài đặt giọng đọc'),
        ),
      ],
    ),
  );
}
