import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/language.dart';
import '../data/word.dart';
import '../services/speech.dart';
import '../services/vision.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'speak_screen.dart';

/// Chi tiết một từ trong sổ: đủ mọi ngôn ngữ (cả ngôn ngữ chưa chọn).
class WordDetailScreen extends StatelessWidget {
  const WordDetailScreen({super.key, required this.word});

  final Word word;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final saved = state.savedOf(word);
    final d = saved?.savedAt;
    return Scaffold(
      appBar: AppBar(
        title: Text(word.vi),
        actions: [
          if (saved != null)
            IconButton(
              key: const Key('favorite'),
              tooltip: saved.favorite ? 'Bỏ yêu thích' : 'Yêu thích',
              icon: Icon(
                saved.favorite ? Icons.star_rounded : Icons.star_border_rounded,
                color: saved.favorite ? Brand.orange : null,
              ),
              onPressed: () => state.setFavorite(word, !saved.favorite),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Center(
            child: ObjectThumb(
              word,
              imagePath: saved?.imagePath,
              size: 180,
              radius: 36,
            ),
          ),
          const SizedBox(height: 16),
          if (!word.translated)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Nhãn này chưa có bản dịch trong từ điển',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54),
              ),
            ),
          if (saved != null)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  key: const Key('change-topic'),
                  avatar: const Icon(Icons.category_rounded, size: 18),
                  label: Text(state.dict.topicName(saved.topic)),
                  tooltip: 'Đổi chủ đề',
                  onPressed: () async {
                    final code = await showModalBottomSheet<String>(
                      context: context,
                      showDragHandle: true,
                      builder: (c) => SafeArea(
                        child: ListView(
                          shrinkWrap: true,
                          children: [
                            const Padding(
                              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                              child: Text(
                                'Chọn chủ đề',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            for (final e in state.dict.topics.entries)
                              ListTile(
                                key: Key('pick-topic-${e.key}'),
                                title: Text(e.value),
                                trailing: e.key == saved.topic
                                    ? const Icon(
                                        Icons.check_rounded,
                                        color: Brand.teal,
                                      )
                                    : null,
                                onTap: () => Navigator.pop(c, e.key),
                              ),
                          ],
                        ),
                      ),
                    );
                    if (code != null) state.setTopic(word, code);
                  },
                ),
                Chip(
                  avatar: const Icon(Icons.visibility_rounded, size: 18),
                  label: Text('Đã thấy ${saved.seen} lần'),
                ),
                if (d != null)
                  Chip(
                    avatar: const Icon(Icons.event_rounded, size: 18),
                    label: Text('Lưu ${d.day}/${d.month}'),
                  ),
              ],
            ),
          const SizedBox(height: 8),
          _LanguagesSection(word: word),
          if (word.example != null) ...[
            const SizedBox(height: 12),
            ExampleCard(word),
          ],
          const SizedBox(height: 12),
          if (saved != null) ...[
            // CN 27: ghi chú riêng (câu tự đặt, mẹo nhớ...).
            Card(
              key: const Key('note-card'),
              child: ListTile(
                leading: const Icon(Icons.edit_note_rounded, color: Brand.blue),
                title: const Text(
                  'Ghi chú của bạn',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  saved.note ?? 'Chưa có. Bấm để thêm câu tự đặt hoặc mẹo nhớ.',
                  key: const Key('note-text'),
                  style: saved.note == null
                      ? const TextStyle(color: Colors.black45)
                      : null,
                ),
                trailing: const Icon(Icons.edit_rounded),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                onTap: () async {
                  final text = await showDialog<String>(
                    context: context,
                    builder: (_) => _NoteDialog(initial: saved.note ?? ''),
                  );
                  if (text != null) state.setNote(word, text);
                },
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: SwitchListTile(
                title: const Text('Đã thuộc từ này'),
                value: saved.learned,
                onChanged: (v) => state.setLearned(word, v),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red.shade700,
              ),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('Xóa khỏi sổ?'),
                    content: Text('"${word.vi}" sẽ bị xóa khỏi sổ từ vựng.'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(c, false),
                        child: const Text('Hủy'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(c, true),
                        child: const Text('Xóa'),
                      ),
                    ],
                  ),
                );
                if (ok == true && context.mounted) {
                  state.remove(word);
                  Navigator.of(context).pop();
                }
              },
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('Xóa khỏi sổ'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Hộp sửa ghi chú. Trả về nội dung mới (chuỗi rỗng = xóa), null nếu hủy.
class _NoteDialog extends StatefulWidget {
  const _NoteDialog({required this.initial});

  final String initial;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ghi chú'),
      content: TextField(
        key: const Key('note-field'),
        controller: _text,
        autofocus: true,
        minLines: 2,
        maxLines: 5,
        maxLength: 500,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          hintText: 'Ví dụ: câu tự đặt, mẹo nhớ…',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(
          key: const Key('note-save'),
          onPressed: () => Navigator.pop(context, _text.text),
          child: const Text('Lưu'),
        ),
      ],
    );
  }
}

/// Danh sách ngôn ngữ của từ, có 2 kiểu xem: danh sách (luyện nói, nghe từng ngôn ngữ) và
/// song song 7 ngôn ngữ (CN 32) có nút "Đọc lần lượt" phát âm nối tiếp, dừng được.
class _LanguagesSection extends StatefulWidget {
  const _LanguagesSection({required this.word});

