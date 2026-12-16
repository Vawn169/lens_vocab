import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../app.dart';
import '../data/backup.dart';
import '../services/vision.dart';
import '../state/app_state.dart';

/// CN 33: sao lưu toàn bộ dữ liệu ra 1 file và khôi phục từ file khi đổi máy.
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  /// Đang làm gì (hiện vòng chờ và khóa nút); null = rảnh.
  String? _busy;

  void _snack(String msg) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _export(AppState state, Services services) async {
    setState(() => _busy = 'Đang tạo file sao lưu…');
    File? file;
    String msg;
    try {
      final dir = Directory(p.join((await services.tempDir()).path, 'backup'));
      file = await state.writeBackup(dir);
      final outcome = await services.share.shareFile(
        file.path,
        mimeType: 'application/octet-stream',
        subject: 'Sao lưu LensVocab (${state.saved.length} từ)',
      );
      msg = outcome == ShareOutcome.dismissed
          ? 'Đã hủy chia sẻ file sao lưu'
          : 'Đã tạo file ${p.basename(file.path)}. Hãy cất file ở nơi an toàn (Drive, email, máy tính).';
    } on Object catch (e) {
      debugPrint('Sao lưu lỗi: $e');
      msg = 'Không tạo được file sao lưu, thử lại nhé';
    } finally {
      // share_plus đã chép file đi trước khi chia sẻ, nên xóa bản tạm của app được.
      if (file != null && await file.exists()) await file.delete();
    }
    if (!mounted) return;
    setState(() => _busy = null);
    _snack(msg);
  }

  Future<void> _import(AppState state, Services services) async {
    final String? path;
    try {
      path = await services.files.pickBackupFile();
    } on PlatformException catch (e) {
      debugPrint('Chọn file lỗi: $e');
      _snack('Không mở được file đã chọn');
      return;
    }
    if (path == null || !mounted) return;
    final picked = File(path);
    try {
      setState(() => _busy = 'Đang kiểm tra file…');
      final BackupContents backup;
      try {
        backup = await readBackupFile(picked);
      } on BackupException catch (e) {
        if (!mounted) return;
        setState(() => _busy = null);
        await _error(e.message);
        return;
      }
      if (!mounted) return;
      setState(() => _busy = null);
      if (await _confirm(state, backup) != true || !mounted) return;
      setState(() => _busy = 'Đang khôi phục…');
      try {
        await state.restoreBackup(backup);
      } on Object catch (e) {
        debugPrint('Khôi phục lỗi: $e');
        if (!mounted) return;
        setState(() => _busy = null);
        await _error('Khôi phục không thành công.');
        return;
      }
      await _syncReminder(state, services);
      if (!mounted) return;
      setState(() => _busy = null);
      _snack('Đã khôi phục ${state.saved.length} từ từ file sao lưu');
    } finally {
      if (await picked.exists()) await picked.delete();
    }
  }

  /// Lịch nhắc học theo cài đặt vừa khôi phục.
  Future<void> _syncReminder(AppState state, Services services) async {
    try {
      final t = state.reminder;
      if (t == null) {
        await services.reminders.cancel();
      } else {
        await services.reminders.scheduleDaily(
          t,
          bodies: state.reminderBodies(t),
        );
      }
    } on Object catch (e) {
      debugPrint('Không hẹn lại được nhắc học: $e');
    }
  }

  Future<void> _error(String message) => showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      key: const Key('backup-error'),
      icon: Icon(Icons.error_outline_rounded, color: Colors.red.shade700),
      title: const Text('Không khôi phục được'),
      content: Text('$message\n\nDữ liệu đang có trên máy vẫn giữ nguyên.'),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('Đã hiểu'),
        ),
      ],
    ),
  );

  Future<bool?> _confirm(AppState state, BackupContents b) {
    final d = b.data.createdAt;
    String two(int v) => v.toString().padLeft(2, '0');
    final photos = b.data.photoNames.where(b.photoNames.contains).length;
    return showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        key: const Key('restore-confirm'),
        icon: const Icon(Icons.warning_amber_rounded, color: Brand.orange),
        title: const Text('Thay toàn bộ dữ liệu?'),
        content: Text(
          'File sao lưu tạo lúc ${two(d.hour)}:${two(d.minute)} ngày ${d.day}/${d.month}/${d.year}, gồm '
          '${b.data.words.length} từ, $photos ảnh, ${b.data.reviews.length} lượt ôn tập.\n\n'
          'Dữ liệu đang có trên máy (${state.saved.length} từ, ảnh, lịch sử, cài đặt) sẽ bị XÓA và thay bằng dữ liệu trong file. '
          'Không hoàn tác được.',
          key: const Key('restore-summary'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            key: const Key('restore-ok'),
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Khôi phục'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final services = ServicesScope.of(context);
    final busy = _busy;
    return Scaffold(
      appBar: AppBar(title: const Text('Sao lưu / khôi phục')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Dữ liệu của app chỉ nằm trên điện thoại này và không được Android tự sao lưu. '
                'Khi đổi máy, hãy tạo file sao lưu, gửi file sang máy mới (Drive, email, cáp USB…), '
                'rồi mở app ở máy mới và chọn "Khôi phục từ file".',
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              key: const Key('backup-export'),
              enabled: busy == null,
              leading: const Icon(Icons.upload_file_rounded, color: Brand.teal),
              title: const Text(
                'Tạo file sao lưu',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                'Sổ từ (${state.saved.length} từ) kèm ảnh, ghi chú, lịch sử quét, kết quả ôn tập, cài đặt. '
                'Sau đó chọn nơi gửi file.',
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              onTap: () => _export(state, services),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              key: const Key('backup-import'),
              enabled: busy == null,
              leading: const Icon(
                Icons.settings_backup_restore_rounded,
                color: Brand.orange,
              ),
              title: const Text(
                'Khôi phục từ file',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Chọn file .lvbak. App kiểm tra file và hỏi lại trước khi thay dữ liệu đang có.',
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              onTap: () => _import(state, services),
            ),
          ),
          if (busy != null) ...[
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 12),
                Text(busy, key: const Key('backup-busy')),
              ],
            ),
          ],
          const SizedBox(height: 20),
          Text(
            'Lưu ý: file sao lưu không được mã hóa. Ai có file cũng xem được sổ từ và ảnh của bạn, '
            'nên chỉ gửi vào nơi của riêng bạn. Gói dịch và giọng đọc không nằm trong file, cần tải lại ở máy mới.',
            style: TextStyle(color: context.muted, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
