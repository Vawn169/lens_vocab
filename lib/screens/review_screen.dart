import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/daily.dart';
import '../data/language.dart';
import '../data/review.dart';
import '../data/sentence_drill.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import 'flashcard_screen.dart';
import 'match_screen.dart';
import 'quiz_screen.dart';
import 'sentence_screen.dart';
import 'speed_screen.dart';
import 'spell_screen.dart';

/// Tab Ôn tập: từ của ngày (CN 25), mục tiêu hằng ngày (CN 29), số từ đến hạn (CN 20),
/// đố vui gồm cả câu nghe (CN 18 + 30), thẻ lật (CN 19), ghép cặp (CN 31), săn đồ vật (CN 22).
class ReviewScreen extends StatelessWidget {
  const ReviewScreen({super.key, this.onHunt, this.seed});

  /// Mở màn chụp để đi săn đồ vật.
  final VoidCallback? onHunt;

  /// Cho test cố định đồ vật cần săn.
  final int? seed;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final due = state.dueWords().length;
    final boxes = state.boxCounts();
    void open(Widget page) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ôn tập'),
        actions: [
          Container(
            key: const Key('review-streak'),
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
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: staggered([
          const _WordOfDayCard(),
          const _DailyGoalCard(),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '$due',
                        key: const Key('due-count'),
                        style: const TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w800,
                          color: Brand.teal,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          state.saved.isEmpty
                              ? 'Sổ từ đang trống. Lưu vài từ để bắt đầu ôn nhé.'
                              : (due == 0
                                    ? 'Hôm nay đã ôn xong, quay lại vào ngày mai nhé!'
                                    : 'từ cần ôn hôm nay'),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: context.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (state.saved.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        for (var b = 0; b < boxes.length; b++) ...[
                          if (b > 0) const SizedBox(width: 6),
                          Expanded(
                            child: _BoxCell(box: b + 1, count: boxes[b]),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Trả lời đúng thì từ lên hộp sau và lâu hơn mới phải ôn lại (${Leitner.intervalDays.skip(1).join(', ')} ngày). Trả lời sai thì về hộp 1 và được hỏi lại ngay.',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const _Section('BÀI TẬP THEO CÂU'),
          _SentenceCard(open: open),
          const _Section('LUYỆN TỪ'),
          _ModeTile(
            key: const Key('open-quiz'),
            icon: Icons.quiz_rounded,
            color: Brand.blue,
            title: 'Đố vui',
            subtitle: 'Nhìn ảnh chọn tên hoặc nghe chọn ảnh, theo từng ngôn ngữ',
            onTap: () => open(const QuizScreen()),
          ),
          _ModeTile(
            key: const Key('open-flashcards'),
            icon: Icons.style_rounded,
            color: Brand.teal,
            title: 'Thẻ lật',
            subtitle: 'Xem ảnh, nhớ tên rồi lật thẻ kiểm tra',
            onTap: () => open(const FlashcardScreen()),
          ),
          _ModeTile(
            key: const Key('open-match'),
            icon: Icons.extension_rounded,
            color: Brand.blue,
            title: 'Ghép cặp',
            subtitle: state.bestMatchTime == null
                ? 'Nối 5 ảnh với 5 tên, càng nhanh càng tốt'
                : 'Nối ảnh với tên · kỷ lục ${formatMatchTime(state.bestMatchTime!)}',
            onTap: () => open(const MatchScreen()),
          ),
          _ModeTile(
            key: const Key('open-typing'),
            icon: Icons.keyboard_rounded,
            color: Brand.teal,
            title: 'Gõ từ',
            subtitle: 'Nhìn ảnh, gõ tên tiếng Anh; có gợi ý chữ cái',
            onTap: () => open(const SpellScreen(kind: SpellKind.typing)),
          ),
          _ModeTile(
            key: const Key('open-scramble'),
            icon: Icons.abc_rounded,
            color: Brand.blue,
            title: 'Xếp chữ cái',
            subtitle: 'Chạm các chữ cái bị xáo trộn theo đúng thứ tự',
            onTap: () => open(const SpellScreen(kind: SpellKind.scramble)),
          ),
          _ModeTile(
            key: const Key('open-speed'),
            icon: Icons.timer_rounded,
            color: Brand.orange,
            title: 'Đúng hay Sai',
            subtitle: state.bestSpeed == null
                ? 'Ảnh và tên có khớp không? 60 giây, càng nhiều càng tốt'
                : 'Ảnh và tên có khớp không? · kỷ lục ${state.bestSpeed} điểm',
            onTap: () => open(const SpeedScreen()),
          ),
          const _Section('SĂN ĐỒ VẬT'),
          _HuntCard(onHunt: onHunt, seed: seed),
        ]),
      ),
    );
  }
}

/// Tiêu đề nhỏ chia nhóm trong tab Ôn tập.
class _Section extends StatelessWidget {
  const _Section(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 6),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          letterSpacing: 1,
          fontWeight: FontWeight.w800,
          color: context.muted,
        ),
      ),
    );
  }
}

