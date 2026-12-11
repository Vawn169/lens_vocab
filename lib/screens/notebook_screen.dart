import 'package:material_ui/material_ui.dart';

import '../app.dart';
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

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final q = _search.text.trim().toLowerCase();
    final list = state.saved.reversed.where((s) {
      if (_filter == _Filter.learned && !s.learned) return false;
      if (_filter == _Filter.learning && s.learned) return false;
      if (q.isEmpty) return true;
      return s.word.vi.toLowerCase().contains(q) ||
          s.word.label.toLowerCase().contains(q) ||
          s.word.terms.values.any((t) => t.text.toLowerCase().contains(q) || (t.reading?.toLowerCase().contains(q) ?? false));
    }).toList();
    final learned = state.saved.where((s) => s.learned).length;

    return Scaffold(
      appBar: AppBar(title: const Text('Sổ từ vựng')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(gradient: Brand.gradient, borderRadius: BorderRadius.circular(20)),
          child: Row(children: [
            _Stat('${state.saved.length}', 'từ đã lưu'),
            _Stat('$learned', 'đã thuộc'),
            _Stat('${state.langs.length}', 'ngôn ngữ'),
          ]),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(hintText: 'Tìm từ…', prefixIcon: Icon(Icons.search_rounded)),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, children: [
          for (final (f, label) in [(_Filter.all, 'Tất cả'), (_Filter.learning, 'Chưa thuộc'), (_Filter.learned, 'Đã thuộc')])
            ChoiceChip(label: Text(label), selected: _filter == f, onSelected: (_) => setState(() => _filter = f)),
        ]),
        const SizedBox(height: 12),
        if (list.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Column(children: [
              Icon(Icons.menu_book_outlined, size: 56, color: Colors.black26),
              SizedBox(height: 8),
              Text('Chưa có từ nào', style: TextStyle(color: Colors.black54)),
            ]),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: list.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.92),
            itemBuilder: (_, i) => _WordCard(list[i], state.langs.first),
          ),
      ]),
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
      child: Column(children: [
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
        Text(label, style: const TextStyle(color: Colors.white70)),
      ]),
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
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('word-${w.id}'),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => WordDetailScreen(word: w))),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Center(child: ObjectThumb(w, imagePath: saved.imagePath, size: 84, radius: 20))),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: Text(w.vi, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: Brand.ink))),
              Icon(Icons.circle, size: 10, color: saved.learned ? Brand.teal : Brand.orange),
            ]),
            Text(w.nameIn(lang), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black54)),
          ]),
        ),
      ),
    );
  }
}
