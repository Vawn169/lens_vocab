import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'app.dart';
import 'data/dictionary.dart';
import 'data/photo_store.dart';
import 'data/sqlite_repository.dart';
import 'services/device_services.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dict = await Dictionary.load();
  final repo = await SqliteRepository.open(
    databaseFactory,
    p.join(await getDatabasesPath(), SqliteRepository.dbName),
  );
  final photos = await PhotoStore.open();
  final state = await AppState.load(repo: repo, dict: dict, photos: photos);
  final services = deviceServices();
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
  runApp(LensVocabApp(state: state, services: services));
}