/// Bài tập theo câu tiếng Anh: 3 dạng, bấm từng dạng hoặc trộn cả ba.
class _SentenceCard extends StatelessWidget {
  const _SentenceCard({required this.open});

  final void Function(Widget page) open;

  @override
  Widget build(BuildContext context) {
    Widget kind(Key key, IconData icon, String label, SentenceKind k) =>
        Expanded(
          child: PressScale(
            child: Material(
              color: Brand.teal.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                key: key,
                borderRadius: BorderRadius.circular(14),
                onTap: () => open(SentenceScreen(kind: k)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Column(
                    children: [
                      Icon(icon, color: Brand.teal, size: 28),
                      const SizedBox(height: 6),
                      Text(
                        label,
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Học từ trong câu tiếng Anh, từ đến hạn ôn được hỏi trước.',
              style: TextStyle(color: context.muted),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                kind(
                  const Key('open-cloze'),
                  Icons.edit_note_rounded,
                  'Điền từ',
                  SentenceKind.cloze,
                ),
                const SizedBox(width: 8),
                kind(
                  const Key('open-listen-sentence'),
                  Icons.hearing_rounded,
                  'Nghe câu',
                  SentenceKind.listen,
                ),
                const SizedBox(width: 8),
                kind(
                  const Key('open-order'),
                  Icons.view_week_rounded,
                  'Ghép câu',
                  SentenceKind.order,
                ),
              ],
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              key: const Key('open-sentence'),
              onPressed: () => open(const SentenceScreen()),
              icon: const Icon(Icons.shuffle_rounded),
              label: const Text('Trộn cả ba dạng'),
            ),
          ],
        ),
      ),
    );
  }
}

/// CN 29: chọn số lượt ôn mỗi ngày (5 / 10 / 20).
Future<void> showDailyGoalPicker(BuildContext context, AppState state) async {
  final goal = await showDialog<int>(
    context: context,
    builder: (c) => SimpleDialog(
      title: const Text('Mục tiêu mỗi ngày'),
      children: [
        for (final g in dailyGoalOptions)
          ListTile(
            key: Key('goal-$g'),
            leading: Icon(
              g == state.dailyGoal
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: Brand.teal,
            ),
            title: Text('$g lượt ôn'),
            onTap: () => Navigator.pop(c, g),
          ),
      ],
    ),
  );
  if (goal != null) state.setDailyGoal(goal);
}

/// CN 25: một đồ vật trong từ điển chưa có trong sổ, cố định trong ngày.
class _WordOfDayCard extends StatelessWidget {
  const _WordOfDayCard();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final w = state.wordOfDay();
    if (w == null) return const SizedBox.shrink();
    final lang = state.langs.first;
    final saved = state.isSaved(w);
    return Card(
      key: const Key('wotd'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'TỪ CỦA NGÀY',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
                color: Brand.orange,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                ObjectThumb(w, size: 64, radius: 16),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        w.vi,
                        key: const Key('wotd-vi'),
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: context.ink,
                        ),
                      ),
                      Text(
                        '${languageOf(lang).name}: ${w.nameIn(lang)}',
                        key: const Key('wotd-term'),
                        style: TextStyle(color: context.muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('wotd-speak'),
                  tooltip: 'Nghe phát âm',
                  icon: const Icon(Icons.volume_up_rounded, color: Brand.blue),
                  onPressed: () => speakText(context, w.nameIn(lang), lang),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: saved
                  ? const OutlinedButton(
                      key: Key('wotd-saved'),
                      onPressed: null,
                      child: Text('Đã có trong sổ từ'),
                    )
                  : FilledButton.icon(
                      key: const Key('wotd-save'),
                      onPressed: () {
                        state.save(w);
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              content: Text('Đã lưu "${w.vi}" vào sổ từ'),
                            ),
                          );
                      },
                      icon: const Icon(Icons.bookmark_add_rounded),
                      label: const Text('Lưu vào sổ'),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// CN 29: vòng tiến độ "x / mục tiêu" lượt ôn hôm nay.
class _DailyGoalCard extends StatelessWidget {
  const _DailyGoalCard();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final done = state.reviewsToday();
    final goal = state.dailyGoal;
    final reached = done >= goal;
    return Card(
      child: InkWell(
        key: const Key('daily-goal-card'),
        borderRadius: BorderRadius.circular(20),
        onTap: () => showDailyGoalPicker(context, state),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              SizedBox(
                width: 64,
                height: 64,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      key: const Key('daily-goal-ring'),
                      value: (done / goal).clamp(0.0, 1.0),
                      strokeWidth: 7,
                      backgroundColor: Brand.teal.withValues(alpha: 0.15),
                      color: reached ? Brand.orange : Brand.teal,
                      semanticsLabel: 'Đã ôn $done trên $goal lượt hôm nay',
                    ),
                    Center(
                      child: Text(
                        // Không hiện số vượt mục tiêu như "151/10" (thử máy 16/12).
                        '${min(done, goal)}/$goal',
                        key: const Key('daily-goal-text'),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: context.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: reached
                    ? Text(
                        'Tuyệt vời! Bạn đã đạt mục tiêu hôm nay 🎉'
                        '${done > goal ? ' Đã ôn $done lượt.' : ''}',
                        key: const Key('goal-reached'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Brand.orange,
                        ),
                      )
                    : Text(
                        'Mục tiêu hôm nay: $goal lượt ôn. Còn ${goal - done} lượt nữa.',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: context.ink,
                        ),
                      ),
              ),
              Icon(Icons.tune_rounded, color: context.faintIcon),
            ],
          ),
        ),
      ),
    );
  }
}

