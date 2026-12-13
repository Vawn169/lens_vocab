import 'package:material_ui/material_ui.dart';

/// Thông báo nhắc học hằng ngày (CN 21). Bản thật: `DeviceReminders`; test dùng bản giả.
abstract interface class ReminderService {
  /// Xin quyền gửi thông báo (Android 13+ hiện hộp thoại của hệ thống).
  /// true nếu app đang được phép gửi thông báo.
  Future<bool> requestPermission();

  /// Hẹn nhắc mỗi ngày lúc [time] (giờ trên máy). Thay lịch cũ nếu có.
  /// [bodies]: nội dung cho các ngày kế tiếp (ngày 1, 2, ...), thường kèm từ của ngày (CN 25).
  /// Sau các ngày đó thì nhắc bằng nội dung chung [reminderBody].
  Future<void> scheduleDaily(TimeOfDay time, {List<String> bodies = const []});

  /// Hủy lịch nhắc.
  Future<void> cancel();
}

/// Lần nhắc kế tiếp lúc [time] tính từ [now] (giờ trên máy), đổi sang UTC.
///
/// Lịch lặp hằng ngày được hẹn theo giờ UTC nên không cần cơ sở dữ liệu múi giờ.
/// Việt Nam không đổi giờ mùa hè nên giờ nhắc không bị lệch; ở nơi có đổi giờ thì có thể lệch 1 tiếng
/// cho tới lần mở app kế tiếp (app hẹn lại mỗi lần mở).
DateTime nextReminder(TimeOfDay time, DateTime now) {
  final local = now.toLocal();
  var at = DateTime(local.year, local.month, local.day, time.hour, time.minute);
  if (!at.isAfter(local)) {
    at = DateTime(
      local.year,
      local.month,
      local.day + 1,
      time.hour,
      time.minute,
    );
  }
  return at.toUtc();
}

const reminderTitle = 'Đến giờ học từ vựng rồi!';
const reminderBody =
    'Ôn vài từ hoặc chụp một đồ vật mới để giữ chuỗi ngày học nhé.';
