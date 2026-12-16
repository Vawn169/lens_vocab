import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/language.dart';
import '../data/repository.dart';
import '../data/word.dart';
import '../state/app_state.dart';
import '../widgets/celebrate.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';

const quizLength = 5;

/// Dạng câu hỏi của đố vui (CN 18, gộp cả đố nghe CN 30 từ Giai đoạn 8a).
enum QuizKind {
  /// Nhìn ảnh, chọn tên.
  see('Nhìn ảnh chọn tên'),

  /// Nghe tên (TTS), chọn ảnh. Ghi vào `reviews` với kiểu `listen`.
  listen('Nghe chọn ảnh'),

  /// Mỗi câu ngẫu nhiên một trong hai dạng trên.
  mixed('Trộn cả hai');

  const QuizKind(this.label);

  final String label;
}

class _Question {
  _Question(this.word, this.lang, this.options, {this.listen = false});

  final Word word;
  final String lang;
  final List<Word> options;

  /// true = câu nghe chọn ảnh.
  final bool listen;
}

/// CN 18: đố vui. Có 3 dạng câu hỏi ([QuizKind]), mặc định trộn:
/// - Nhìn ảnh đồ vật (ảnh người dùng chụp nếu có), chọn đúng tên trong 4 đáp án.
/// - Nghe tên đồ vật bằng một ngôn ngữ học, chọn đúng ảnh trong 4 ảnh (có nút nghe lại).
///
/// Câu hỏi lấy từ sổ từ, từ đến hạn ôn (Leitner) trước; sổ ít từ thì thêm từ trong từ điển.
/// Mỗi câu trả lời được ghi vào bảng `reviews`; từ sai về hộp 1 nên được hỏi lại sớm hơn.
class QuizScreen extends StatefulWidget {
  const QuizScreen({
    super.key,
    this.seed,
    this.only,
    this.kind = QuizKind.mixed,
  });

  /// Dạng câu hỏi lúc mở màn (người dùng đổi được ở câu 1).
  final QuizKind kind;

  /// Cho test cố định thứ tự câu hỏi.
  final int? seed;

  /// Chỉ hỏi các nhãn này (dùng cho "Ôn lại từ sai").
  final List<String>? only;

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  late Random _rng = Random(widget.seed);
  late List<String>? _only = widget.only;
  late QuizKind _kind = widget.kind;

  /// Ngôn ngữ của cả lượt (Văn góp ý 16/12/2026: không trộn nhiều ngôn ngữ trong một lượt).
  /// null = ngôn ngữ học đầu tiên.
  String? _lang;

  /// Câu đã tự đọc (câu nghe), để chỉ đọc 1 lần mỗi câu.
  int _spokenFor = -1;
  List<_Question>? _qs;
  int _i = 0;
  int _score = 0;
  Word? _picked;

  /// Từ đã đổi lịch ôn trong lượt này (chỉ lần trả lời đầu tiên mới tính).
  final _scheduled = <String>{};

  /// Từ trả lời sai trong lượt này, theo thứ tự.
  final _wrong = <String>[];

  String _langOf(AppState state) {
    final l = _lang;
    return l != null && state.langs.contains(l) ? l : state.langs.first;
  }

