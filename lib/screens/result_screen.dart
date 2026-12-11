import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/dictionary.dart';
import '../data/language.dart';
import '../data/repository.dart';
import '../data/word.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'speak_screen.dart';

/// Kết quả nhận diện: tên đồ vật bằng tiếng Việt và các ngôn ngữ đã chọn (kèm phiên âm),
/// câu ví dụ, và chọn lại tên khi máy đoán sai.
class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.word, this.confidence, this.imagePath, this.candidates = const [], this.scan});

  /// Mở từ một lần quét (màn Quét hoặc Lịch sử).
  factory ResultScreen.fromScan(ScanRecord scan, Dictionary dict, {Key? key}) =>
      ResultScreen(key: key, word: dict.lookup(scan.label), confidence: scan.confidence, imagePath: scan.imagePath, candidates: scan.candidates, scan: scan);

  final Word word;

  /// Độ tin cậy của [word]; null = người dùng tự chọn.
  final double? confidence;

  /// Ảnh đã chụp (trong thư mục ảnh của app), lưu kèm từ khi bấm "Lưu vào sổ".
  final String? imagePath;

  /// Các nhãn máy đoán, giảm dần theo độ tin cậy (tối đa 5).
  final List<Candidate> candidates;

  /// Lần quét tương ứng, để ghi lại tên người dùng chọn.
  final ScanRecord? scan;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  late Word _word = widget.word;
  late double? _confidence = _confOf(widget.word.id) ?? widget.confidence;

  /// Từ đã bấm Lưu trong lần mở này: bấm lại không tăng số lần gặp nữa.
  final _savedHere = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _autoSpeak());
  }

  /// CN 10: "Tự động đọc" — đọc tên theo ngôn ngữ học đầu tiên.
  void _autoSpeak() {
    if (!mounted) return;
    final state = AppScope.read(context);
    final w = _word;
    if (!state.autoSpeak || !w.translated) return;
    final lang = state.langs.first;
    final term = w.terms[lang];
    if (term != null) speakText(context, term.text, lang, quiet: true);
  }

  double? _confOf(String label) {
    for (final c in widget.candidates) {
      if (c.label.toLowerCase() == label.toLowerCase()) return c.confidence;
    }
    return null;
  }

  void _choose(Word w) {
    final state = AppScope.read(context);
    setState(() {
      _word = w;
      _confidence = _confOf(w.id);
    });
    if (widget.scan case final scan?) state.relabelScan(scan, w.id);
    _autoSpeak();
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  void _save(AppState state) {
    final w = _word;
    if (_savedHere.contains(w.id)) {
      _snack('Từ này đã có trong sổ');
      return;
    }
    _savedHere.add(w.id);
    final added = state.save(w, imagePath: widget.imagePath);
    _snack(added ? 'Đã lưu "${w.vi}" vào sổ từ' : 'Từ này đã có trong sổ · đã gặp ${state.savedOf(w)?.seen ?? 1} lần');
  }

  Future<void> _searchOther(AppState state) async {
    final w = await showModalBottomSheet<Word>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _DictionaryPicker(dict: state.dict, lang: state.langs.first),
    );
    if (w != null && mounted) _choose(w);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final word = _word;
    final saved = state.savedOf(word);
    final imagePath = widget.imagePath;

    // Gợi ý chọn lại: các nhãn máy đoán (trừ nhãn đang chọn) rồi tới nhãn gần giống trong từ điển.
    final others = <(Word, double?)>[];
    final seen = {word.id.toLowerCase()};
    for (final c in widget.candidates) {
      if (seen.add(c.label.toLowerCase())) others.add((state.dict.lookup(c.label), c.confidence));
    }
    for (final a in word.alternatives) {
      if (seen.add(a.toLowerCase())) others.add((state.dict.lookup(a), null));
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF111A23),
        body: Column(
          children: [
            // Ảnh đã chụp (chưa có ảnh thì hiện emoji trên nền)
            Expanded(
              flex: 4,
              child: Stack(
                children: [
                  if (imagePath != null)
                    Positioned.fill(
                      child: Image.file(File(imagePath), fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox()),
                    )
                  else
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2E4053), Color(0xFF111A23)]),
                      ),
                      alignment: Alignment.center,
                      child: Container(
                        width: 170,
                        height: 170,
                        decoration: BoxDecoration(
                          border: Border.all(color: Brand.teal, width: 3),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        alignment: Alignment.center,
                        child: Text(word.emoji, style: const TextStyle(fontSize: 100)),
                      ),
                    ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.close_rounded, color: Colors.white),
                            tooltip: 'Đóng',
                            style: IconButton.styleFrom(backgroundColor: Colors.black26),
                          ),
                          const Spacer(),
                          Container(
                            key: const Key('result-confidence'),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: _confidence == null ? Brand.blue : Brand.teal, borderRadius: BorderRadius.circular(20)),
                            child: Text(
                              _confidence == null ? 'Bạn đã chọn' : 'Độ chính xác ${(_confidence! * 100).round()}%',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Thẻ kết quả
            Expanded(
              flex: 7,
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: ListView(
                  key: const Key('result-list'),
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(color: const Color(0xFFD0D7E1), borderRadius: BorderRadius.circular(2)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            word.vi,
                            key: const Key('result-vi'),
                            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Brand.ink),
                          ),
                        ),
                        IconButton.filledTonal(
                          key: const Key('speak-vi'),
                          onPressed: () => speakText(context, word.vi, word.translated ? 'vi' : 'en'),
                          icon: const Icon(Icons.volume_up_rounded),
                          tooltip: 'Nghe',
                        ),
                      ],
                    ),
                    Text(
                      word.translated ? 'Tiếng Việt · ${state.dict.topicName(word.topic)}' : 'Nhãn tiếng Anh · chưa có bản dịch',
                      key: const Key('result-sub'),
                      style: const TextStyle(color: Colors.black54),
                    ),
                    const SizedBox(height: 14),
                    Card(
                      child: Column(
                        children: [
                          for (final (i, code) in state.langs.indexed) ...[
                            if (i > 0) const Divider(height: 1, indent: 64),
                            _TermRow(word: word, lang: languageOf(code), term: word.terms[code]),
                          ],
                        ],
                      ),
                    ),
                    if (word.example != null) ...[const SizedBox(height: 14), ExampleCard(word)],
                    const SizedBox(height: 14),
                    const Text(
                      'Không đúng? Chọn tên khác',
                      style: TextStyle(fontWeight: FontWeight.w600, color: Brand.ink),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final (w, conf) in others)
                          ActionChip(
                            key: Key('alt-${w.id}'),
                            label: Text(conf == null ? w.vi : '${w.vi} · ${(conf * 100).round()}%'),
                            onPressed: () => _choose(w),
                          ),
                        ActionChip(
                          key: const Key('alt-search'),
                          avatar: const Icon(Icons.search_rounded, size: 18),
                          label: const Text('Tìm trong từ điển'),
                          onPressed: () => _searchOther(state),
                        ),
                      ],
                    ),
                    if (saved != null && imagePath != null && saved.imagePath != imagePath) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          key: const Key('use-this-photo'),
                          onPressed: () {
                            state.replacePhoto(word, imagePath);
                            _snack('Đã đổi ảnh của "${word.vi}" trong sổ từ');
                          },
                          icon: const Icon(Icons.photo_camera_back_rounded),
                          label: const Text('Dùng ảnh này cho sổ từ'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Container(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Chụp lại'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          key: const Key('save-word'),
                          onPressed: () => _save(state),
                          icon: Icon(saved != null ? Icons.bookmark_added_rounded : Icons.bookmark_add_rounded),
                          label: Text(saved != null ? 'Đã lưu' : 'Lưu vào sổ'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TermRow extends StatelessWidget {
  const _TermRow({required this.word, required this.lang, required this.term});

  final Word word;
  final Language lang;
  final Term? term;

  @override
  Widget build(BuildContext context) {
    final term = this.term;
    final avatar = CircleAvatar(
      radius: 18,
      backgroundColor: lang.color.withValues(alpha: 0.12),
      child: Text(
        lang.short,
        style: TextStyle(color: lang.color, fontWeight: FontWeight.w800, fontSize: 12),
      ),
    );
    if (term == null) {
      return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: avatar,
        title: const Text(
          'Chưa có bản dịch',
          style: TextStyle(fontStyle: FontStyle.italic, color: Colors.black45),
        ),
        subtitle: Text(lang.name),
      );
    }
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: avatar,
      title: Text(
        term.text,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Brand.ink),
      ),
      subtitle: Text([lang.name, ?term.reading].join(' · ')),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: Key('practice-${lang.code}'),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SpeakScreen(word: word, lang: lang.code))),
            icon: const Icon(Icons.mic_none_rounded),
            color: Brand.blue,
            tooltip: 'Luyện nói ${lang.name}',
          ),
          IconButton(
            key: Key('speak-${lang.code}'),
            onPressed: () => speakText(context, term.text, lang.code),
            icon: const Icon(Icons.volume_up_rounded),
            color: Brand.teal,
            tooltip: 'Nghe ${lang.name}',
          ),
        ],
      ),
    );
  }
}