  final Word word;

  @override
  State<_LanguagesSection> createState() => _LanguagesSectionState();
}

class _LanguagesSectionState extends State<_LanguagesSection> {
  static const _gap = Duration(milliseconds: 400);

  bool _compare = false;

  /// Ngôn ngữ đang đọc khi "Đọc lần lượt"; null = không đọc.
  String? _reading;

  /// Tăng mỗi lần bắt đầu hoặc dừng, để lượt đọc cũ tự dừng.
  int _run = 0;
  Completer<void>? _stop;
  late TtsService _tts;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tts = ServicesScope.of(context).tts;
  }

  @override
  void dispose() {
    if (_reading != null) {
      _run++;
      _stop?.complete();
      _tts.stop();
    }
    super.dispose();
  }

  Word get word => widget.word;

  Future<void> _readAll() async {
    final run = ++_run;
    final stop = _stop = Completer<void>();
    final missing = <String>[];
    for (final l in languages) {
      final t = word.terms[l.code];
      if (t == null) continue;
      if (run != _run || !mounted) return;
      setState(() => _reading = l.code);
      // Đọc xong hoặc bấm Dừng thì đi tiếp (không chờ mãi nếu máy không báo đọc xong).
      final outcome = await Future.any([
        _tts.speak(t.text, l.code, wait: true),
        stop.future.then((_) => TtsOutcome.ok),
      ]);
      if (outcome == TtsOutcome.missingVoice) missing.add(l.name);
      if (run != _run || !mounted) return;
      await Future.any([Future<void>.delayed(_gap), stop.future]);
    }
    if (run != _run || !mounted) return;
    setState(() => _reading = null);
    if (missing.isNotEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Máy chưa có giọng đọc: ${missing.join(', ')}'),
          ),
        );
    }
  }

  void _stopReading() {
    _run++;
    _stop?.complete();
    _stop = null;
    _tts.stop();
    setState(() => _reading = null);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                    value: false,
                    label: Text('Danh sách', key: Key('view-list')),
                    icon: Icon(Icons.view_list_rounded),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text('Song song', key: Key('view-compare')),
                    icon: Icon(Icons.grid_view_rounded),
                  ),
                ],
                selected: {_compare},
                showSelectedIcon: false,
                onSelectionChanged: (v) {
                  if (_reading != null) _stopReading();
                  setState(() => _compare = v.first);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (!_compare)
          Card(
            child: Column(
              children: [
                for (final l in languages)
                  if (word.terms[l.code] case final t?)
                    ListTile(
                      leading: CircleAvatar(
                        radius: 16,
                        backgroundColor: l.color.withValues(alpha: 0.12),
                        child: Text(
                          l.short,
                          style: TextStyle(
                            color: l.color,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      title: Text(
                        t.text,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: state.langs.contains(l.code)
                              ? Brand.ink
                              : Colors.black45,
                        ),
                      ),
                      subtitle: Text([l.name, ?t.reading].join(' · ')),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            key: Key('practice-${l.code}'),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    SpeakScreen(word: word, lang: l.code),
                              ),
                            ),
                            icon: const Icon(Icons.mic_none_rounded),
                            color: Brand.blue,
                            tooltip: 'Luyện nói ${l.name}',
                          ),
                          IconButton(
                            key: Key('speak-${l.code}'),
                            onPressed: () => speakText(context, t.text, l.code),
                            icon: const Icon(Icons.volume_up_rounded),
                            color: Brand.teal,
                            tooltip: 'Nghe ${l.name}',
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        if (_compare) ...[
          GridView.count(
            key: const Key('compare-grid'),
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.5,
            children: [
              for (final l in languages)
                if (word.terms[l.code] case final t?)
                  Material(
                    key: Key('compare-${l.code}'),
                    color: _reading == l.code
                        ? l.color.withValues(alpha: 0.18)
                        : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: _reading == l.code
                            ? l.color
                            : const Color(0xFFE3E8EF),
                        width: _reading == l.code ? 2.5 : 1,
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: _reading != null
                          ? null
                          : () => speakText(context, t.text, l.code),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.name,
                              style: TextStyle(
                                color: l.color,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              t.text,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: state.langs.contains(l.code)
                                    ? Brand.ink
                                    : Colors.black54,
                              ),
                            ),
                            if (t.reading != null)
                              Text(
                                t.reading!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.black54,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
            ],
          ),
          const SizedBox(height: 8),
          _reading == null
              ? FilledButton.icon(
                  key: const Key('read-all'),
                  onPressed: _readAll,
                  icon: const Icon(Icons.queue_music_rounded),
                  label: const Text('Đọc lần lượt'),
                )
              : FilledButton.tonalIcon(
                  key: const Key('read-stop'),
                  onPressed: _stopReading,
                  icon: const Icon(Icons.stop_rounded),
                  label: const Text('Dừng'),
                ),
        ],
      ],
    );
  }
}
