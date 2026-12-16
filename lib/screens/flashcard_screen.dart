import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/language.dart';
import '../data/repository.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

/// CN 19: thẻ lật. Mặt trước là ảnh đồ vật, chạm để lật ra mặt sau có tên theo các ngôn ngữ đang học.
///
/// Bộ thẻ là các từ trong sổ đã đến hạn ôn (Leitner); [all] = true thì ôn cả sổ.
/// "Chưa nhớ" đưa thẻ xuống cuối bộ để gặp lại trong lượt này (một lần) và đưa từ về hộp 1.
class FlashcardScreen extends StatefulWidget {
  const FlashcardScreen({super.key, this.all = false});

  final bool all;

  @override
  State<FlashcardScreen> createState() => _FlashcardScreenState();
}

class _FlashcardScreenState extends State<FlashcardScreen> {
  List<SavedWord>? _deck;
  int _i = 0;
  bool _flipped = false;
  int _known = 0;
  late bool _all = widget.all;

  /// Từ đã đổi lịch ôn / đã cho xuống cuối bộ trong lượt này.
  final _scheduled = <String>{};
  final _requeued = <String>{};

  void _answer(AppState state, SavedWord s, bool remembered) {
    final first = _scheduled.add(s.word.id);
    state.recordReview(
      s.word,
      lang: state.langs.first,
      correct: remembered,
      mode: ReviewMode.flashcard,
      schedule: first,
    );
    setState(() {
      if (remembered) {
        if (first) _known++;
      } else if (_requeued.add(s.word.id)) {
        _deck!.add(s);
      }
      _i++;
      _flipped = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final deck = _deck ??= _all ? state.wordsByPriority() : state.dueWords();

    final Widget body;
    if (state.saved.isEmpty) {
      body = const _Message(
        icon: Icons.menu_book_outlined,
        title: 'Sổ từ đang trống',
        body: 'Chụp và lưu vài đồ vật trước, rồi quay lại ôn bằng thẻ lật nhé.',
      );
    } else if (deck.isEmpty) {
      body = _Message(
        icon: Icons.task_alt_rounded,
        title: 'Hôm nay đã ôn xong',
        body: 'Chưa có từ nào đến hạn ôn. Bạn vẫn có thể ôn thêm cả sổ từ.',
        action: FilledButton(
          key: const Key('review-all'),
          onPressed: () => setState(() {
            _all = true;
            _deck = null;
          }),
          child: const Text('Ôn thêm cả sổ từ'),
        ),
      );
    } else if (_i >= deck.length) {
      body = _Message(
        icon: Icons.emoji_events_rounded,
        title: 'Xong lượt ôn!',
        body:
            'Nhớ ngay $_known/${_scheduled.length} thẻ. Thẻ chưa nhớ sẽ được hỏi lại sớm hơn.',
        action: FilledButton(
          key: const Key('fc-done'),
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('Xong'),
        ),
      );
    } else {
      body = _card(state, deck[_i], deck.length);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Thẻ lật')),
      body: body,
    );
  }

  Widget _card(AppState state, SavedWord s, int total) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        Row(
          children: [
            Text(
              'Thẻ ${_i + 1}/$total',
              key: const Key('fc-progress'),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: context.ink,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(value: _i / total, minHeight: 8),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        GestureDetector(
          key: const Key('fc-card'),
          onTap: () => setState(() => _flipped = !_flipped),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: _flipped ? pi : 0),
            duration: const Duration(milliseconds: 350),
            builder: (context, angle, _) {
              final back = angle > pi / 2;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.001)
                  ..rotateY(angle),
                child: back
                    ? Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.rotationY(pi),
                        child: _back(state, s),
                      )
                    : _front(s),
              );
            },
          ),
        ),
        const SizedBox(height: 20),
        if (_flipped)
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('fc-again'),
                  onPressed: () => _answer(state, s, false),
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('Chưa nhớ'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  key: const Key('fc-know'),
                  onPressed: () => _answer(state, s, true),
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Nhớ'),
                ),
              ),
            ],
          )
        else
          Text(
            'Nhớ tên đồ vật này chưa? Chạm vào thẻ để lật.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.muted),
          ),
      ],
    );
  }

  Widget _face({required Widget child}) => Container(
    height: 360,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: context.cardBg,
      borderRadius: BorderRadius.circular(28),
      border: Border.all(color: context.cardBorder, width: 1.5),
      boxShadow: const [
        BoxShadow(
          color: Color(0x14000000),
          blurRadius: 16,
          offset: Offset(0, 6),
        ),
      ],
    ),
    child: child,
  );

  Widget _front(SavedWord s) => _face(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ObjectThumb(s.word, imagePath: s.imagePath, size: 220, radius: 28),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.touch_app_rounded, color: context.faintIcon, size: 18),
            Text(' Chạm để lật', style: TextStyle(color: context.faint)),
          ],
        ),
      ],
    ),
  );

  Widget _back(AppState state, SavedWord s) {
    final w = s.word;
    return _face(
      child: Column(
        key: const Key('fc-back'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            w.vi,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: context.ink,
            ),
          ),
          if (!w.translated)
            Text(
              'chưa có bản dịch',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.faint),
            ),
          const Divider(height: 24),
          Expanded(
            child: ListView(
              children: [
                for (final code in state.langs)
                  if (w.terms[code] case final t?)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          LangChip(languageOf(code)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t.text,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: context.ink,
                                  ),
                                ),
                                if (t.reading != null)
                                  Text(
                                    t.reading!,
                                    style: TextStyle(
                                      color: context.muted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Nghe phát âm',
                            icon: const Icon(
                              Icons.volume_up_rounded,
                              color: Brand.blue,
                            ),
                            onPressed: () => speakText(context, t.text, code),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: Brand.teal),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: context.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.muted, height: 1.4),
            ),
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}
