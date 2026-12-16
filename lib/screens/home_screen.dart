import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/language.dart';
import '../state/app_state.dart';
import '../data/challenge.dart';
import '../widgets/challenge_card.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import 'album_screen.dart';
import 'history_screen.dart';
import 'scan_screen.dart';
import 'sentence_screen.dart';

/// Trang chủ (màn mở app, Văn chốt 16/12/2026: không mở camera ngay). Tóm tắt chuỗi ngày học,
/// mục tiêu hôm nay, từ của ngày, lối tắt và các ảnh vừa quét.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onScan, required this.onReview});

  /// Mở màn chụp ([ScanStart] = việc làm ngay khi mở).
  final void Function(ScanStart start) onScan;

  /// Sang tab Ôn tập.
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final wotd = state.wordOfDay();
    final lang = state.langs.first;
    final recent = state.scans.take(6).toList();
    void open(Widget page) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: staggered([
            Text(
              'Xin chào!',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: context.ink,
              ),
            ),
            Text(
              'Chụp một đồ vật quanh bạn để học từ mới',
              style: TextStyle(color: context.muted),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _Stat(
                    key: const Key('home-streak'),
                    icon: Icons.local_fire_department_rounded,
                    color: Brand.orange,
                    label: 'Chuỗi ngày học',
                    value: '${state.streakDays} ngày',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Stat(
                    key: const Key('home-goal'),
                    icon: Icons.flag_rounded,
                    color: Brand.teal,
                    label: 'Mục tiêu hôm nay',
                    // Đạt rồi thì không hiện số vượt như "19/10" (thử máy 16/12).
                    value: state.reviewsToday() >= state.dailyGoal
                        ? 'Đã đạt ✓'
                        : '${state.reviewsToday()}/${state.dailyGoal} lượt',
                    onTap: onReview,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ChallengeCard(
              onTask: (k) => switch (k) {
                ChallengeKind.scan || ChallengeKind.save => onScan(ScanStart.camera),
                ChallengeKind.sentence => open(const SentenceScreen()),
                _ => onReview(),
              },
            ),
            const SizedBox(height: 12),
            Material(
              color: Brand.teal,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                key: const Key('home-capture'),
                borderRadius: BorderRadius.circular(16),
                onTap: () => onScan(ScanStart.camera),
                child: const Padding(
                  padding: EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(Icons.photo_camera_rounded, color: Colors.white, size: 36),
                      SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Chụp đồ vật',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Biết ngay tên bằng 7 thứ tiếng',
                              style: TextStyle(color: Colors.white70),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: Colors.white),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _Shortcut(
                  key: const Key('home-gallery'),
                  icon: Icons.photo_library_rounded,
                  label: 'Chọn ảnh',
                  onTap: () => onScan(ScanStart.gallery),
                ),
                _Shortcut(
                  key: const Key('home-text'),
                  icon: Icons.text_fields_rounded,
                  label: 'Đọc chữ',
                  onTap: () => onScan(ScanStart.text),
                ),
                _Shortcut(
                  key: const Key('home-sentence'),
                  icon: Icons.short_text_rounded,
                  label: 'Bài tập câu',
                  onTap: () => open(const SentenceScreen()),
                ),
                _Shortcut(
                  key: const Key('home-album'),
                  icon: Icons.collections_bookmark_rounded,
                  label: 'Album',
                  onTap: () => open(AlbumScreen(onScan: () => onScan(ScanStart.camera))),
                ),
                _Shortcut(
                  key: const Key('home-hunt'),
                  icon: Icons.travel_explore_rounded,
                  label: 'Săn đồ vật',
                  onTap: onReview,
                ),
              ],
            ),
            if (wotd != null) ...[
              const SizedBox(height: 12),
              Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  key: const Key('home-wotd'),
                  onTap: onReview,
                  leading: ObjectThumb(wotd, size: 44, radius: 12),
                  title: Text(
                    wotd.vi,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    'Từ của ngày · ${languageOf(lang).name}: ${wotd.nameIn(lang)}',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Vừa quét',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: context.ink,
                    ),
                  ),
                ),
                if (recent.isNotEmpty)
                  TextButton(
                    key: const Key('home-history'),
                    onPressed: () => open(const HistoryScreen()),
                    child: const Text('Xem tất cả'),
                  ),
              ],
            ),
            if (recent.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Chưa quét đồ vật nào. Bấm nút Chụp ở giữa thanh dưới để bắt đầu.',
                  key: const Key('home-empty'),
                  style: TextStyle(color: context.muted),
                ),
              )
            else
              SizedBox(
                height: 112,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: recent.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final s = recent[i];
                    final w = state.dict.lookup(s.label);
                    return InkWell(
                      key: Key('home-recent-$i'),
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => open(const HistoryScreen()),
                      child: SizedBox(
                        width: 88,
                        child: Column(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(
                                width: 88,
                                height: 80,
                                child: s.imagePath == null
                                    ? ColoredBox(
                                        color: Brand.teal.withValues(alpha: 0.12),
                                        child: Center(
                                          child: Text(
                                            w.emoji,
                                            style: const TextStyle(fontSize: 30),
                                          ),
                                        ),
                                      )
                                    : Image.file(
                                        File(s.imagePath!),
                                        fit: BoxFit.cover,
                                        cacheWidth: 240,
                                        errorBuilder: (_, _, _) => ColoredBox(
                                          color: Brand.teal.withValues(alpha: 0.12),
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              w.vi,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    this.onTap,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: color, size: 18),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: context.muted),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: context.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: PressScale(
        child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: Brand.blue.withValues(alpha: 0.12),
                child: Icon(icon, color: Brand.blue),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: context.ink),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
