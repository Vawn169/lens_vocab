import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/repository.dart';
import '../data/sentence_drill.dart';
import '../data/word.dart';
import '../state/app_state.dart';
import '../widgets/celebrate.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';

/// Bài tập theo câu: điền từ, nghe câu chọn từ, ghép câu (xem [SentenceKind]). Từ đến hạn ôn
/// trước, rồi từ trong sổ, sổ ít từ thì thêm từ trong từ điển. Mỗi câu trả lời ghi vào
/// bảng `reviews` kiểu `sentence` (tiếng Anh); từ sai về hộp 1 như đố vui.
class SentenceScreen extends StatefulWidget {
  const SentenceScreen({super.key, this.kind, this.seed});

  /// null = trộn ba kiểu.
  final SentenceKind? kind;

  /// Cho test cố định thứ tự câu hỏi.
  final int? seed;

  @override
  State<SentenceScreen> createState() => _SentenceScreenState();
}

class _SentenceScreenState extends State<SentenceScreen> {
  late Random _rng = Random(widget.seed);
  List<SentenceQuestion>? _qs;
  int _i = 0;
  int _score = 0;

  /// Đã trả lời câu hiện tại chưa, và đúng hay sai.
  bool? _correct;
  String? _picked;

  /// Ghép câu: chỉ số các ô đã chạm (theo [_shuffled]).
  final _order = <int>[];
  List<String> _shuffled = const [];
  int _spokenFor = -1;
  final _scheduled = <String>{};

  List<SentenceQuestion> _make(AppState state) {
    final all = [
      for (final w in state.dict.words)
        if (w.example != null && w.exampleVi != null) w,
    ];
    final picked = <String, Word>{};
    for (final s in [...state.dueWords(), ...state.wordsByPriority()]) {
      if (s.word.example != null) picked.putIfAbsent(s.word.id, () => s.word);
    }
    final extra = all.where((w) => !picked.containsKey(w.id)).toList()
      ..shuffle(_rng);
    final words = [...picked.values, ...extra];
    // Đáp án nhiễu lấy từ cả từ điển (không cần có câu ví dụ).
    return makeSession(words, state.dict.words, _rng, kind: widget.kind)
      ..shuffle(_rng);
  }

  void _prepare(SentenceQuestion q) {
    _order.clear();
    _shuffled = [...q.tokens];
    // Xáo tới khi khác câu gốc (câu ngắn có thể xáo ra đúng thứ tự).
    for (var t = 0; t < 5 && orderCorrect(_shuffled, q.tokens); t++) {
      _shuffled.shuffle(_rng);
    }
  }

  void _answer(AppState state, SentenceQuestion q, bool ok, {String? picked}) {
    hapticAnswer(ok);
    setState(() {
      _correct = ok;
      _picked = picked;
      if (ok) _score++;
    });
    state.recordReview(
      q.word,
      lang: 'en',
      correct: ok,
      mode: ReviewMode.sentence,
      schedule: _scheduled.add(q.word.id),
    );
    speakText(context, q.sentence, 'en', quiet: true);
  }

  void _next() {
    final qs = _qs!;
    if (_i == qs.length - 1 && _score == qs.length) {
      celebrate(context, 'Đúng hết ${qs.length} câu! 🎉');
    }
    _advance();
  }

  void _advance() => setState(() {
    _i++;
    _correct = null;
    _picked = null;
    _qs = _qs;
    if (_i < _qs!.length) _prepare(_qs![_i]);
  });

