import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/word.dart';
import '../services/csv_export.dart';
import '../services/vision.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'word_detail_screen.dart';

enum _Filter { all, learned, learning }

/// Sổ từ vựng: các từ đã lưu.
class NotebookScreen extends StatefulWidget {
  const NotebookScreen({super.key});

  @override
  State<NotebookScreen> createState() => _NotebookScreenState();
}

class _NotebookScreenState extends State<NotebookScreen> {
  final _search = TextEditingController();
  _Filter _filter = _Filter.all;

  /// CN 26: chỉ hiện từ yêu thích (kết hợp với các bộ lọc khác).
  bool _favoriteOnly = false;

  /// Mã chủ đề đang lọc; null = mọi chủ đề.
  String? _topic;
  bool _exporting = false;

  /// CN 17: xuất toàn bộ sổ từ ra CSV rồi mở bảng chia sẻ.
  Future<void> _export(AppState state) async {
    if (_exporting) return;
    final services = ServicesScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _exporting = true);
    String msg;
    try {
      final r = await exportNotebook(
        words: state.saved,
        dict: state.dict,
        share: services.share,
        tempDir: await services.tempDir(),
        now: DateTime.now(),
      );
      msg = switch (r.outcome) {
        ShareOutcome.dismissed => 'Đã hủy chia sẻ',
        _ => 'Đã xuất ${r.count} từ ra file ${r.fileName}',
      };
    } on Object catch (e) {
      debugPrint('Xuất CSV lỗi: $e');
      msg = 'Không xuất được file, thử lại nhé';
    }
    if (mounted) setState(() => _exporting = false);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final q = _search.text.trim().toLowerCase();
    final topics = state.topicCounts();
    if (_topic != null && !topics.any((t) => t.$1 == _topic)) _topic = null;
    final list = state.saved.reversed.where((s) {
      if (_topic != null && s.topic != _topic) return false;
      if (_filter == _Filter.learned && !s.learned) return false;
      if (_filter == _Filter.learning && s.learned) return false;
      if (_favoriteOnly && !s.favorite) return false;
      if (q.isEmpty) return true;
      return s.word.vi.toLowerCase().contains(q) ||
          s.word.label.toLowerCase().contains(q) ||
          (s.note?.toLowerCase().contains(q) ?? false) ||
          s.word.terms.values.any(
            (t) =>
                t.text.toLowerCase().contains(q) ||
                (t.reading?.toLowerCase().contains(q) ?? false),
          );
    }).toList();
    final learned = state.saved.where((s) => s.learned).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sổ từ vựng'),
        actions: [
          IconButton(
            key: const Key('export-csv'),
            tooltip: 'Xuất CSV / chia sẻ',
            onPressed: state.saved.isEmpty || _exporting
                ? null
                : () => _export(state),
            icon: _exporting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.ios_share_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: Brand.gradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                _Stat('${state.saved.length}', 'từ đã lưu'),
                _Stat('$learned', 'đã thuộc'),
                _Stat('${state.langs.length}', 'ngôn ngữ'),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Tìm từ hoặc ghi chú…',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              for (final (f, label) in [
                (_Filter.all, 'Tất cả'),
                (_Filter.learning, 'Chưa thuộc'),
                (_Filter.learned, 'Đã thuộc'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _filter == f,
                  onSelected: (_) => setState(() => _filter = f),
                ),
              FilterChip(
                key: const Key('filter-favorite'),
                avatar: Icon(
                  _favoriteOnly
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  size: 18,
                  color: Brand.orange,
                ),
                showCheckmark: false,
                label: const Text('Yêu thích'),
                selected: _favoriteOnly,
                onSelected: (v) => setState(() => _favoriteOnly = v),
              ),
            ],
          ),
          if (topics.length > 1) ...[
            const SizedBox(height: 4),
            // CN 15: lọc theo chủ đề.
            SizedBox(
              height: 44,
              child: ListView(
                key: const Key('topic-filter'),
                scrollDirection: Axis.horizontal,
                children: [
                  ChoiceChip(
                    key: const Key('topic-all'),
                    avatar: const Icon(Icons.category_rounded, size: 18),
                    label: const Text('Mọi chủ đề'),
                    selected: _topic == null,
                    onSelected: (_) => setState(() => _topic = null),
                  ),
                  for (final (code, n) in topics) ...[
                    const SizedBox(width: 8),
                    ChoiceChip(
                      key: Key('topic-$code'),
                      label: Text('${state.dict.topicName(code)} ($n)'),
                      selected: _topic == code,
                      onSelected: (_) =>
                          setState(() => _topic = _topic == code ? null : code),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (list.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Column(
                children: [
                  Icon(
                    Icons.menu_book_outlined,
                    size: 56,
                    color: context.ghost,
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Chưa có từ nào',
                    style: TextStyle(color: context.muted),
                  ),
                ],
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: list.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.92,
              ),
              itemBuilder: (_, i) => _WordCard(list[i], state.langs.first),
            ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(label, style: const TextStyle(color: Colors.white70)),
        ],
      ),
    );
  }
}

class _WordCard extends StatelessWidget {
  const _WordCard(this.saved, this.lang);

  final SavedWord saved;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final w = saved.word;
    final state = AppScope.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(child: _cardBody(context, w)),
          Positioned(
            top: 0,
            right: 0,
            child: IconButton(
              key: Key('star-${w.id}'),
              tooltip: saved.favorite ? 'Bỏ yêu thích' : 'Yêu thích',
              icon: Icon(
                saved.favorite ? Icons.star_rounded : Icons.star_border_rounded,
                color: saved.favorite ? Brand.orange : context.faintIcon,
              ),
              onPressed: () => state.setFavorite(w, !saved.favorite),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardBody(BuildContext context, Word w) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: Key('word-${w.id}'),
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => WordDetailScreen(word: w))),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Center(
                  child: ObjectThumb(
                    w,
                    imagePath: saved.imagePath,
                    size: 84,
                    radius: 20,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      w.vi,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: context.ink,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.circle,
                    size: 10,
                    color: saved.learned ? Brand.teal : Brand.orange,
                  ),
                ],
              ),
              Text(
                w.nameIn(lang),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: context.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
