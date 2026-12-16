import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/language.dart';
import '../data/repository.dart';
import '../data/word.dart';
import '../state/app_state.dart';
import '../widgets/celebrate.dart';
import '../widgets/common.dart';

const matchPairs = 5;

/// Hiện thời gian dạng "12,3 giây".
String formatMatchTime(Duration d) {
  final tenths = d.inMilliseconds ~/ 100;
  return '${tenths ~/ 10},${tenths % 10} giây';
}

/// CN 31: ghép cặp. 5 ảnh và 5 tên (một ngôn ngữ học) xáo trộn; chạm ảnh rồi chạm tên để nối.
/// Có đếm giờ, đếm số lần sai, lưu thời gian nhanh nhất. Mỗi lần nối ghi vào `reviews` kiểu `match`.
class MatchScreen extends StatefulWidget {
  const MatchScreen({super.key, this.seed});

  /// Cho test cố định thứ tự.
  final int? seed;

  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen> {
  static const _tick = Duration(milliseconds: 100);

  late Random _rng = Random(widget.seed);
  String? _lang;
  List<Word> _images = [];
  List<Word> _names = [];
  final _matched = <String>{};
  final _scheduled = <String>{};
  String? _selected;

  /// Tên vừa nối sai (tô đỏ tới lần chạm sau).
  String? _wrongName;
  int _mistakes = 0;
  int _ticks = 0;
  Timer? _timer;
  bool _started = false;
  bool _newRecord = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _setup(AppState state, String lang) {
    _timer?.cancel();
    _timer = null;
    _lang = lang;
    final words = state
        .practiceWords(matchPairs, _rng)
        .where((w) => w.terms.containsKey(lang))
        .toList();
    _images = [...words]..shuffle(_rng);
    _names = [...words]..shuffle(_rng);
    _matched.clear();
    _scheduled.clear();
    _selected = null;
    _wrongName = null;
    _mistakes = 0;
    _ticks = 0;
    _started = false;
    _newRecord = false;
  }

  Duration get _elapsed => _tick * _ticks;

  bool get _done => _images.isNotEmpty && _matched.length == _images.length;

  void _startClock() {
    if (_started) return;
    _started = true;
    _timer = Timer.periodic(_tick, (_) {
      if (mounted) setState(() => _ticks++);
    });
  }

  void _tapImage(Word w) {
    if (_matched.contains(w.id) || _done) return;
    _startClock();
    setState(() {
      _selected = _selected == w.id ? null : w.id;
      _wrongName = null;
    });
  }

  void _tapName(AppState state, Word w) {
    if (_matched.contains(w.id) || _done) return;
    final sel = _selected;
    if (sel == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Chạm vào một ảnh trước, rồi chạm tên của nó'),
          ),
        );
      return;
    }
    final word = _images.firstWhere((x) => x.id == sel);
    final ok = sel == w.id;
    hapticAnswer(ok);
    state.recordReview(
      word,
      lang: _lang!,
      correct: ok,
      mode: ReviewMode.match,
      schedule: _scheduled.add(word.id),
    );
    setState(() {
      if (ok) {
        _matched.add(sel);
        _selected = null;
        _wrongName = null;
      } else {
        _mistakes++;
        _wrongName = w.id;
      }
    });
    if (_done) {
      _timer?.cancel();
      _newRecord = state.recordMatchTime(_elapsed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    if (_lang == null || !state.langs.contains(_lang)) {
      _setup(state, state.langs.first);
    }
    final lang = _lang!;
    final best = state.bestMatchTime;
    return Scaffold(
      appBar: AppBar(title: const Text('Ghép cặp')),
      body: _images.isEmpty
          ? const Center(child: Text('Chưa có từ nào để chơi.'))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                if (state.langs.length > 1)
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final c in state.langs)
                        ChoiceChip(
                          key: Key('match-lang-$c'),
                          label: Text(languageOf(c).name),
                          selected: c == lang,
                          onSelected: (_) => setState(() => _setup(state, c)),
                        ),
                    ],
                  ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Icon(Icons.timer_outlined, color: Brand.blue),
                    Text(
                      formatMatchTime(_elapsed),
                      key: const Key('match-time'),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: context.ink,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Icon(Icons.close_rounded, color: Colors.red.shade400),
                    Text(
                      'Sai $_mistakes',
                      key: const Key('match-mistakes'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (best != null) ...[
                      const SizedBox(width: 10),
                      const Icon(
                        Icons.emoji_events_outlined,
                        color: Brand.orange,
                      ),
                      Text(
                        'Kỷ lục ${formatMatchTime(best)}',
                        key: const Key('match-best'),
                        style: TextStyle(color: context.muted),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _done
                      ? 'Xong!'
                      : 'Chạm một ảnh, rồi chạm tên ${languageOf(lang).name} đúng của nó.',
                  style: TextStyle(color: context.muted),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          for (final w in _images)
                            _Tile(
                              key: Key('match-img-${w.id}'),
                              matched: _matched.contains(w.id),
                              selected: _selected == w.id,
                              onTap: () => _tapImage(w),
                              child: ObjectThumb(
                                w,
                                imagePath: state.savedOf(w)?.imagePath,
                                size: 52,
                                radius: 12,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        children: [
                          for (final w in _names)
                            _Tile(
                              key: Key('match-name-${w.id}'),
                              matched: _matched.contains(w.id),
                              wrong: _wrongName == w.id,
                              onTap: () => _tapName(state, w),
                              child: Text(
                                w.terms[lang]!.text,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: context.ink,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (_done) ...[
                  const SizedBox(height: 16),
                  Card(
                    key: const Key('match-done'),
                    color: Brand.teal.withValues(alpha: 0.1),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Text(
                            'Hoàn thành trong ${formatMatchTime(_elapsed)}, sai $_mistakes lần',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: context.ink,
                            ),
                          ),
                          if (_newRecord)
                            const Padding(
                              padding: EdgeInsets.only(top: 6),
                              child: Text(
                                'Kỷ lục mới! 🏆',
                                key: Key('match-record'),
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: Brand.orange,
                                ),
                              ),
                            ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            key: const Key('match-again'),
                            onPressed: () => setState(() {
                              _rng = Random(
                                widget.seed == null ? null : widget.seed! + 1,
                              );
                              _setup(state, lang);
                            }),
                            icon: const Icon(Icons.replay_rounded),
                            label: const Text('Chơi lại'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.child,
    required this.onTap,
    this.matched = false,
    this.selected = false,
    this.wrong = false,
  });

  final Widget child;
  final VoidCallback onTap;
  final bool matched;
  final bool selected;
  final bool wrong;

  @override
  Widget build(BuildContext context) {
    final border = matched
        ? Brand.teal
        : wrong
        ? Colors.red.shade400
        : selected
        ? Brand.blue
        : context.cardBorder;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: matched ? 0.45 : 1,
        child: Material(
          color: selected ? Brand.blue.withValues(alpha: 0.08) : context.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: border,
              width: selected || wrong ? 2.5 : 1.5,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: matched ? null : onTap,
            child: SizedBox(
              height: 72,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
