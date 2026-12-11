import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/language.dart';
import '../data/word.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

const quizLength = 5;

class _Question {
  _Question(this.word, this.lang, this.options);

  final Word word;
  final String lang;
  final List<Word> options;
}

/// Ôn tập dạng đố vui: xem hình đồ vật, chọn đúng tên trong 4 đáp án.
class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key, this.seed});

  /// Cho test cố định thứ tự câu hỏi.
  final int? seed;

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  late Random _rng = Random(widget.seed);
  List<_Question>? _qs;
  int _i = 0;
  int _score = 0;
  Word? _picked;

  List<_Question> _make(AppState state) {
    // Chỉ hỏi từ đã có bản dịch; sổ trống thì lấy từ trong từ điển.
    final mine = [for (final s in state.saved) if (s.word.translated) s.word];
    final all = state.dict.words;
    final pool = mine.isEmpty ? all : mine;
    final qs = <_Question>[];
    for (var n = 0; n < quizLength; n++) {
      final w = pool[_rng.nextInt(pool.length)];
      final lang = state.langs[_rng.nextInt(state.langs.length)];
      final others = all.where((x) => x.id != w.id && x.terms.containsKey(lang)).toList()..shuffle(_rng);
      final opts = [w, ...others.take(3)]..shuffle(_rng);
      qs.add(_Question(w, lang, opts));
    }
    return qs;
  }

  void _restart() => setState(() {
        _rng = Random(widget.seed);
        _qs = null;
        _i = 0;
        _score = 0;
        _picked = null;
      });

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final qs = _qs ??= _make(state);
    if (_i >= qs.length) return _Summary(score: _score, total: qs.length, onAgain: _restart);
    final q = qs[_i];
    final lang = languageOf(q.lang);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ôn tập'),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: Brand.orange.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
            child: Row(children: [
              const Icon(Icons.local_fire_department_rounded, color: Brand.orange, size: 18),
              Text(' ${state.streakDays} ngày', style: const TextStyle(color: Brand.orange, fontWeight: FontWeight.w700)),
            ]),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
        Row(children: [
          Text('Câu ${_i + 1}/${qs.length}', style: const TextStyle(fontWeight: FontWeight.w700, color: Brand.ink)),
          const SizedBox(width: 12),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: (_i + (_picked == null ? 0 : 1)) / qs.length, minHeight: 8),
            ),
          ),
        ]),
        const SizedBox(height: 20),
        Center(child: ObjectThumb(q.word, size: 170, radius: 32)),
        const SizedBox(height: 20),
        Text.rich(
          TextSpan(children: [
            const TextSpan(text: 'Đồ vật này trong '),
            TextSpan(text: lang.name.toLowerCase(), style: TextStyle(color: lang.color, fontWeight: FontWeight.w800)),
            const TextSpan(text: ' là gì?'),
          ]),
          key: const Key('quiz-question'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Brand.ink),
        ),
        const SizedBox(height: 18),
        for (final o in q.options) ...[
          _Option(
            key: Key('opt-${o.id}'),
            text: o.terms[q.lang]!.text,
            reading: o.terms[q.lang]!.reading,
            state: _picked == null
                ? _OptState.idle
                : o.id == q.word.id
                    ? _OptState.correct
                    : o.id == _picked!.id
                        ? _OptState.wrong
                        : _OptState.dim,
            onTap: _picked != null
                ? null
                : () => setState(() {
                      _picked = o;
                      if (o.id == q.word.id) _score++;
                    }),
          ),
          const SizedBox(height: 10),
        ],
        if (_picked != null) ...[
          const SizedBox(height: 6),
          Text(
            _picked!.id == q.word.id ? 'Chính xác! ${q.word.vi} = ${q.word.terms[q.lang]!.text}' : 'Chưa đúng. Đáp án: ${q.word.terms[q.lang]!.text} (${q.word.vi})',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w600, color: _picked!.id == q.word.id ? Brand.teal : Colors.red.shade700),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('quiz-next'),
            onPressed: () => setState(() {
              _i++;
              _picked = null;
            }),
            child: Text(_i == qs.length - 1 ? 'Xem kết quả' : 'Câu tiếp'),
          ),
        ],
      ]),
    );
  }
}

enum _OptState { idle, correct, wrong, dim }

class _Option extends StatelessWidget {
  const _Option({super.key, required this.text, this.reading, required this.state, this.onTap});

  final String text;
  final String? reading;
  final _OptState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, border, icon) = switch (state) {
      _OptState.correct => (Brand.teal.withValues(alpha: 0.12), Brand.teal, Icons.check_circle_rounded),
      _OptState.wrong => (Colors.red.withValues(alpha: 0.08), Colors.red.shade400, Icons.cancel_rounded),
      _ => (Colors.white, const Color(0xFFE3E8EF), null),
    };
    return Opacity(
      opacity: state == _OptState.dim ? 0.5 : 1,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: border, width: 1.5)),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Brand.ink)),
                  if (reading != null) Text(reading!, style: const TextStyle(color: Colors.black54)),
                ]),
              ),
              if (icon != null) Icon(icon, color: border),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.score, required this.total, required this.onAgain});

  final int score;
  final int total;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    final good = score * 2 >= total;
    return Scaffold(
      appBar: AppBar(title: const Text('Kết quả ôn tập')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          SizedBox(
            width: 170,
            height: 170,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(child: CircularProgressIndicator(value: score / total, strokeWidth: 14, backgroundColor: const Color(0xFFE3E8EF))),
              Text('$score/$total', key: const Key('quiz-score'), style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800, color: Brand.ink)),
            ]),
          ),
          const SizedBox(height: 24),
          Text(good ? 'Tuyệt vời!' : 'Cố lên nhé!', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Brand.ink)),
          const SizedBox(height: 8),
          Text(good ? 'Bạn nhớ từ rất tốt.' : 'Ôn lại vài lần nữa là thuộc thôi.', style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 32),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: onAgain, child: const Text('Làm lượt mới'))),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: OutlinedButton(onPressed: () => comingSoon(context, 'Ôn lại từ sai'), child: const Text('Ôn lại từ sai'))),
        ]),
      ),
    );
  }
}
