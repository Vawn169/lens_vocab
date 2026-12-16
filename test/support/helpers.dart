import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/app.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/services/vision.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_services.dart';
import 'memory_repository.dart';
import 'mock_data.dart';

/// Tạo [AppState] với từ điển mẫu. [seed] = nạp 5 từ đã lưu như dữ liệu mẫu cũ.
Future<AppState> makeState({bool onboarded = false, bool seed = false, MemoryRepository? repo, DateTime? now}) async {
  final r = repo ?? MemoryRepository();
  final t = now ?? DateTime.now();
  if (onboarded) r.settings[SettingKeys.onboarded] = '1';
  if (seed) {
    for (final w in [
      WordRecord(label: 'apple', createdAt: t.subtract(const Duration(days: 3)), learned: true, seen: 4),
      WordRecord(label: 'laptop', createdAt: t.subtract(const Duration(days: 2)), seen: 2),
      WordRecord(label: 'chair', createdAt: t.subtract(const Duration(days: 1)), learned: true, seen: 3),
      WordRecord(label: 'plant', createdAt: t.subtract(const Duration(hours: 5))),
      WordRecord(label: 'book', createdAt: t.subtract(const Duration(hours: 1)), seen: 2),
    ]) {
      r.words[w.label] = w;
    }
  }
  return AppState.load(repo: r, dict: mockDictionary(), clock: now == null ? null : () => now);
}

Future<void> pumpApp(WidgetTester t, AppState s, {Services? services}) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  await t.pumpWidget(LensVocabApp(state: s, services: services ?? fakeServices()));
  await t.pumpAndSettle();
}

/// Mở app rồi bấm nút Chụp giữa thanh dưới (mở app vào Trang chủ, không bật camera ngay).
Future<void> pumpScan(WidgetTester t, AppState s, {Services? services}) async {
  await pumpApp(t, s, services: services);
  await t.tap(find.byKey(const Key('nav-capture')));
  await t.pumpAndSettle();
}
