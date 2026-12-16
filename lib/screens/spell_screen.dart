import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/repository.dart';
import '../data/word.dart';
import '../data/word_drill.dart';
import '../state/app_state.dart';
import '../widgets/celebrate.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';

/// A1 gõ từ, A2 xếp chữ cái (Văn chọn 16/12/2026). Nhìn ảnh thật + nghĩa tiếng Việt, viết
/// đúng tên tiếng Anh. Mỗi lượt [spellLength] từ, ưu tiên từ đến hạn ôn trong sổ.
enum SpellKind { typing, scramble }

class SpellScreen extends StatefulWidget {
  const SpellScreen({super.key, required this.kind, this.seed});

  final SpellKind kind;

  /// Cho test cố định thứ tự.
  final int? seed;

  @override
  State<SpellScreen> createState() => _SpellScreenState();
}

class _SpellScreenState extends State<SpellScreen> {
  late Random _rng = Random(widget.seed);
  List<Word>? _words;
  int _i = 0;
  int _score = 0;
  bool? _correct;

  // Gõ từ
  final _input = TextEditingController();
  final _focus = FocusNode();
  int _hints = 1;

  // Xếp chữ
  List<String> _tiles = const [];
  final _picked = <int>[];

  final _scheduled = <String>{};

  bool get _typing => widget.kind == SpellKind.typing;
  String get _title => _typing ? 'Gõ từ' : 'Xếp chữ cái';

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  List<Word> _make(AppState state) {
    final pool = state.practiceWords(spellLength * 4, _rng).where(canSpell).toList();
    if (pool.length < spellLength) {
      final have = {for (final w in pool) w.id};
      final extra = [
        for (final w in state.dict.words)
          if (canSpell(w) && !have.contains(w.id)) w,
      ]..shuffle(_rng);
      pool.addAll(extra.take(spellLength - pool.length));
    }
    return pool.take(spellLength).toList();
  }

  void _prepare(Word w) {
    _input.clear();
    _hints = 1;
    _picked.clear();
    _tiles = scrambleLetters(spellAnswer(w), _rng);
  }

  void _answer(AppState state, Word w, bool ok) {
    _focus.unfocus();
    hapticAnswer(ok);
    setState(() {
      _correct = ok;
      if (ok) _score++;
    });
    state.recordReview(
      w,
      lang: 'en',
      correct: ok,
      mode: _typing ? ReviewMode.typing : ReviewMode.scramble,
      schedule: _scheduled.add(w.id),
    );
    speakText(context, spellAnswer(w), 'en', quiet: true);
  }

  void _next() {
    final ws = _words!;
    if (_i == ws.length - 1 && _score == ws.length) {
      celebrate(context, 'Đúng hết ${ws.length} từ! 🎉');
    }
    setState(() {
      _i++;
      _correct = null;
      if (_i < ws.length) _prepare(ws[_i]);
    });
  }

