import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/language.dart';
import '../data/repository.dart';
import '../data/word.dart';
import '../data/word_drill.dart';
import '../state/app_state.dart';
import '../widgets/celebrate.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';

/// A3 Đúng/Sai tốc độ (Văn chọn 16/12/2026): trong 60 giây, mỗi thẻ là ảnh thật + một tên trong
/// ngôn ngữ đang học; bấm Đúng nếu tên khớp ảnh, Sai nếu không. Điểm = số câu đúng − số câu sai
/// (không âm), để bấm bừa không phá được kỷ lục (thử máy 16/12: bấm bừa 121 câu vẫn được 59 điểm).
/// Lưu điểm cao nhất. Câu trả lời ghi vào thống kê kiểu `speed` nhưng không đổi lịch ôn và không
/// tính vào mục tiêu ngày (xem [ReviewMode.countsAsStudy]).
class SpeedScreen extends StatefulWidget {
  const SpeedScreen({super.key, this.seed, this.round = speedRound});

  final int? seed;

  /// Cho test rút ngắn thời gian.
  final Duration round;

  @override
  State<SpeedScreen> createState() => _SpeedScreenState();
}

enum _Phase { ready, playing, over }

class _SpeedScreenState extends State<SpeedScreen> {
  static const _tick = Duration(milliseconds: 100);

  /// Thời gian khóa nút sau một câu sai.
  static const wrongLock = Duration(milliseconds: 700);

  late Random _rng = Random(widget.seed);
  String? _lang;
  _Phase _phase = _Phase.ready;
  List<Word> _pool = const [];
  SpeedCard? _card;
  int _cardNo = 0;
  int _right = 0;
  int _wrong = 0;

  /// Điểm = đúng − sai, không âm.
  int get _score => max(0, _right - _wrong);
  int _streak = 0;
  int _bestStreak = 0;
  int _ticks = 0;
  bool _newRecord = false;
  Timer? _timer;

  /// Thẻ vừa trả lời: đúng hay sai (để nháy màu).
  bool? _flash;

  /// Trả lời sai thì khóa 2 nút tới nhịp này (Văn chọn 17/12: trừ điểm và khóa nút, để bấm bừa
  /// không có lợi).
  int _lockedUntil = 0;
  bool get _locked => _ticks < _lockedUntil;

  int get _totalTicks => widget.round.inMilliseconds ~/ _tick.inMilliseconds;
  int get _secondsLeft => ((_totalTicks - _ticks) * _tick.inMilliseconds / 1000).ceil();

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start(AppState state) {
    final lang = _lang ?? state.langs.first;
    final words = [
      for (final w in state.practiceWords(40, _rng))
        if (w.terms.containsKey(lang)) w,
    ];
    final extra = [
      for (final w in state.dict.words)
        if (w.translated && w.terms.containsKey(lang) && !words.any((x) => x.id == w.id)) w,
    ];
    setState(() {
      _pool = [...words, ...extra];
      _phase = _Phase.playing;
      _right = 0;
      _wrong = 0;
      _streak = 0;
      _bestStreak = 0;
      _ticks = 0;
      _cardNo = 0;
      _newRecord = false;
      _flash = null;
      _lockedUntil = 0;
      _card = _nextCard(lang);
    });
    _timer?.cancel();
    _timer = Timer.periodic(_tick, (_) {
      if (!mounted) return;
      setState(() => _ticks++);
      if (_ticks >= _totalTicks) _finish(state);
    });
  }

  SpeedCard _nextCard(String lang) {
    // Ưu tiên từ trong sổ (đứng đầu pool) ở các thẻ đầu, sau đó bốc ngẫu nhiên.
    final w = _cardNo < min(10, _pool.length) ? _pool[_cardNo] : _pool[_rng.nextInt(_pool.length)];
    _cardNo++;
    return makeSpeedCard(w, _pool, lang, _rng);
  }

  void _answer(AppState state, bool saysTrue) {
    final card = _card;
    if (card == null || _phase != _Phase.playing || _locked) return;
    final ok = saysTrue == card.isTrue;
    final lang = _lang ?? state.langs.first;
    hapticAnswer(ok);
    state.recordReview(card.word, lang: lang, correct: ok, mode: ReviewMode.speed, schedule: false);
    setState(() {
      _flash = ok;
      if (ok) {
        _right++;
        _streak++;
        _bestStreak = max(_bestStreak, _streak);
      } else {
        _wrong++;
        _streak = 0;
        _lockedUntil = _ticks + wrongLock.inMilliseconds ~/ _tick.inMilliseconds;
      }
      _card = _nextCard(lang);
    });
  }