  List<_Question> _make(AppState state) {
    final lang = _langOf(state);
    final all = [
      for (final w in state.dict.words)
        if (w.translated && w.terms.containsKey(lang)) w,
    ];
    final List<Word> words;
    if (_only case final only?) {
      words = [
        for (final l in only)
          if (state.dict.lookup(l).terms.containsKey(lang)) state.dict.lookup(l),
      ];
    } else {
      // Chỉ hỏi từ đã có bản dịch: từ đến hạn trước, rồi các từ khác theo thứ tự nên ôn.
      final picked = <String, Word>{};
      for (final s in [...state.dueWords(), ...state.wordsByPriority()]) {
        if (picked.length >= quizLength) break;
        if (s.word.translated && s.word.terms.containsKey(lang)) {
          picked.putIfAbsent(s.word.id, () => s.word);
        }
      }
      // Sổ ít từ (hoặc trống): thêm từ trong từ điển cho đủ câu.
      final extra = all.where((w) => !picked.containsKey(w.id)).toList()
        ..shuffle(_rng);
      words = [...picked.values, ...extra.take(quizLength - picked.length)]
        ..shuffle(_rng);
    }
    final qs = <_Question>[];
    for (final w in words) {
      final others =
          all.where((x) => x.id != w.id && x.terms.containsKey(lang)).toList()
            ..shuffle(_rng);
      final listen = switch (_kind) {
        QuizKind.see => false,
        QuizKind.listen => true,
        QuizKind.mixed => _rng.nextBool(),
      };
      // Câu nghe chọn ảnh: 4 ảnh bất kỳ (không cần có tên ở ngôn ngữ đó).
      final pool = listen
          ? (all.where((x) => x.id != w.id).toList()..shuffle(_rng))
          : others;
      final opts = [w, ...pool.take(3)]..shuffle(_rng);
      qs.add(_Question(w, lang, opts, listen: listen));
    }
    return qs;
  }

  void _answer(AppState state, _Question q, Word o) {
    final ok = o.id == q.word.id;
    setState(() {
      _picked = o;
      if (ok) _score++;
    });
    hapticAnswer(ok);
    if (!ok && !_wrong.contains(q.word.id)) _wrong.add(q.word.id);
    state.recordReview(
      q.word,
      lang: q.lang,
      correct: ok,
      mode: q.listen ? ReviewMode.listen : ReviewMode.quiz,
      schedule: _scheduled.add(q.word.id),
    );
  }

  void _restart({List<String>? only}) => setState(() {
    _rng = Random(widget.seed);
    _only = only;
    _qs = null;
    _i = 0;
    _score = 0;
    _picked = null;
    _spokenFor = -1;
    _scheduled.clear();
    _wrong.clear();
  });

