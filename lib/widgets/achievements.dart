import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../state/app_state.dart';

/// Báo ngay trong app khi vừa đạt huy hiệu mới (CN 28) hoặc đạt mục tiêu hôm nay (CN 29).
///
/// Hiện một dải nhỏ ở đầu màn hình vài giây, không chặn thao tác và không thay thanh
/// thông báo (SnackBar) của các màn hình.
class AchievementWatcher extends StatefulWidget {
  const AchievementWatcher({
    super.key,
    required this.state,
    required this.child,
  });

  final AppState state;
  final Widget child;

  @override
  State<AchievementWatcher> createState() => _AchievementWatcherState();
}

class _AchievementWatcherState extends State<AchievementWatcher> {
  static const _showFor = Duration(seconds: 4);

  final _queue = <(IconData, String)>[];
  (IconData, String)? _current;
  Timer? _timer;

  /// Ngày đã chúc mừng đạt mục tiêu (để chỉ báo 1 lần mỗi ngày).
  String? _goalDay;
  bool _goalWasReached = false;

  @override
  void initState() {
    super.initState();
    _goalWasReached = _goalReached();
    widget.state.addListener(_check);
  }

  @override
  void didUpdateWidget(AchievementWatcher old) {
    super.didUpdateWidget(old);
    if (old.state != widget.state) {
      old.state.removeListener(_check);
      widget.state.addListener(_check);
    }
  }

  @override
  void dispose() {
    widget.state.removeListener(_check);
    _timer?.cancel();
    super.dispose();
  }

  bool _goalReached() => widget.state.reviewsToday() >= widget.state.dailyGoal;

  void _check() {
    final s = widget.state;
    for (final b in s.takeNewBadges()) {
      _queue.add((b.icon, 'Huy hiệu mới: ${b.title}'));
    }
    final reached = _goalReached();
    final today = DateUtils.dateOnly(DateTime.now()).toString();
    if (reached && !_goalWasReached && _goalDay != today) {
      _goalDay = today;
      _queue.add((
        Icons.flag_rounded,
        'Đạt mục tiêu hôm nay: ${s.dailyGoal} lượt ôn!',
      ));
    }
    _goalWasReached = reached;
    if (_current == null) _next();
  }

  void _next() {
    _timer?.cancel();
    if (!mounted) return;
    setState(() => _current = _queue.isEmpty ? null : _queue.removeAt(0));
    if (_current != null) _timer = Timer(_showFor, _next);
  }

  @override
  Widget build(BuildContext context) {
    final c = _current;
    return Stack(
      children: [
        widget.child,
        if (c != null)
          Positioned(
            top: MediaQuery.paddingOf(context).top + 8,
            left: 16,
            right: 16,
            child: IgnorePointer(
              child: Material(
                key: const Key('achievement-toast'),
                color: context.ink,
                elevation: 6,
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(c.$1, color: Brand.orange),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          c.$2,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