/// Bảng tìm một từ bất kỳ trong từ điển (khi cả 5 gợi ý đều sai).
class _DictionaryPicker extends StatefulWidget {
  const _DictionaryPicker({required this.dict, required this.lang});

  final Dictionary dict;
  final String lang;

  @override
  State<_DictionaryPicker> createState() => _DictionaryPickerState();
}

class _DictionaryPickerState extends State<_DictionaryPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    final words =
        widget.dict.words.where((w) => q.isEmpty || w.vi.toLowerCase().contains(q) || w.terms.values.any((t) => t.text.toLowerCase().contains(q))).toList()
          ..sort((a, b) => a.vi.compareTo(b.vi));
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.7,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              key: const Key('dict-search'),
              autofocus: true,
              onChanged: (v) => setState(() => _q = v),
              decoration: const InputDecoration(hintText: 'Tìm tên đồ vật…', prefixIcon: Icon(Icons.search_rounded)),
            ),
          ),
          Expanded(
            child: words.isEmpty
                ? const Center(
                    child: Text('Không có trong từ điển', style: TextStyle(color: Colors.black54)),
                  )
                : ListView.builder(
                    itemCount: words.length,
                    itemBuilder: (_, i) {
                      final w = words[i];
                      return ListTile(
                        key: Key('dict-${w.id}'),
                        leading: Text(w.emoji, style: const TextStyle(fontSize: 26)),
                        title: Text(w.vi),
                        subtitle: Text(w.nameIn(widget.lang)),
                        onTap: () => Navigator.pop(context, w),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