  void _speak(_Question q, {bool quiet = false}) =>
      speakText(context, q.word.nameIn(q.lang), q.lang, quiet: quiet);

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final qs = _qs ??= _make(state);
    if (qs.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Đố vui')),
        body: const Center(child: Text('Chưa có từ nào để hỏi.')),
      );
    }
    if (_i >= qs.length) {
      final wrong = [..._wrong];
      return _Summary(
        score: _score,
        total: qs.length,
        wrong: wrong.length,
        onAgain: _restart,
        onRetryWrong: wrong.isEmpty ? null : () => _restart(only: wrong),
      );
    }
    final q = qs[_i];
    final lang = languageOf(q.lang);
    // Câu nghe: tự đọc 1 lần khi mở câu.
    if (q.listen && _spokenFor != _i) {
      _spokenFor = _i;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _speak(q, quiet: true);
      });
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Đố vui'),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Brand.orange.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.local_fire_department_rounded,
                  color: Brand.orange,
                  size: 18,
                ),
                Text(
                  ' ${state.streakDays} ngày',
                  style: const TextStyle(
                    color: Brand.orange,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Row(
            children: [
              Text(
                'Câu ${_i + 1}/${qs.length}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: context.ink,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: (_i + (_picked == null ? 0 : 1)) / qs.length,
                    minHeight: 8,
                  ),
                ),
              ),
            ],
          ),
          // Chọn ngôn ngữ và dạng câu hỏi: chỉ ở câu 1 khi chưa trả lời (đổi thì làm lượt mới).
          if (_i == 0 && _picked == null && _only == null && state.langs.length > 1) ...[
            const SizedBox(height: 12),
            Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final c in state.langs)
                    Padding(
                      padding: EdgeInsets.zero,
                      child: ChoiceChip(
                        key: Key('quiz-lang-$c'),
                        label: Text(languageOf(c).name),
                        selected: c == _langOf(state),
                        onSelected: (_) {
                          _restart();
                          setState(() => _lang = c);
                        },
                      ),
                    ),
                ],
            ),
          ],
          if (_i == 0 && _picked == null && _only == null) ...[
            const SizedBox(height: 12),
            SegmentedButton<QuizKind>(
              segments: [
                for (final k in QuizKind.values)
                  ButtonSegment(
                    value: k,
                    label: Text(
                      k.label,
                      key: Key('kind-${k.name}'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
              ],
              selected: {_kind},
              showSelectedIcon: false,
              onSelectionChanged: (v) {
                final k = v.first;
                _restart();
                setState(() => _kind = k);
              },
            ),
          ],
          if (q.listen)
            ..._listenBody(state, q, lang)
          else
            ..._seeBody(state, q, lang),
          if (_picked != null) ...[
            const SizedBox(height: 6),
            Text(
              _picked!.id == q.word.id
                  ? 'Chính xác! ${q.word.vi} = ${q.word.terms[q.lang]!.text}'
                  : 'Chưa đúng. Đáp án: ${q.word.terms[q.lang]!.text} (${q.word.vi})',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: _picked!.id == q.word.id
                    ? Brand.teal
                    : Colors.red.shade700,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('quiz-next'),
              onPressed: () {
                // CN 28: lượt đố vui đủ câu (không phải lượt làm lại câu sai) mà đúng hết.
                if (_i == qs.length - 1 &&
                    _only == null &&
                    qs.length >= quizLength) {
                  state.recordQuizResult(_score, qs.length);
                }
                if (_i == qs.length - 1 && _score == qs.length) {
                  celebrate(context, 'Đúng hết $_score/${qs.length}! 🎉');
                }
                setState(() {
                  _i++;
                  _picked = null;
                });
              },
              child: Text(_i == qs.length - 1 ? 'Xem kết quả' : 'Câu tiếp'),
            ),
          ],
        ],
      ),
    );
  }

  /// Câu nhìn ảnh chọn tên.
  List<Widget> _seeBody(AppState state, _Question q, Language lang) => [
    const SizedBox(height: 20),
    Center(
      child: ObjectThumb(
        q.word,
        imagePath: state.savedOf(q.word)?.imagePath,
        size: 170,
        radius: 32,
      ),
    ),
    const SizedBox(height: 20),
    Text.rich(
      TextSpan(
        children: [
          const TextSpan(text: 'Đồ vật này trong '),
          TextSpan(
            text: lang.name.toLowerCase(),
            style: TextStyle(color: lang.color, fontWeight: FontWeight.w800),
          ),
          const TextSpan(text: ' là gì?'),
        ],
      ),
      key: const Key('quiz-question'),
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: context.ink,
      ),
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
        onTap: _picked != null ? null : () => _answer(state, q, o),
      ),
      const SizedBox(height: 10),
    ],
  ];

  /// Câu nghe chọn ảnh (CN 30 cũ).
  List<Widget> _listenBody(AppState state, _Question q, Language lang) => [
    const SizedBox(height: 20),
    Text.rich(
      TextSpan(
        children: [
          const TextSpan(text: 'Nghe tên bằng '),
          TextSpan(
            text: lang.name.toLowerCase(),
            style: TextStyle(color: lang.color, fontWeight: FontWeight.w800),
          ),
          const TextSpan(text: ' rồi chọn đúng ảnh'),
        ],
      ),
      key: const Key('quiz-question'),
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: context.ink,
      ),
    ),
    const SizedBox(height: 12),
    Center(
      child: FilledButton.tonalIcon(
        key: const Key('quiz-replay'),
        onPressed: () => _speak(q),
        icon: const Icon(Icons.volume_up_rounded),
        label: const Text('Nghe lại'),
      ),
    ),
    const SizedBox(height: 16),
    GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      children: [
        for (final o in q.options)
          _ImageOption(
            key: Key('opt-${o.id}'),
            word: o,
            // Chỉ dùng hình minh họa: trộn ảnh tự chụp với icon trông lạ và lộ đáp án
            // (Văn góp ý 16/12/2026).
            imagePath: null,
            // Sau khi chọn thì hiện tên để học luôn.
            label: _picked == null ? null : o.nameIn(q.lang),
            state: _picked == null
                ? null
                : (o.id == q.word.id
                      ? true
                      : (o.id == _picked!.id ? false : null)),
            onTap: _picked != null ? null : () => _answer(state, q, o),
          ),
      ],
    ),
    const SizedBox(height: 10),
  ];
}