  void _restart() => setState(() {
    _rng = Random(widget.seed);
    _qs = null;
    _i = 0;
    _score = 0;
    _correct = null;
    _picked = null;
    _spokenFor = -1;
    _scheduled.clear();
  });

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    var qs = _qs;
    if (qs == null) {
      qs = _qs = _make(state);
      if (qs.isNotEmpty) _prepare(qs.first);
    }
    if (qs.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Bài tập câu')),
        body: const Center(child: Text('Chưa có câu nào để luyện.')),
      );
    }
    if (_i >= qs.length) return _summary(qs.length);
    final q = qs[_i];
    if (q.kind == SentenceKind.listen && _spokenFor != _i) {
      _spokenFor = _i;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) speakText(context, q.sentence, 'en', quiet: true);
      });
    }
    return Scaffold(
      appBar: AppBar(
        title: Text('Câu ${_i + 1}/${qs.length}'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: _i / qs.length),
            duration: const Duration(milliseconds: 300),
            builder: (_, v, _) => LinearProgressIndicator(value: v),
          ),
        ),
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0.08, 0),
              end: Offset.zero,
            ).animate(a),
            child: child,
          ),
        ),
        child: ListView(
        key: ValueKey(_i),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text(
            switch (q.kind) {
              SentenceKind.cloze => 'Điền từ còn thiếu',
              SentenceKind.listen => 'Nghe câu và chọn từ còn thiếu',
              SentenceKind.order => 'Ghép thành câu tiếng Anh đúng',
            },
            key: const Key('sentence-kind'),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: context.muted,
            ),
          ),
          const SizedBox(height: 12),
          // Ảnh thật của từ làm gợi ý cho câu.
          Center(
            key: const Key('sentence-photo'),
            child: Pop(
              active: _correct == true,
              child: ObjectThumb(
                q.word,
                imagePath: state.savedOf(q.word)?.imagePath,
                size: 132,
                radius: 24,
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (q.kind == SentenceKind.order)
            ..._orderBody(state, q)
          else
            ..._choiceBody(state, q),
          if (_correct != null) ...[
            const SizedBox(height: 16),
            FadeSlideIn(child: _feedback(q)),
          ],
        ],
      ),
      ),
    );
  }

  List<Widget> _choiceBody(AppState state, SentenceQuestion q) {
    final done = _correct != null;
    return [
      if (q.kind == SentenceKind.listen)
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonalIcon(
            key: const Key('sentence-speak'),
            onPressed: () => speakText(context, q.sentence, 'en'),
            icon: const Icon(Icons.volume_up_rounded),
            label: const Text('Nghe lại'),
          ),
        ),
      if (q.kind == SentenceKind.listen) const SizedBox(height: 12),
      Text(
        done ? q.sentence : q.blanked,
        key: const Key('sentence-text'),
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: context.ink,
          height: 1.4,
        ),
      ),
      if (q.kind == SentenceKind.cloze || done) ...[
        const SizedBox(height: 6),
        Text(
          q.meaning,
          key: const Key('sentence-meaning'),
          style: TextStyle(fontSize: 15, color: context.muted),
        ),
      ],
      const SizedBox(height: 16),
      for (var i = 0; i < q.options.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _animated(
            done && q.options[i] == q.answer,
            done && q.options[i] == _picked && q.options[i] != q.answer,
            _OptionButton(
            key: Key('opt-$i'),
            text: q.options[i],
            state: !done
                ? _Opt.idle
                : q.options[i] == q.answer
                ? _Opt.correct
                : q.options[i] == _picked
                ? _Opt.wrong
                : _Opt.dim,
            onTap: done
                ? null
                : () => _answer(
                    state,
                    q,
                    q.options[i] == q.answer,
                    picked: q.options[i],
                  ),
          ),
          ),
        ),
    ];
  }

  List<Widget> _orderBody(AppState state, SentenceQuestion q) {
    final done = _correct != null;
    final picked = [for (final i in _order) _shuffled[i]];
    return [
      Text(
        q.meaning,
        key: const Key('sentence-meaning'),
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: context.ink,
        ),
      ),
      const SizedBox(height: 16),
      // Câu đang ghép: chạm một ô để bỏ ra.
      Shake(
        active: _correct == false,
        child: Container(
        key: const Key('order-answer'),
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          border: Border.all(color: context.muted.withValues(alpha: 0.4)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var k = 0; k < _order.length; k++)
              ActionChip(
                key: Key('picked-$k'),
                label: Text(_shuffled[_order[k]]),
                onPressed: done ? null : () => setState(() => _order.removeAt(k)),
              ),
          ],
        ),
      ),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (var i = 0; i < _shuffled.length; i++)
            if (!_order.contains(i))
              ActionChip(
                key: Key('tile-$i'),
                label: Text(_shuffled[i]),
                onPressed: done ? null : () => setState(() => _order.add(i)),
              ),
        ],
      ),
      const SizedBox(height: 16),
      if (!done)
        FilledButton(
          key: const Key('check-order'),
          onPressed: _order.length == _shuffled.length
              ? () => _answer(state, q, orderCorrect(picked, q.tokens))
              : null,
          child: const Text('Kiểm tra'),
        ),
    ];
  }

  Widget _feedback(SentenceQuestion q) {
    final ok = _correct!;
    final color = ok ? Brand.teal : Brand.orange;
    return Container(
      key: Key(ok ? 'sentence-right' : 'sentence-wrong'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                ok ? Icons.check_circle_rounded : Icons.info_rounded,
                color: color,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  ok ? 'Chính xác!' : 'Chưa đúng. Câu đúng là:',
                  style: TextStyle(fontWeight: FontWeight.w700, color: color),
                ),
              ),
              IconButton(
                tooltip: 'Nghe câu',
                onPressed: () => speakText(context, q.sentence, 'en'),
                icon: const Icon(Icons.volume_up_rounded),
              ),
            ],
          ),
          Text(
            q.sentence,
            style: TextStyle(fontWeight: FontWeight.w600, color: context.ink),
          ),
          Text(q.meaning, style: TextStyle(color: context.muted)),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('sentence-next'),
              onPressed: _next,
              child: const Text('Tiếp'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summary(int total) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bài tập câu')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 600),
                curve: Curves.elasticOut,
                builder: (_, v, child) => Transform.scale(scale: v, child: child),
                child: const Icon(
                  Icons.emoji_events_rounded,
                  size: 64,
                  color: Brand.orange,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Đúng $_score/$total câu',
                key: const Key('sentence-score'),
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: context.ink,
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                key: const Key('sentence-again'),
                onPressed: _restart,
                child: const Text('Làm lượt mới'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('Xong'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Đúng thì nảy lên, sai thì rung ngang.
Widget _animated(bool right, bool wrong, Widget child) =>
    Pop(active: right, child: Shake(active: wrong, child: child));

enum _Opt { idle, correct, wrong, dim }

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    super.key,
    required this.text,
    required this.state,
    this.onTap,
  });

  final String text;
  final _Opt state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (state) {
      _Opt.correct => (Brand.teal, Colors.white),
      _Opt.wrong => (Brand.orange, Colors.white),
      _Opt.dim => (context.muted.withValues(alpha: 0.08), context.muted),
      _Opt.idle => (Brand.blue.withValues(alpha: 0.1), context.ink),
    };
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ),
      ),
      ),
    );
  }
}
