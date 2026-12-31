import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'app.dart';
import 'data/dictionary.dart';
import 'data/user_store.dart';
import 'screens/splash_screen.dart';
import 'services/auth.dart';
import 'services/cloud_vision.dart';
import 'services/device_services.dart';
import 'services/vision.dart';
import 'state/app_state.dart';
import 'state/session.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Vẽ màn chờ có hiệu ứng ngay, dữ liệu nạp song song phía sau (Văn yêu cầu 16/12/2026).
  runApp(
    Bootstrap(
      load: _load,
      builder: (loaded) {
        final (session, services) = loaded as (Session, Services);
        return SessionApp(session: session, services: services);
      },
    ),
  );
}

Future<(Session, Services)> _load(void Function(String) step) async {
  // Giấy phép mô hình EfficientNet-Lite4 (Apache 2.0) hiện trong trang giấy phép của app.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      ['EfficientNet-Lite4 (TensorFlow, Google)'],
      await rootBundle.loadString('assets/ml/LICENSE-efficientnet.txt'),
    );
  });
  // AI trực tuyến (Gemini) khởi động song song: chỉ bật khi build có cấu hình Firebase,
  // lỗi thì chạy offline.
  final cloud = startCloud();
  step('Đang mở từ điển 7 thứ tiếng…');
  final dict = await Dictionary.load();
  step('Đang mở sổ từ của bạn…');
  // Phải biết ai đang đăng nhập rồi mới mở đúng sổ. Firebase nhớ người đăng nhập trên máy
  // nên bước này không cần mạng.
  final gemini = await cloud;
  final services = deviceServices(dict: dict, cloud: gemini);
  final databaseDir = await getDatabasesPath();
  final documentsDir = (await getApplicationDocumentsDirectory()).path;
  final session = await Session.start(
    dict: dict,
    auth: startAccounts(),
    open: (uid) => openUserStore(
      uid,
      factory: databaseFactory,
      databaseDir: databaseDir,
      documentsDir: documentsDir,
    ),
    onSwitch: (state) => _applyReminder(state, services, cancel: true),
  );
  step('Đang chuẩn bị camera và AI…');
  // Hẹn lại nhắc học mỗi lần mở app (phòng khi lịch bị hệ thống xóa, hoặc đổi múi giờ).
  unawaited(
    _applyReminder(session.state, services).then(
      (_) {},
      onError: (Object e) => debugPrint('Không hẹn được nhắc học: $e'),
    ),
  );
  return (session, services);
}

/// Hẹn nhắc học theo sổ đang mở. [cancel] = true khi vừa đổi tài khoản: sổ mới không bật nhắc
/// thì hủy lịch của người trước.
Future<void> _applyReminder(
  AppState state,
  Services services, {
  bool cancel = false,
}) async {
  final t = state.reminder;
  if (t != null) {
    await services.reminders.scheduleDaily(t, bodies: state.reminderBodies(t));
  } else if (cancel) {
    await services.reminders.cancel();
  }
}
