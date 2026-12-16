import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/repository.dart';
import '../data/stats.dart';
import '../services/translation.dart';
import '../state/app_state.dart';

const _weekdays = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

String _dm(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

/// CN 23: thống kê. Số từ học theo ngày (7 ngày gần nhất), theo ngôn ngữ, tỉ lệ trả lời đúng.
class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key, this.now});

  /// Cho test cố định "hôm nay".
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final days = wordsPerDay(
      saved: [for (final s in state.saved) s.record],
      reviews: state.reviews,
      now: now ?? DateTime.now(),
    );
    final acc = accuracyOf(state.reviews);
    final langs = statsByLanguage(state.reviews, state.langs);
    final modes = countsByMode(state.reviews);
    final total = days.fold(0, (a, d) => a + d.words);

    return Scaffold(
      appBar: AppBar(title: const Text('Thống kê')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Số từ học mỗi ngày',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '7 ngày gần nhất · $total lượt từ (từ mới lưu hoặc đã ôn)',
                    style: TextStyle(color: context.muted),
                  ),
                  const SizedBox(height: 12),
                  _DayChart(days: days),
                  Theme(
                    data: Theme.of(context)
                        .copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      key: const Key('day-table'),
                      tilePadding: EdgeInsets.zero,
                      title: const Text(
                        'Xem dạng bảng',
                        style: TextStyle(fontSize: 14),
                      ),
                      children: [
                        for (final d in days.reversed)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              '${_weekdays[d.day.weekday - 1]}, ${_dm(d.day)}',
                            ),
                            trailing: Text(
                              '${d.words} từ',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Text(
                    acc.rate == null ? '–' : '${(acc.rate! * 100).round()}%',
                    key: const Key('accuracy'),
                    style: TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w800,
                      color: context.ink,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Tỉ lệ trả lời đúng',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          acc.total == 0
                              ? 'Chưa có lần ôn nào. Thử đố vui hoặc thẻ lật nhé.'
                              : '${acc.correct}/${acc.total} lần đúng (mọi kiểu ôn, trừ săn đồ vật và Đúng hay Sai)',
                          style: TextStyle(color: context.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Theo ngôn ngữ',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Số từ đã ôn và tỉ lệ đúng của từng ngôn ngữ',
                    style: TextStyle(color: context.muted),
                  ),
                  const SizedBox(height: 12),
                  for (final l in langs) _LangRow(stat: l),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  for (final (mode, name, icon) in const [
                    (
                      ReviewMode.quiz,
                      'Đố vui – nhìn ảnh chọn tên',
                      Icons.quiz_rounded,
                    ),
                    (ReviewMode.flashcard, 'Thẻ lật', Icons.style_rounded),
                    (ReviewMode.speak, 'Luyện nói', Icons.mic_rounded),
                    (
                      ReviewMode.listen,
                      'Đố vui – nghe chọn ảnh',
                      Icons.hearing_rounded,
                    ),
                    (ReviewMode.match, 'Ghép cặp', Icons.extension_rounded),
                    (ReviewMode.sentence, 'Bài tập câu', Icons.short_text_rounded),
                    (ReviewMode.typing, 'Gõ từ', Icons.keyboard_rounded),
                    (ReviewMode.scramble, 'Xếp chữ cái', Icons.abc_rounded),
                    (ReviewMode.speed, 'Đúng hay Sai', Icons.timer_rounded),
                    (
                      ReviewMode.hunt,
                      'Săn đồ vật (đồ tìm được)',
                      Icons.travel_explore_rounded,
                    ),
                  ])
                    ListTile(
                      key: Key('mode-${mode.name}'),
                      dense: true,
                      leading: Icon(icon, color: Brand.blue),
                      title: Text(name),
                      trailing: Text(
                        '${modes[mode]} lần',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LangRow extends StatelessWidget {
  const _LangRow({required this.stat});

  final LangStat stat;

  @override
  Widget build(BuildContext context) {
    final lang = anyLanguageOf(stat.lang);
    final rate = stat.accuracy.rate;
    return Padding(
      key: Key('lang-stat-${stat.lang}'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  lang.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                rate == null
                    ? '${stat.words} từ · chưa chấm điểm'
                    : '${stat.words} từ · đúng ${(rate * 100).round()}%',
                style: TextStyle(color: context.muted),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: rate ?? 0,
              minHeight: 8,
              color: Brand.teal,
              backgroundColor: Brand.teal.withValues(alpha: 0.12),
              // Giá trị đọc cho trình đọc màn hình phải là số (Flutter 3.50 kiểm tra).
              semanticsLabel: rate == null
                  ? '${lang.name}: chưa có lần chấm điểm'
                  : '${lang.name}: tỉ lệ đúng',
              semanticsValue: '${((rate ?? 0) * 100).round()}',
            ),
          ),
        ],
      ),
    );
  }
}

/// Biểu đồ cột 7 ngày (một chuỗi số liệu, một màu). Chỉ ghi số ở hôm nay và ngày cao nhất;
/// chạm vào cột để xem số của ngày đó.
class _DayChart extends StatefulWidget {
  const _DayChart({required this.days});

  final List<DayStat> days;

  @override
  State<_DayChart> createState() => _DayChartState();
}

class _DayChartState extends State<_DayChart> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final days = widget.days;
    final summary = [
      for (final d in days)
        '${_weekdays[d.day.weekday - 1]} ${_dm(d.day)}: ${d.words} từ',
    ].join('; ');
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Biểu đồ số từ học mỗi ngày. $summary',
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) => GestureDetector(
          key: const Key('chart-7d'),
          behavior: HitTestBehavior.opaque,
          onTapDown: (e) {
            final i = (e.localPosition.dx / (box.maxWidth / days.length))
                .floor()
                .clamp(0, days.length - 1);
            setState(() => _selected = _selected == i ? null : i);
          },
          child: CustomPaint(
            size: Size(box.maxWidth, 180),
            painter: _BarPainter(
              days: days,
              selected: _selected,
              bar: Brand.teal,
              ink: scheme.onSurface,
              muted: scheme.onSurfaceVariant,
              grid: scheme.outlineVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.days,
    required this.selected,
    required this.bar,
    required this.ink,
    required this.muted,
    required this.grid,
  });

  final List<DayStat> days;
  final int? selected;
  final Color bar;
  final Color ink;
  final Color muted;
  final Color grid;

  static const _labelH = 18.0;
  static const _axisH = 22.0;

  void _text(Canvas c, String s, Offset center, TextStyle style) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final maxV = days.fold(0, (m, d) => max(m, d.words));
    final top = _labelH;
    final base = size.height - _axisH;
    final plotH = base - top;
    final slot = size.width / days.length;
    final barW = min(28.0, slot * 0.5);

    // Đường nền (trục x), nhạt.
    canvas.drawLine(
      Offset(0, base),
      Offset(size.width, base),
      Paint()
        ..color = grid
        ..strokeWidth = 1,
    );

    final maxIndex = maxV == 0
        ? -1
        : days.lastIndexWhere((d) => d.words == maxV);
    for (var i = 0; i < days.length; i++) {
      final d = days[i];
      final cx = slot * i + slot / 2;
      final h = maxV == 0 ? 0.0 : plotH * d.words / maxV;
      if (h > 0) {
        final r = Rect.fromLTWH(cx - barW / 2, base - h, barW, h);
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            r,
            topLeft: const Radius.circular(4),
            topRight: const Radius.circular(4),
          ),
          Paint()
            ..color = selected == null || selected == i
                ? bar
                : bar.withValues(alpha: 0.45),
        );
      }
      final isToday = i == days.length - 1;
      if (selected == i || (selected == null && (isToday || i == maxIndex))) {
        _text(
          canvas,
          '${d.words}',
          Offset(cx, base - h - _labelH / 2),
          TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: ink),
        );
      }
      _text(
        canvas,
        isToday ? 'Nay' : _weekdays[d.day.weekday - 1],
        Offset(cx, base + _axisH / 2),
        TextStyle(
          fontSize: 11,
          color: isToday ? ink : muted,
          fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.days != days ||
      old.selected != selected ||
      old.bar != bar ||
      old.ink != ink;
}