  void _finish(AppState state) {
    _timer?.cancel();
    _timer = null;
    final record = state.recordSpeedScore(_score);
    setState(() {
      _phase = _Phase.over;
      _newRecord = record;
    });
    if (record) celebrate(context, 'Kỷ lục mới: $_score điểm! 🏆');
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Đúng hay Sai')),
      body: switch (_phase) {
        _Phase.ready => _ready(state),
        _Phase.playing => _playing(state),
        _Phase.over => _over(state),
      },
    );
  }

  Widget _ready(AppState state) {
    final lang = _lang ?? state.langs.first;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Icon(Icons.timer_rounded, size: 72, color: Brand.orange),
        const SizedBox(height: 12),
        Text(
          'Trong ${widget.round.inSeconds} giây, xem ảnh và tên rồi bấm Đúng hoặc Sai. '
          'Đúng được 1 điểm, sai bị trừ 1 điểm và phải chờ một chút mới bấm tiếp được.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, color: context.ink),
        ),
        if (state.bestSpeed != null) ...[
          const SizedBox(height: 8),
          Text(
            'Kỷ lục: ${state.bestSpeed} điểm',
            key: const Key('speed-best'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700, color: Brand.orange),
          ),
        ],
        if (state.langs.length > 1) ...[
          const SizedBox(height: 20),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in state.langs)
                ChoiceChip(
                  key: Key('speed-lang-$c'),
                  label: Text(languageOf(c).name),
                  selected: c == lang,
                  onSelected: (_) => setState(() => _lang = c),
                ),
            ],
          ),
        ],
        const SizedBox(height: 24),
        FilledButton.icon(
          key: const Key('speed-start'),
          onPressed: () => _start(state),
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Bắt đầu'),
        ),
      ],
    );
  }

  Widget _playing(AppState state) {
    final card = _card!;
    final left = 1 - _ticks / _totalTicks;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.timer_outlined, color: _secondsLeft <= 10 ? Brand.orange : context.muted),
              const SizedBox(width: 6),
              Text(
                '$_secondsLeft giây',
                key: const Key('speed-time'),
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: _secondsLeft <= 10 ? Brand.orange : context.ink,
                ),
              ),
              const Spacer(),
              if (_streak >= 3)
                Text('🔥 $_streak  ', style: const TextStyle(fontWeight: FontWeight.w800)),
              Text(
                '$_score điểm',
                key: const Key('speed-score'),
                style: const TextStyle(fontWeight: FontWeight.w800, color: Brand.teal, fontSize: 18),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: left,
              minHeight: 6,
              color: left < 0.17 ? Brand.orange : Brand.teal,
            ),
          ),
          const Spacer(),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
            child: Column(
              key: ValueKey(_cardNo),
              children: [
                ObjectThumb(
                  card.word,
                  key: const Key('speed-photo'),
                  imagePath: state.savedOf(card.word)?.imagePath,
                  size: 200,
                  radius: 32,
                ),
                const SizedBox(height: 18),
                Text(
                  card.shown,
                  key: const Key('speed-name'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: context.ink),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: _flash == null ? 0 : 1,
            child: Icon(
              _flash == true ? Icons.check_circle_rounded : Icons.cancel_rounded,
              key: ValueKey('flash-$_cardNo'),
              color: _flash == true ? Brand.teal : Brand.orange,
              size: 32,
            ),
          ),
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: PressScale(
                  child: FilledButton.icon(
                    key: const Key('speed-false'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Brand.orange,
                      minimumSize: const Size.fromHeight(64),
                    ),
                    onPressed: _locked ? null : () => _answer(state, false),
                    icon: const Icon(Icons.close_rounded, size: 28),
                    label: const Text('Sai', style: TextStyle(fontSize: 20)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PressScale(
                  child: FilledButton.icon(
                    key: const Key('speed-true'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Brand.teal,
                      minimumSize: const Size.fromHeight(64),
                    ),
                    onPressed: _locked ? null : () => _answer(state, true),
                    icon: const Icon(Icons.check_rounded, size: 28),
                    label: const Text('Đúng', style: TextStyle(fontSize: 20)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _over(AppState state) {
    return Center(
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
              // Vòng điểm lớn ở giữa màn (thử máy 16/12: màn kết quả trống nửa trên).
              child: Container(
                width: 168,
                height: 168,
                decoration: const BoxDecoration(shape: BoxShape.circle, gradient: Brand.gradient),
                alignment: Alignment.center,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _newRecord ? Icons.emoji_events_rounded : Icons.timer_off_rounded,
                      size: 30,
                      color: Colors.white,
                    ),
                    Text(
                      '$_score',
                      style: const TextStyle(
                        fontSize: 56,
                        height: 1.1,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const Text('điểm', style: TextStyle(color: Colors.white70)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Hết giờ! $_score điểm',
              key: const Key('speed-final'),
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: context.ink),
            ),
            const SizedBox(height: 6),
            Text(
              'Đúng $_right · Sai $_wrong · Chuỗi đúng dài nhất $_bestStreak',
              style: TextStyle(color: context.muted),
            ),
            const SizedBox(height: 6),
            Text(
              _newRecord ? 'Kỷ lục mới!' : 'Kỷ lục: ${state.bestSpeed ?? 0} điểm',
              key: const Key('speed-record'),
              style: const TextStyle(fontWeight: FontWeight.w700, color: Brand.orange),
            ),
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('speed-again'),
              onPressed: () {
                _rng = Random(widget.seed);
                _start(state);
              },
              child: const Text('Chơi lại'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).maybePop(),
              child: const Text('Xong'),
            ),
          ],
        ),
      ),
    );
  }
}
