import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/language.dart';
import '../data/word.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

/// Kết quả nhận diện: tên đồ vật bằng tiếng Việt và các ngôn ngữ đã chọn.
class ResultScreen extends StatelessWidget {
  const ResultScreen({super.key, required this.word, this.confidence = 0.94, this.imagePath});

  final Word word;
  final double confidence;

  /// Ảnh đã chụp (trong thư mục ảnh của app), lưu kèm từ khi bấm "Lưu vào sổ".
  final String? imagePath;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final saved = state.isSaved(word);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
      backgroundColor: const Color(0xFF111A23),
      body: Column(children: [
        // Ảnh đã chụp (chưa có ảnh thì hiện emoji trên nền)
        Expanded(
          flex: 4,
          child: Stack(children: [
            if (imagePath != null)
              Positioned.fill(child: Image.file(File(imagePath!), fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox()))
            else
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2E4053), Color(0xFF111A23)]),
              ),
              alignment: Alignment.center,
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(border: Border.all(color: Brand.teal, width: 3), borderRadius: BorderRadius.circular(24)),
                alignment: Alignment.center,
                child: Text(word.emoji, style: const TextStyle(fontSize: 100)),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(children: [
                  IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded, color: Colors.white), tooltip: 'Đóng'),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: Brand.teal, borderRadius: BorderRadius.circular(20)),
                    child: Text('Độ chính xác ${(confidence * 100).round()}%', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 8),
                ]),
              ),
            ),
          ]),
        ),
        // Thẻ kết quả
        Expanded(
          flex: 7,
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(color: Theme.of(context).scaffoldBackgroundColor, borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 10, 20, 16), children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: const Color(0xFFD0D7E1), borderRadius: BorderRadius.circular(2)))),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: Text(word.vi, key: const Key('result-vi'), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Brand.ink))),
                IconButton.filledTonal(onPressed: () => comingSoon(context, 'Phát âm'), icon: const Icon(Icons.volume_up_rounded), tooltip: 'Nghe'),
              ]),
              Text(word.translated ? 'Tiếng Việt' : 'Nhãn tiếng Anh · chưa có bản dịch', key: const Key('result-sub'), style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 14),
              Card(
                child: Column(children: [
                  for (final (i, code) in state.langs.indexed) ...[
                    if (i > 0) const Divider(height: 1, indent: 64),
                    _TermRow(lang: languageOf(code), term: word.terms[code]),
                  ],
                ]),
              ),
              if (word.example != null && state.langs.contains('en')) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Brand.blue.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(16)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.format_quote_rounded, color: Brand.blue),
                    const SizedBox(width: 8),
                    Expanded(child: Text(word.example!, style: const TextStyle(fontStyle: FontStyle.italic, color: Brand.ink))),
                  ]),
                ),
              ],
              const SizedBox(height: 14),
              const Text('Không đúng? Chọn tên khác', style: TextStyle(fontWeight: FontWeight.w600, color: Brand.ink)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                for (final a in word.alternatives) ActionChip(label: Text(state.dict.lookup(a).vi), onPressed: () => comingSoon(context, 'Đổi kết quả')),
              ]),
            ]),
          ),
        ),
        Container(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Row(children: [
                Expanded(
                  child: OutlinedButton.icon(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.refresh_rounded), label: const Text('Chụp lại')),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('save-word'),
                    onPressed: () {
                      final added = state.save(word, imagePath: imagePath);
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(SnackBar(content: Text(added ? 'Đã lưu "${word.vi}" vào sổ từ' : 'Từ này đã có trong sổ')));
                    },
                    icon: Icon(saved ? Icons.bookmark_added_rounded : Icons.bookmark_add_rounded),
                    label: Text(saved ? 'Đã lưu' : 'Lưu vào sổ'),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ]),
      ),
    );
  }
}

class _TermRow extends StatelessWidget {
  const _TermRow({required this.lang, required this.term});

  final Language lang;
  final Term? term;

  @override
  Widget build(BuildContext context) {
    final term = this.term;
    if (term == null) {
      return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: CircleAvatar(radius: 18, backgroundColor: lang.color.withValues(alpha: 0.12), child: Text(lang.short, style: TextStyle(color: lang.color, fontWeight: FontWeight.w800, fontSize: 12))),
        title: const Text('Chưa có bản dịch', style: TextStyle(fontStyle: FontStyle.italic, color: Colors.black45)),
        subtitle: Text(lang.name),
      );
    }
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: CircleAvatar(radius: 18, backgroundColor: lang.color.withValues(alpha: 0.12), child: Text(lang.short, style: TextStyle(color: lang.color, fontWeight: FontWeight.w800, fontSize: 12))),
      title: Text(term.text, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Brand.ink)),
      subtitle: Text([lang.name, ?term.reading].join(' · ')),
      trailing: IconButton(onPressed: () => comingSoon(context, 'Phát âm'), icon: const Icon(Icons.volume_up_rounded), color: Brand.teal, tooltip: 'Nghe ${lang.name}'),
    );
  }
}
