import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/challenge.dart';
import '../state/app_state.dart';

/// Thẻ "Thử thách hôm nay": 3 nhiệm vụ, mỗi nhiệm vụ có thanh tiến độ chạy mượt.
/// [onTask] = bấm vào một nhiệm vụ chưa xong để đi làm luôn.
class ChallengeCard extends StatelessWidget {
  const ChallengeCard({super.key, this.onTask});

  final void Function(ChallengeKind kind)? onTask;

  static IconData iconOf(ChallengeKind k) => switch (k) {
    ChallengeKind.scan => Icons.photo_camera_rounded,
    ChallengeKind.review => Icons.repeat_rounded,
    ChallengeKind.correct => Icons.check_circle_rounded,
    ChallengeKind.sentence => Icons.short_text_rounded,
    ChallengeKind.speak => Icons.mic_rounded,
    ChallengeKind.save => Icons.bookmark_add_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final tasks = state.challengeToday();
    final done = tasks.where((t) => t.complete).length;
    final all = done == tasks.length;
    return Card(
      key: const Key('challenge-card'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  all ? Icons.emoji_events_rounded : Icons.bolt_rounded,
                  color: Brand.orange,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    all ? 'Đã xong thử thách hôm nay!' : 'Thử thách hôm nay',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: context.ink,
                    ),
                  ),
                ),
                Text(
                  '$done/${tasks.length}',
                  key: const Key('challenge-count'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Brand.orange,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            for (final t in tasks) _row(context, t),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, ChallengeTask t) {
    final color = t.complete ? Brand.teal : Brand.blue;
    return InkWell(
      key: Key('challenge-${t.kind.name}'),
      borderRadius: BorderRadius.circular(10),
      onTap: t.complete || onTask == null ? null : () => onTask!(t.kind),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Icon(
                t.complete ? Icons.check_circle_rounded : iconOf(t.kind),
                key: ValueKey(t.complete),
                color: color,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.kind.title,
                    style: TextStyle(
                      color: context.ink,
                      decoration: t.complete ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: t.progress),
                      duration: const Duration(milliseconds: 600),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, _) => LinearProgressIndicator(
                        value: v,
                        minHeight: 6,
                        color: color,
                        backgroundColor: color.withValues(alpha: 0.15),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '${t.done.clamp(0, t.kind.target)}/${t.kind.target}',
              style: TextStyle(color: context.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
