import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/badges.dart';
import '../state/app_state.dart';

/// CN 28: danh sách huy hiệu, đã đạt / chưa đạt kèm tiến độ.
class BadgesScreen extends StatelessWidget {
  const BadgesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final all = state.badges();
    final earned = all.where((b) => b.earned).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Huy hiệu')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text(
            'Đã đạt $earned/${all.length} huy hiệu',
            key: const Key('badges-earned'),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: context.ink,
            ),
          ),
          const SizedBox(height: 10),
          for (final b in all) _BadgeTile(b),
        ],
      ),
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile(this.b);

  final BadgeStatus b;

  @override
  Widget build(BuildContext context) {
    final color = b.earned ? Brand.orange : context.faintIcon;
    return Card(
      key: Key('badge-${b.def.id}'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: color.withValues(alpha: 0.15),
              child: Icon(b.def.icon, color: color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    b.def.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: b.earned ? context.ink : context.muted,
                    ),
                  ),
                  Text(
                    b.def.description,
                    style: TextStyle(color: context.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: b.progress / b.def.target,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                    color: b.earned ? Brand.orange : Brand.teal,
                    backgroundColor: Brand.teal.withValues(alpha: 0.12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            b.earned
                ? const Icon(
                    Icons.check_circle_rounded,
                    color: Brand.orange,
                    semanticLabel: 'Đã đạt',
                  )
                : Text(
                    '${b.progress}/${b.def.target}',
                    key: Key('badge-progress-${b.def.id}'),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: context.muted,
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}
