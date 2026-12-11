import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/language.dart';
import '../services/vision.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'language_screen.dart';

/// Cá nhân và cài đặt.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final learned = state.saved.where((s) => s.learned).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Cá nhân')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              const AppLogo(size: 56),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Người học', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Brand.ink)),
                  Text('Dữ liệu lưu trên điện thoại này', style: TextStyle(color: Colors.black54)),
                ]),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Row(children: [
          _StatCard(icon: Icons.menu_book_rounded, color: Brand.teal, value: '${state.saved.length}', label: 'Từ đã lưu'),
          const SizedBox(width: 10),
          _StatCard(icon: Icons.local_fire_department_rounded, color: Brand.orange, value: '${state.streakDays}', label: 'Ngày liên tiếp'),
          const SizedBox(width: 10),
          _StatCard(icon: Icons.verified_rounded, color: Brand.blue, value: '$learned', label: 'Đã thuộc'),
        ]),
        const SizedBox(height: 16),
        const _Section('Học tập'),
        Card(
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.translate_rounded),
              title: const Text('Ngôn ngữ học'),
              subtitle: Text(state.langs.map((c) => languageOf(c).name).join(', ')),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LanguageScreen())),
            ),
            const Divider(height: 1, indent: 56),
            SwitchListTile(
              secondary: const Icon(Icons.record_voice_over_rounded),
              title: const Text('Tự động đọc phát âm'),
              value: state.autoSpeak,
              onChanged: state.setAutoSpeak,
            ),
            const Divider(height: 1, indent: 56),
            ListTile(
              key: const Key('reminder-tile'),
              leading: const Icon(Icons.alarm_rounded),
              title: const Text('Giờ nhắc học'),
              subtitle: Text(state.reminder == null ? 'Đang tắt' : 'Mỗi ngày lúc ${formatTime(state.reminder!)}'),
              trailing: state.reminder == null
                  ? const Icon(Icons.chevron_right_rounded)
                  : IconButton(tooltip: 'Tắt nhắc học', icon: const Icon(Icons.alarm_off_rounded), onPressed: () => state.setReminder(null)),
              onTap: () async {
                final t = await showTimePicker(
                  context: context,
                  initialTime: state.reminder ?? const TimeOfDay(hour: 20, minute: 0),
                  helpText: 'Chọn giờ nhắc học',
                  cancelText: 'Hủy',
                  confirmText: 'Lưu',
                );
                if (t != null) state.setReminder(t);
              },
            ),
          ]),
        ),
        const SizedBox(height: 16),
        const _Section('Ứng dụng'),
        Card(
          child: Column(children: [
            SwitchListTile(
              secondary: const Icon(Icons.dark_mode_rounded),
              title: const Text('Chế độ tối'),
              value: state.darkMode,
              onChanged: state.setDarkMode,
            ),
            const Divider(height: 1, indent: 56),
            ListTile(
              leading: const Icon(Icons.download_for_offline_rounded),
              title: const Text('Dữ liệu ngoại tuyến'),
              subtitle: const Text('Tải giọng đọc cho các ngôn ngữ (đọc được khi không có mạng)'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => ServicesScope.of(context).settings.openTtsSettings(),
            ),
            const Divider(height: 1, indent: 56),
            ListTile(
              leading: const Icon(Icons.privacy_tip_outlined),
              title: const Text('Quyền riêng tư'),
              subtitle: const Text('Ảnh chụp chỉ xử lý trên máy'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => comingSoon(context, 'Chính sách quyền riêng tư'),
            ),
            const Divider(height: 1, indent: 56),
            ListTile(
              leading: const Icon(Icons.info_outline_rounded),
              title: const Text('Giới thiệu'),
              subtitle: const Text('LensVocab 1.0.0 · đồ án môn Lập trình di động'),
              onTap: () => showAboutDialog(
                context: context,
                applicationName: 'LensVocab',
                applicationVersion: '1.0.0',
                applicationIcon: const AppLogo(size: 48),
                children: const [Text('Học từ vựng nhiều thứ tiếng qua nhận diện đồ vật bằng camera.')],
              ),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        const _Section('Dữ liệu'),
        Card(
          child: ListTile(
            key: const Key('clear-all'),
            leading: Icon(Icons.delete_forever_rounded, color: Colors.red.shade700),
            title: Text('Xóa toàn bộ dữ liệu', style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.w600)),
            subtitle: const Text('Sổ từ, ảnh đã chụp, lịch sử quét và cài đặt'),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            onTap: () => _confirmClearAll(context, state),
          ),
        ),
      ]),
    );
  }
}

Future<void> _confirmClearAll(BuildContext context, AppState state) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Xóa toàn bộ dữ liệu?'),
      content: Text('Sẽ xóa ${state.saved.length} từ trong sổ, ${state.scans.length} lần quét, mọi ảnh đã chụp và cài đặt. Không thể hoàn tác.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Hủy')),
        FilledButton(
          key: const Key('confirm-clear-all'),
          style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
          onPressed: () => Navigator.pop(c, true),
          child: const Text('Xóa hết'),
        ),
      ],
    ),
  );
  if (ok == true) await state.clearAll();
}

class _Section extends StatelessWidget {
  const _Section(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(text.toUpperCase(), style: const TextStyle(fontSize: 12, letterSpacing: 1, fontWeight: FontWeight.w700, color: Colors.black45)),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.icon, required this.color, required this.value, required this.label});

  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
          child: Column(children: [
            Icon(icon, color: color),
            const SizedBox(height: 6),
            Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Brand.ink)),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.black54)),
          ]),
        ),
      ),
    );
  }
}
