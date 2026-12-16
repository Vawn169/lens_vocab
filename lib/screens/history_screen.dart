import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/repository.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'result_screen.dart';

/// Lịch sử các lần quét, kể cả từ chưa lưu.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final scans = state.scans;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch sử quét'),
        actions: [
          if (scans.isNotEmpty)
            IconButton(
              key: const Key('clear-history'),
              tooltip: 'Xóa lịch sử',
              icon: const Icon(Icons.delete_sweep_rounded),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('Xóa lịch sử quét?'),
                    content: Text('${scans.length} lần quét sẽ bị xóa. Từ đã lưu trong sổ vẫn giữ nguyên.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Hủy')),
                      FilledButton(key: const Key('confirm-clear-history'), onPressed: () => Navigator.pop(c, true), child: const Text('Xóa')),
                    ],
                  ),
                );
                if (ok == true) state.clearHistory();
              },
            ),
        ],
      ),
      body: scans.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.history_rounded, size: 56, color: context.ghost),
                  SizedBox(height: 8),
                  Text('Chưa có lần quét nào', style: TextStyle(color: context.muted)),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              itemCount: scans.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) => _ScanTile(scans[i]),
            ),
    );
  }
}

class _ScanTile extends StatelessWidget {
  const _ScanTile(this.scan);

  final ScanRecord scan;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final w = state.dict.lookup(scan.label);
    final saved = state.isSaved(w);
    final second = state.langs.first;
    return Dismissible(
      key: ObjectKey(scan),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(color: Colors.red.shade400, borderRadius: BorderRadius.circular(20)),
        child: const Icon(Icons.delete_rounded, color: Colors.white),
      ),
      onDismissed: (_) => state.deleteScan(scan),
      child: Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          leading: ObjectThumb(w, imagePath: scan.imagePath, size: 48, radius: 12),
          title: Text(
            w.vi,
            style: TextStyle(fontWeight: FontWeight.w700, color: context.ink),
          ),
          subtitle: Text([if (w.translated) w.nameIn(second) else 'chưa có bản dịch', _confText(scan), _when(scan.createdAt)].join(' · ')),
          trailing: Icon(saved ? Icons.bookmark_added_rounded : Icons.bookmark_border_rounded, color: saved ? Brand.teal : context.ghost),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ResultScreen.fromScan(scan, state.dict))),
        ),
      ),
    );
  }
}

/// Độ tin cậy của tên đang chọn (người dùng có thể đã chọn lại tên khác).
String _confText(ScanRecord scan) {
  for (final c in scan.candidates) {
    if (c.label.toLowerCase() == scan.label.toLowerCase()) return '${(c.confidence * 100).round()}%';
  }
  return scan.candidates.isEmpty ? '${(scan.confidence * 100).round()}%' : 'bạn đã chọn';
}

String _when(DateTime d) {
  final now = DateTime.now();
  final hm = '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  if (d.year == now.year && d.month == now.month && d.day == now.day) return 'Hôm nay $hm';
  return '${d.day}/${d.month} $hm';
}
