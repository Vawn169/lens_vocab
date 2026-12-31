import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/language.dart';
import '../services/vision.dart';
import '../services/auth.dart';
import '../state/app_state.dart';
import '../state/session.dart';
import '../widgets/cloud_consent.dart';
import '../widgets/common.dart';
import 'backup_screen.dart';
import 'badges_screen.dart';
import 'language_screen.dart';
import 'login_screen.dart';
import 'offline_data_screen.dart';
import 'photo_credits_screen.dart';
import 'privacy_screen.dart';
import 'product_info_screen.dart';
import 'review_screen.dart';
import 'stats_screen.dart';

/// Cá nhân và cài đặt.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final learned = state.saved.where((s) => s.learned).length;
    final session = SessionScope.maybeOf(context);
    final account = session?.account;
    return Scaffold(
      appBar: AppBar(title: const Text('Cá nhân')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const AppLogo(size: 56),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          account?.label ?? 'Người học',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: context.ink,
                          ),
                        ),
                        if (account?.email case final e? when e != account!.label)
                          Text(
                            e,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: context.muted),
                          ),
                        Text(
                          'Dữ liệu lưu trên điện thoại này',
                          style: TextStyle(color: context.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _StatCard(
                icon: Icons.menu_book_rounded,
                color: Brand.teal,
                value: '${state.saved.length}',
                label: 'Từ đã lưu',
              ),
              const SizedBox(width: 10),
              _StatCard(
                icon: Icons.local_fire_department_rounded,
                color: Brand.orange,
                value: '${state.streakDays}',
                label: 'Ngày liên tiếp',
              ),
              const SizedBox(width: 10),
              _StatCard(
                icon: Icons.verified_rounded,
                color: Brand.blue,
                value: '$learned',
                label: 'Đã thuộc',
              ),
            ],
          ),
          const SizedBox(height: 16),
          const _Section('Học tập'),
          Card(
            child: Column(
              children: [
                ListTile(
                  key: const Key('open-stats'),
                  leading: const Icon(Icons.insights_rounded),
                  title: const Text('Thống kê'),
                  subtitle: const Text(
                    'Số từ học 7 ngày qua, theo ngôn ngữ, tỉ lệ đúng',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const StatsScreen()),
                  ),
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  key: const Key('open-badges'),
                  leading: const Icon(Icons.military_tech_rounded),
                  title: const Text('Huy hiệu'),
                  subtitle: Text(
                    'Đã đạt ${state.badges().where((b) => b.earned).length}/${state.badges().length}',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const BadgesScreen()),
                  ),
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  key: const Key('daily-goal'),
                  leading: const Icon(Icons.flag_rounded),
                  title: const Text('Mục tiêu mỗi ngày'),
                  subtitle: Text('${state.dailyGoal} lượt ôn'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showDailyGoalPicker(context, state),
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  leading: const Icon(Icons.translate_rounded),
                  title: const Text('Ngôn ngữ học'),
                  subtitle: Text(
                    state.langs.map((c) => languageOf(c).name).join(', '),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const LanguageScreen()),
                  ),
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
                  subtitle: Text(
                    state.reminder == null
                        ? 'Đang tắt'
                        : 'Mỗi ngày lúc ${formatTime(state.reminder!)}',
                  ),
                  trailing: state.reminder == null
                      ? const Icon(Icons.chevron_right_rounded)
                      : IconButton(
                          tooltip: 'Tắt nhắc học',
                          icon: const Icon(Icons.alarm_off_rounded),
                          onPressed: () => _disableReminder(context, state),
                        ),
                  onTap: () async {
                    final t = await showTimePicker(
                      context: context,
                      initialTime:
                          state.reminder ??
                          const TimeOfDay(hour: 20, minute: 0),
                      helpText: 'Chọn giờ nhắc học',
                      cancelText: 'Hủy',
                      confirmText: 'Lưu',
                    );
                    if (t != null && context.mounted) {
                      await _enableReminder(context, state, t);
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const _Section('Ứng dụng'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_rounded),
                  title: const Text('Chế độ tối'),
                  value: state.darkMode,
                  onChanged: state.setDarkMode,
                ),
                const Divider(height: 1, indent: 56),
                if (ServicesScope.of(context).cloud != null ||
                    state.cloudConsent != null) ...[
                  SwitchListTile(
                    key: const Key('cloud-ai'),
                    secondary: const Icon(Icons.auto_awesome_rounded),
                    title: const Text('AI trực tuyến (Gemini)'),
                    subtitle: Text(
                      state.cloudConsent == true
                          ? 'Đang bật: có mạng thì ảnh được gửi tới Google'
                          : 'Đang tắt: chỉ nhận diện trên máy, không gửi ảnh',
                    ),
                    value: state.cloudConsent == true,
                    // Bật lại thì hiện đủ thông tin rồi mới xin đồng ý.
                    onChanged: (v) => v
                        ? askCloudConsent(context)
                        : state.setCloudConsent(false),
                  ),
                  const Divider(height: 1, indent: 56),
                ],
                ListTile(
                  key: const Key('open-offline-data'),
                  leading: const Icon(Icons.download_for_offline_rounded),
                  title: const Text('Dữ liệu ngoại tuyến'),
                  subtitle: const Text(
                    'Gói dịch (tải, xóa) và giọng đọc cho các ngôn ngữ',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const OfflineDataScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  key: const Key('open-privacy'),
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Quyền riêng tư'),
                  subtitle: const Text(
                    'Ảnh nào được gửi đi, dữ liệu lưu ở đâu',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PrivacyScreen()),
                  ),
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  key: const Key('open-photo-credits'),
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text('Nguồn ảnh'),
                  subtitle: const Text('Tác giả và giấy phép của ảnh minh họa'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const PhotoCreditsScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  key: const Key('open-product-info'),
                  leading: const Icon(Icons.info_outline_rounded),
                  title: const Text('Thông tin sản phẩm'),
                  subtitle: const Text('AI trong app, báo cáo nội dung sai'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ProductInfoScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const _Section('Dữ liệu'),
          Card(
            child: ListTile(
              key: const Key('open-backup'),
              leading: const Icon(Icons.backup_rounded, color: Brand.teal),
              title: const Text('Sao lưu / khôi phục'),
              subtitle: const Text(
                'Tạo 1 file chứa toàn bộ dữ liệu để chuyển máy',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const BackupScreen())),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              key: const Key('clear-all'),
              leading: Icon(
                Icons.delete_forever_rounded,
                color: Colors.red.shade700,
              ),
              title: Text(
                'Xóa toàn bộ dữ liệu',
                style: TextStyle(
                  color: Colors.red.shade700,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: const Text(
                'Sổ từ, ảnh đã chụp, lịch sử quét và cài đặt',
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              onTap: () => _confirmClearAll(context, state),
            ),
          ),
          if (session != null && account != null) ...[
            const SizedBox(height: 16),
            const _Section('Tài khoản'),
            Card(
              child: Column(
                children: [
                  ListTile(
                    key: const Key('sign-out'),
                    leading: const Icon(Icons.logout_rounded),
                    title: const Text('Đăng xuất'),
                    subtitle: const Text(
                      'Từ của tài khoản vẫn còn trên máy, đăng nhập lại là thấy',
                    ),
                    onTap: () => _signOut(context, session),
                  ),
                  const Divider(height: 1, indent: 56),
                  ListTile(
                    key: const Key('delete-account'),
                    leading: Icon(
                      Icons.person_remove_rounded,
                      color: Colors.red.shade700,
                    ),
                    title: Text(
                      'Xóa tài khoản',
                      style: TextStyle(
                        color: Colors.red.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: const Text('Xóa hẳn tài khoản và dữ liệu của nó'),
                    onTap: () => confirmDeleteAccount(context, session),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> _signOut(BuildContext context, Session session) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await session.leave();
  } on Object catch (e) {
    debugPrint('Không đăng xuất được: $e');
    if (!messenger.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          e is AuthFailure ? e.message : 'Chưa đăng xuất được, thử lại nhé',
        ),
      ),
    );
  }
}

/// CN 21: xin quyền thông báo (Android 13+) đúng lúc người dùng bật nhắc học, rồi hẹn giờ.
/// Bị từ chối thì không bật nhắc học và hướng dẫn mở Cài đặt.
Future<void> _enableReminder(
  BuildContext context,
  AppState state,
  TimeOfDay t,
) async {
  final services = ServicesScope.of(context);
  final messenger = ScaffoldMessenger.of(context);
  void snack(String msg) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
  try {
    if (!await services.reminders.requestPermission()) {
      if (context.mounted) await _showNotificationDenied(context, services);
      return;
    }
    await services.reminders.scheduleDaily(t, bodies: state.reminderBodies(t));
  } on PlatformException catch (e) {
    debugPrint('Không hẹn được nhắc học: $e');
    snack('Không đặt được lịch nhắc, thử lại nhé');
    return;
  }
  state.setReminder(t);
  snack('Sẽ nhắc học lúc ${formatTime(t)} mỗi ngày');
}

Future<void> _disableReminder(BuildContext context, AppState state) async {
  state.setReminder(null);
  try {
    await ServicesScope.of(context).reminders.cancel();
  } on PlatformException catch (e) {
    debugPrint('Không hủy được nhắc học: $e');
  }
}

Future<void> _showNotificationDenied(BuildContext context, Services services) =>
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        key: const Key('notif-denied'),
        icon: const Icon(Icons.notifications_off_rounded),
        title: const Text('Chưa được phép gửi thông báo'),
        content: const Text(
          'Để nhận lời nhắc học mỗi ngày, hãy cho LensVocab gửi thông báo:\n'
          '1. Bấm "Mở Cài đặt".\n'
          '2. Bật "Cho phép thông báo".\n'
          '3. Quay lại app và chọn giờ nhắc lần nữa.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Để sau'),
          ),
          FilledButton(
            key: const Key('open-notif-settings'),
            onPressed: () {
              Navigator.pop(c);
              services.settings.openNotificationSettings();
            },
            child: const Text('Mở Cài đặt'),
          ),
        ],
      ),
    );

Future<void> _confirmClearAll(BuildContext context, AppState state) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Xóa toàn bộ dữ liệu?'),
      content: Text(
        'Sẽ xóa ${state.saved.length} từ trong sổ, ${state.scans.length} lần quét, mọi ảnh đã chụp và cài đặt. Không thể hoàn tác.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: const Text('Hủy'),
        ),
        FilledButton(
          key: const Key('confirm-clear-all'),
          style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
          onPressed: () => Navigator.pop(c, true),
          child: const Text('Xóa hết'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  final reminders = ServicesScope.of(context).reminders;
  await state.clearAll();
  try {
    await reminders.cancel();
  } on PlatformException catch (e) {
    debugPrint('Không hủy được nhắc học: $e');
  }
}

class _Section extends StatelessWidget {
  const _Section(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          letterSpacing: 1,
          fontWeight: FontWeight.w700,
          color: context.faint,
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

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
          child: Column(
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 6),
              Text(
                value,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: context.ink,
                ),
              ),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: context.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
