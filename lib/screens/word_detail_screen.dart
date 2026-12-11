import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/language.dart';
import '../data/word.dart';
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
      appBar: AppBar(title: Text(word.vi)),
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
          if (word.example != null) ...[
            const SizedBox(height: 12),
            ExampleCard(word),
          ],
          const SizedBox(height: 12),
          if (saved != null) ...[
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