enum _OptState { idle, correct, wrong, dim }

class _Option extends StatelessWidget {
  const _Option({
    super.key,
    required this.text,
    this.reading,
    required this.state,
    this.onTap,
  });

  final String text;
  final String? reading;
  final _OptState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, border, icon) = switch (state) {
      _OptState.correct => (
        Brand.teal.withValues(alpha: 0.12),
        Brand.teal,
        Icons.check_circle_rounded,
      ),
      _OptState.wrong => (
        Colors.red.withValues(alpha: 0.08),
        Colors.red.shade400,
        Icons.cancel_rounded,
      ),
      _ => (context.cardBg, context.cardBorder, null),
    };
    // Đúng thì nảy lên, sai thì rung ngang.
    return Pop(
      active: state == _OptState.correct,
      child: Shake(
      active: state == _OptState.wrong,
      child: AnimatedOpacity(
      duration: const Duration(milliseconds: 250),
      opacity: state == _OptState.dim ? 0.5 : 1,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border, width: 1.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        text,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: context.ink,
                        ),
                      ),
                      if (reading != null)
                        Text(
                          reading!,
                          style: TextStyle(color: context.muted),
                        ),
                    ],
                  ),
                ),
                if (icon != null) Icon(icon, color: border),
              ],
            ),
          ),
        ),
      ),
    ),
    ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.score,
    required this.total,
    required this.wrong,
    required this.onAgain,
    this.onRetryWrong,
  });

  final int score;
  final int total;
  final int wrong;
  final VoidCallback onAgain;

  /// null khi không có từ sai.
  final VoidCallback? onRetryWrong;

  @override
  Widget build(BuildContext context) {
    final good = score * 2 >= total;
    return Scaffold(
      appBar: AppBar(title: const Text('Kết quả ôn tập')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 170,
              height: 170,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: score / total,
                      strokeWidth: 14,
                      backgroundColor: const Color(0xFFE3E8EF),
                    ),
                  ),
                  Text(
                    '$score/$total',
                    key: const Key('quiz-score'),
                    style: TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w800,
                      color: context.ink,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text(
              good ? 'Tuyệt vời!' : 'Cố lên nhé!',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: context.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              good
                  ? 'Bạn nhớ từ rất tốt.'
                  : 'Ôn lại vài lần nữa là thuộc thôi.',
              style: TextStyle(color: context.muted),
            ),
            if (wrong > 0) ...[
              const SizedBox(height: 6),
              Text(
                'Từ trả lời sai sẽ được hỏi lại sớm hơn.',
                textAlign: TextAlign.center,
                style: TextStyle(color: context.muted),
              ),
            ],
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onAgain,
                child: const Text('Làm lượt mới'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                key: const Key('retry-wrong'),
                onPressed: onRetryWrong,
                child: Text(
                  wrong > 0 ? 'Ôn lại từ sai ($wrong)' : 'Không có từ sai',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ImageOption extends StatelessWidget {
  const _ImageOption({
    super.key,
    required this.word,
    required this.imagePath,
    required this.label,
    required this.state,
    this.onTap,
  });

  final Word word;
  final String? imagePath;
  final String? label;

  /// true = đáp án đúng, false = chọn sai, null = bình thường.
  final bool? state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final border = switch (state) {
      true => Brand.teal,
      false => Colors.red.shade400,
      null => context.cardBorder,
    };
    return Pop(
      active: state == true,
      child: Shake(
      active: state == false,
      child: Material(
      color: context.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: border, width: state == null ? 1.5 : 3),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: ObjectThumb(
                    word,
                    imagePath: imagePath,
                    size: 96,
                    radius: 18,
                  ),
                ),
              ),
              if (label != null)
                Text(
                  label!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: context.ink,
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
    ),
    );
  }
}