class _BoxCell extends StatelessWidget {
  const _BoxCell({required this.box, required this.count});

  final int box;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('box-$box'),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: Brand.blue.withValues(alpha: 0.06 + 0.04 * box),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            '$count',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: context.ink,
            ),
          ),
          Text(
            'Hộp $box',
            style: TextStyle(fontSize: 11, color: context.muted),
          ),
        ],
      ),
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.15),
          child: Icon(icon, color: color),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        onTap: onTap,
      ),
    );
  }
}

/// CN 22: săn đồ vật. 5 đồ vật cần tìm; chụp đúng ở tab Quét thì được [huntPointsEach] điểm.
class _HuntCard extends StatelessWidget {
  const _HuntCard({this.onHunt, this.seed});

  final VoidCallback? onHunt;
  final int? seed;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final h = state.hunt;
    final lang = state.langs.first;
    void start() => state.startHunt(pickHuntTargets(state.dict, Random(seed)));

    return Card(
      key: const Key('hunt-card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: Brand.orange.withValues(alpha: 0.15),
                  child: const Icon(
                    Icons.travel_explore_rounded,
                    color: Brand.orange,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Săn đồ vật',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: context.ink,
                    ),
                  ),
                ),
                if (h != null)
                  Text(
                    '${h.score} điểm',
                    key: const Key('hunt-score'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Brand.orange,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (h == null || !h.active) ...[
              Text(
                h == null
                    ? 'App đưa ra $huntSize đồ vật, bạn tìm quanh nhà và chụp lại. Mỗi đồ vật chụp đúng được $huntPointsEach điểm.'
                    : 'Lượt trước: tìm được ${h.found.length}/${h.targets.length} đồ vật. Kỷ lục: ${state.bestHuntScore} điểm.',
                style: TextStyle(color: context.muted),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const Key('hunt-start'),
                onPressed: start,
                icon: const Icon(Icons.flag_rounded),
                label: Text(h == null ? 'Bắt đầu săn' : 'Săn lượt mới'),
              ),
            ] else ...[
              Text(
                'Đã tìm ${h.found.length}/${h.targets.length}. Chụp ở tab Quét, đúng đồ vật là được tính điểm.',
                style: TextStyle(color: context.muted),
              ),
              const SizedBox(height: 8),
              for (final label in h.targets)
                Builder(
                  builder: (context) {
                    final w = state.dict.lookup(label);
                    final done = h.found.contains(label);
                    return ListTile(
                      key: Key('hunt-target-$label'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: ObjectThumb(w, size: 40, radius: 10),
                      title: Text(
                        w.vi,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          decoration: done ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      subtitle: Text(
                        '${languageOf(lang).name}: ${w.nameIn(lang)}',
                      ),
                      trailing: Icon(
                        done
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color: done ? Brand.teal : context.ghost,
                      ),
                    );
                  },
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('hunt-end'),
                      onPressed: state.endHunt,
                      child: const Text('Kết thúc'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('hunt-go'),
                      onPressed: onHunt,
                      icon: const Icon(Icons.photo_camera_rounded),
                      label: const Text('Đi săn'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
