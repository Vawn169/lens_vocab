import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'app.dart';
import 'data/dictionary.dart';
import 'data/photo_store.dart';
import 'data/sqlite_repository.dart';
import 'screens/splash_screen.dart';
import 'services/cloud_vision.dart';
import 'services/device_services.dart';
import 'services/vision.dart';
import 'state/app_state.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Vẽ màn chờ có hiệu ứng ngay, dữ liệu nạp song song phía sau (Văn yêu cầu 16/12/2026).
  runApp(
    Bootstrap(
      load: _load,
      builder: (loaded) {
        final (state, services) = loaded as (AppState, Services);
        return LensVocabApp(state: state, services: services);
      },
    ),
  );
}

Future<(AppState, Services)> _load(void Function(String) step) async {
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
  final repo = await SqliteRepository.open(
    databaseFactory,
    p.join(await getDatabasesPath(), SqliteRepository.dbName),
  );
  final photos = await PhotoStore.open();
  final state = await AppState.load(repo: repo, dict: dict, photos: photos);
  step('Đang chuẩn bị camera và AI…');
  final services = deviceServices(dict: dict, cloud: await cloud);
  // Hẹn lại nhắc học mỗi lần mở app (phòng khi lịch bị hệ thống xóa, hoặc đổi múi giờ).
  final reminder = state.reminder;
  if (reminder != null) {
    unawaited(
      services.reminders
          .scheduleDaily(reminder, bodies: state.reminderBodies(reminder))
          .then(
            (_) {},
            onError: (Object e) => debugPrint('Không hẹn được nhắc học: $e'),
          ),
    );
  }
  return (state, services);
}
