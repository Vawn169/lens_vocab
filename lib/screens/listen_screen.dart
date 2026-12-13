import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/language.dart';
import '../data/repository.dart';
import '../data/word.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

const listenLength = 5;

class _Question {
  _Question(this.word, this.lang, this.options);

  final Word word;
  final String lang;
  final List<Word> options;
}

/// CN 30: đố nghe. App đọc tên đồ vật bằng một ngôn ngữ học, người dùng chọn đúng ảnh trong 4 ảnh.
/// Mỗi câu trả lời ghi vào bảng `reviews` với kiểu `listen`; lần trả lời đầu của mỗi từ mới đổi lịch ôn.
class ListenScreen extends StatefulWidget {
  const ListenScreen({super.key, this.seed});

  /// Cho test cố định câu hỏi.
  final int? seed;

  @override
  State<ListenScreen> createState() => _ListenScreenState();
}

class _ListenScreenState extends State<ListenScreen> {
  late Random _rng = Random(widget.seed);
  List<_Question>? _qs;
  int _i = 0;
  int _score = 0;
  Word? _picked;
  int _spokenFor = -1;
  final _scheduled = <String>{};

  List<_Question> _make(AppState state) {
    final all = [
      for (final w in state.dict.words)
        if (w.translated) w,
    ];
    return [
      for (final w in state.practiceWords(listenLength, _rng))
        () {
          final langs = state.langs.where(w.terms.containsKey).toList();
          final lang = langs.isEmpty ? 'en' : langs[_rng.nextInt(langs.length)];
          final others = all.where((x) => x.id != w.id).toList()..shuffle(_rng);
          return _Question(w, lang, [w, ...others.take(3)]..shuffle(_rng));
        }(),
    ];
  }

  void _speak(_Question q, {bool quiet = false}) =>
      speakText(context, q.word.nameIn(q.lang), q.lang, quiet: quiet);

  void _answer(AppState state, _Question q, Word o) {
    if (_picked != null) return;
    final ok = o.id == q.word.id;
    setState(() {
      _picked = o;
      if (ok) _score++;
    });
    state.recordReview(
      q.word,
      lang: q.lang,
      correct: ok,
      mode: ReviewMode.listen,
      schedule: _scheduled.add(q.word.id),
    );
  }

  void _restart() => setState(() {
    _rng = Random(widget.seed);
    _qs = null;
    _i = 0;
    _score = 0;
    _picked = null;
    _spokenFor = -1;
    _scheduled.clear();
  });

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final qs = _qs ??= _make(state);
    if (qs.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Đố nghe')),
        body: const Center(child: Text('Chưa có từ nào để hỏi.')),
      );
    }
    if (_i >= qs.length) return _summary(qs.length);
    final q = qs[_i];
    // Tự đọc 1 lần khi sang câu mới.
    if (_spokenFor != _i) {
      _spokenFor = _i;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _speak(q, quiet: true);
      });
    }
    final lang = languageOf(q.lang);
    return Scaffold(
      appBar: AppBar(title: const Text('Đố nghe')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Text(
            'Câu ${_i + 1}/${qs.length}',
            style: const TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: (_i + (_picked == null ? 0 : 1)) / qs.length,
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
          ),
          const SizedBox(height: 20),
          Center(
            child: Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'Nghe tên bằng '),
                  TextSpan(
                    text: lang.name.toLowerCase(),
                    style: TextStyle(
                      color: lang.color,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const TextSpan(text: ' rồi chọn đúng ảnh'),
                ],
              ),
              key: const Key('listen-question'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, color: Brand.ink),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: FilledButton.tonalIcon(
              key: const Key('listen-replay'),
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
                  key: Key('listen-opt-${o.id}'),
                  word: o,
                  imagePath: state.savedOf(o)?.imagePath,
                  // Sau khi chọn thì hiện tên để học luôn.
                  label: _picked == null ? null : o.nameIn(q.lang),
                  state: _picked == null
                      ? null
                      : (o.id == q.word.id
                            ? true
                            : (o.id == _picked!.id ? false : null)),
                  onTap: () => _answer(state, q, o),
                ),
            ],
          ),
          if (_picked != null) ...[
            const SizedBox(height: 16),
            Text(
              _picked!.id == q.word.id
                  ? 'Chính xác!'
                  : 'Chưa đúng. Đáp án: ${q.word.vi} (${q.word.nameIn(q.lang)})',
              key: const Key('listen-feedback'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: _picked!.id == q.word.id
                    ? Brand.teal
                    : Colors.red.shade700,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('listen-next'),
              onPressed: () => setState(() {
                _i++;
                _picked = null;
              }),
              child: Text(_i == qs.length - 1 ? 'Xem kết quả' : 'Câu tiếp'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _summary(int total) => Scaffold(
    appBar: AppBar(title: const Text('Kết quả đố nghe')),
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.hearing_rounded, size: 64, color: Brand.blue),
            const SizedBox(height: 12),
            Text(
              '$_score/$total',
              key: const Key('listen-score'),
              style: const TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.w800,
                color: Brand.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _score * 2 >= total
                  ? 'Tai bạn thính lắm!'
                  : 'Nghe thêm vài lần là quen thôi.',
              style: const TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              key: const Key('listen-again'),
              onPressed: _restart,
              icon: const Icon(Icons.replay_rounded),
              label: const Text('Chơi lượt mới'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Xong'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ImageOption extends StatelessWidget {
  const _ImageOption({
    super.key,
    required this.word,
    required this.imagePath,
    required this.label,
    required this.state,
    required this.onTap,
  });

  final Word word;
  final String? imagePath;
  final String? label;

  /// true = đáp án đúng, false = chọn sai, null = bình thường.
  final bool? state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final border = switch (state) {
      true => Brand.teal,
      false => Colors.red.shade400,
      null => const Color(0xFFE3E8EF),
    };
    return Material(
      color: Colors.white,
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
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Brand.ink,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
