import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/word.dart';
import '../data/word_drill.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import 'word_detail_screen.dart';

/// B2 Album sưu tập (Văn chọn 16/12/2026): đồ vật trong từ điển xếp theo chủ đề. Đồ vật đã
/// lưu vào sổ thì hiện màu; chưa có thì mờ xám, chạm để đi chụp.
class AlbumScreen extends StatelessWidget {
  const AlbumScreen({super.key, this.onScan});

  /// Mở camera để đi chụp đồ vật còn thiếu.
  final VoidCallback? onScan;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final topics = albumTopics(state.dict, state.collectedIds());
    final have = topics.fold<int>(0, (a, t) => a + t.have);
    final total = topics.fold<int>(0, (a, t) => a + t.total);
    final done = topics.where((t) => t.complete).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Album sưu tập')),
      body: ListView(
        key: const Key('album'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: staggered([
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Đã sưu tập $have/$total đồ vật',
                    key: const Key('album-total'),
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: context.ink),
                  ),
                  const SizedBox(height: 8),
                  _Bar(value: total == 0 ? 0 : have / total),
                  const SizedBox(height: 8),
                  Text(
                    'Chụp rồi bấm "Lưu vào sổ" là có thêm một ô trong album. '
                    'Đủ một chủ đề: $done/${topics.length}.',
                    style: TextStyle(color: context.muted),
                  ),
                ],
              ),
            ),
          ),
          for (final t in topics)
            Card(
              child: InkWell(
                key: Key('album-topic-${t.code}'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AlbumTopicScreen(code: t.code, onScan: onScan),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              t.name,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: context.ink,
                              ),
                            ),
                          ),
                          if (t.complete)
                            const Padding(
                              padding: EdgeInsets.only(right: 6),
                              child: Icon(Icons.verified_rounded, color: Brand.teal, size: 20),
                            ),
                          Text(
                            '${t.have}/${t.total}',
                            key: Key('album-count-${t.code}'),
                            style: const TextStyle(fontWeight: FontWeight.w800, color: Brand.teal),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _Bar(value: t.total == 0 ? 0 : t.have / t.total),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          for (final w in t.words.take(5)) ...[
                            _Cell(word: w, have: t.collected.contains(w.id), size: 50),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Lưới đồ vật của một chủ đề.
class AlbumTopicScreen extends StatelessWidget {
  const AlbumTopicScreen({super.key, required this.code, this.onScan});

  final String code;
  final VoidCallback? onScan;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final t = albumTopics(state.dict, state.collectedIds()).firstWhere((x) => x.code == code);
    return Scaffold(
      appBar: AppBar(title: Text('${t.name} · ${t.have}/${t.total}')),
      body: GridView.builder(
        key: const Key('album-grid'),
        padding: const EdgeInsets.all(12),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 120,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.7,
        ),
        itemCount: t.words.length,
        itemBuilder: (context, i) {
          final w = t.words[i];
          final have = t.collected.contains(w.id);
          return FadeSlideIn(
            index: i % 9,
            child: InkWell(
              key: Key('album-item-${w.id}'),
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                if (have) {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => WordDetailScreen(word: w)),
                  );
                  return;
                }
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      content: Text('Chụp "${w.vi}" rồi lưu vào sổ để thêm vào album'),
                      action: onScan == null
                          ? null
                          : SnackBarAction(label: 'Chụp', onPressed: onScan!),
                    ),
                  );
              },
              child: Column(
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (_, c) => Center(
                        child: _Cell(word: w, have: have, size: min(c.maxWidth, c.maxHeight)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    have ? w.vi : '???',
                    // Tên dài xuống 2 dòng thay vì bị cắt (thử máy 16/12: "Màn hình máy tí…").
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: have ? context.ink : context.muted,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Ô một đồ vật: có rồi thì ảnh màu, chưa có thì ảnh xám mờ + ổ khóa.
class _Cell extends StatelessWidget {
  const _Cell({required this.word, required this.have, required this.size});

  final Word word;
  final bool have;
  final double size;

  static const _grey = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final thumb = ObjectThumb(
      word,
      imagePath: state.savedOf(word)?.imagePath,
      size: size,
      radius: 12,
    );
    if (have) return KeyedSubtree(key: Key('album-have-${word.id}'), child: thumb);
    return Stack(
      key: Key('album-missing-${word.id}'),
      alignment: Alignment.center,
      children: [
        Opacity(opacity: 0.3, child: ColorFiltered(colorFilter: _grey, child: thumb)),
        Icon(Icons.lock_rounded, size: size * 0.32, color: context.muted),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(value: v, minHeight: 8),
      ),
    );
  }
}