  void _restart() => setState(() {
    _rng = Random(widget.seed);
    _words = null;
    _i = 0;
    _score = 0;
    _correct = null;
    _scheduled.clear();
  });

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    var ws = _words;
    if (ws == null) {
      ws = _words = _make(state);
      if (ws.isNotEmpty) _prepare(ws.first);
    }
    if (ws.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(_title)),
        body: const Center(child: Text('Chưa có từ nào để luyện.')),
      );
    }
    if (_i >= ws.length) return _summary(ws.length);
    final w = ws[_i];
    return Scaffold(
      appBar: AppBar(
        title: Text('$_title ${_i + 1}/${ws.length}'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: _i / ws.length),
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
            position: Tween(begin: const Offset(0.08, 0), end: Offset.zero).animate(a),
            child: child,
          ),
        ),
        child: ListView(
          key: ValueKey(_i),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Text(
              _typing ? 'Gõ tên tiếng Anh của đồ vật' : 'Chạm các chữ cái theo đúng thứ tự',
              key: const Key('spell-kind'),
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.muted),
            ),
            const SizedBox(height: 12),
            Center(
              child: Pop(
                active: _correct == true,
                child: ObjectThumb(
                  w,
                  key: const Key('spell-photo'),
                  imagePath: state.savedOf(w)?.imagePath,
                  size: 160,
                  radius: 28,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              w.vi,
              key: const Key('spell-vi'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: context.ink),
            ),
            const SizedBox(height: 16),
            if (_typing) ..._typingBody(state, w) else ..._scrambleBody(state, w),
            if (_correct != null) ...[
              const SizedBox(height: 16),
              FadeSlideIn(child: _feedback(w)),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _typingBody(AppState state, Word w) {
    final answer = spellAnswer(w);
    final done = _correct != null;
    void submit() {
      if (done || _input.text.trim().isEmpty) return;
      _answer(state, w, answerMatches(_input.text, w));
    }

    return [
      Text(
        // Trả lời xong thì hiện đủ chữ (thử máy 16/12: đúng rồi vẫn thấy "keyboar_").
        spellHint(answer, done ? letterCount(answer) : _hints),
        key: const Key('spell-hint'),
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 22,
          letterSpacing: 1.5,
          fontFamily: 'monospace',
          color: context.muted,
        ),
      ),
      const SizedBox(height: 12),
      Shake(
        active: _correct == false,
        child: TextField(
          key: const Key('spell-input'),
          controller: _input,
          focusNode: _focus,
          enabled: !done,
          autofocus: true,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          textAlign: TextAlign.center,
          // Bàn phím mở thì cuộn thêm cho thấy cả hàng nút bên dưới (thử máy 16/12: bàn phím che
          // nút "Kiểm tra").
          scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          decoration: InputDecoration(
            hintText: 'Nhập tên tiếng Anh',
            border: const OutlineInputBorder(),
            // Nút nộp bài ngay trong ô nhập, luôn nằm trên bàn phím.
            suffixIcon: done
                ? null
                : IconButton(
                    key: const Key('spell-submit'),
                    tooltip: 'Kiểm tra',
                    icon: const Icon(Icons.send_rounded),
                    onPressed: _input.text.trim().isEmpty ? null : submit,
                  ),
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => submit(),
        ),
      ),
      const SizedBox(height: 12),
      if (!done)
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('spell-more-hint'),
                onPressed: _hints < letterCount(answer) - 1
                    ? () => setState(() => _hints++)
                    : null,
                icon: const Icon(Icons.lightbulb_outline_rounded),
                label: const Text('Gợi ý thêm'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                key: const Key('spell-check'),
                onPressed: _input.text.trim().isEmpty ? null : submit,
                child: const Text('Kiểm tra'),
              ),
            ),
          ],
        ),
    ];
  }

  List<Widget> _scrambleBody(AppState state, Word w) {
    final answer = spellAnswer(w);
    final done = _correct != null;
    final built = fillGaps(answer, [for (final i in _picked) _tiles[i]]);
    final slots = <Widget>[];
    var k = 0;
    for (final ch in answer.split('')) {
      if (ch == ' ' || ch == '-') {
        slots.add(const SizedBox(width: 14));
        continue;
      }
      final idx = k;
      final filled = idx < _picked.length;
      slots.add(
        GestureDetector(
          key: Key('slot-$idx'),
          // Chạm chữ đã đặt thì bỏ nó và các chữ sau nó ra.
          onTap: done || !filled ? null : () => setState(() => _picked.removeRange(idx, _picked.length)),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 34,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: filled
                  ? (done ? (_correct! ? Brand.teal : Brand.orange) : Brand.blue).withValues(alpha: 0.15)
                  : Colors.transparent,
              border: Border(bottom: BorderSide(color: context.muted, width: 2)),
            ),
            child: Text(
              filled ? _tiles[_picked[idx]] : '',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: context.ink),
            ),
          ),
        ),
      );
      k++;
    }
    return [
      Shake(
        active: _correct == false,
        child: Wrap(
          key: const Key('spell-slots'),
          alignment: WrapAlignment.center,
          spacing: 4,
          runSpacing: 8,
          children: slots,
        ),
      ),
      const SizedBox(height: 20),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var i = 0; i < _tiles.length; i++)
            AnimatedOpacity(
              duration: const Duration(milliseconds: 150),
              opacity: _picked.contains(i) ? 0.2 : 1,
              child: PressScale(
                child: Material(
                  color: Brand.blue.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    key: Key('letter-$i'),
                    borderRadius: BorderRadius.circular(10),
                    onTap: done || _picked.contains(i)
                        ? null
                        : () {
                            setState(() => _picked.add(i));
                            if (_picked.length == _tiles.length) {
                              final word = fillGaps(answer, [for (final j in _picked) _tiles[j]]);
                              _answer(state, w, normalizeAnswer(word) == normalizeAnswer(answer));
                            }
                          },
                    child: SizedBox(
                      width: 44,
                      height: 48,
                      child: Center(
                        child: Text(
                          _tiles[i],
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: context.ink),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      if (!done && _picked.isNotEmpty) ...[
        const SizedBox(height: 12),
        Center(
          child: TextButton.icon(
            key: const Key('spell-undo'),
            onPressed: () => setState(_picked.removeLast),
            icon: const Icon(Icons.backspace_outlined),
            label: Text('Xóa chữ cuối ($built)'),
          ),
        ),
      ],
    ];
  }

  Widget _feedback(Word w) {
    final ok = _correct!;
    final color = ok ? Brand.teal : Brand.orange;
    return Container(
      key: Key(ok ? 'spell-right' : 'spell-wrong'),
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
              Icon(ok ? Icons.check_circle_rounded : Icons.info_rounded, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  ok ? 'Chính xác!' : 'Chưa đúng. Từ đúng là:',
                  style: TextStyle(fontWeight: FontWeight.w700, color: color),
                ),
              ),
              IconButton(
                tooltip: 'Nghe từ',
                onPressed: () => speakText(context, spellAnswer(w), 'en'),
                icon: const Icon(Icons.volume_up_rounded),
              ),
            ],
          ),
          Text(
            spellAnswer(w),
            key: const Key('spell-answer'),
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: context.ink),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('spell-next'),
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
      appBar: AppBar(title: Text(_title)),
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
                child: const Icon(Icons.emoji_events_rounded, size: 64, color: Brand.orange),
              ),
              const SizedBox(height: 12),
              Text(
                'Đúng $_score/$total từ',
                key: const Key('spell-score'),
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: context.ink),
              ),
              const SizedBox(height: 20),
              FilledButton(
                key: const Key('spell-again'),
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
