import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/helpers.dart';
import 'support/memory_repository.dart';

void main() {
  testWidgets(
    'CN 16: chụp → có trong lịch sử → vuốt xóa 1 mục → xóa hết có hỏi',
    (t) async {
      final s = await makeState(onboarded: true);
      await pumpScan(t, s);
      for (var i = 0; i < 2; i++) {
        await t.tap(find.byKey(const Key('shutter')));
        await t.pumpAndSettle();
        await t.tap(find.byTooltip('Đóng'));
        await t.pumpAndSettle();
      }
      await t.tap(find.byKey(const Key('open-history')));
      await t.pumpAndSettle();
      expect(find.text('Lịch sử quét'), findsOneWidget);
      expect(find.text('Cái cốc'), findsOneWidget);
      expect(find.text('Quả táo'), findsOneWidget);

      await t.drag(find.text('Quả táo'), const Offset(-600, 0));
      await t.pumpAndSettle();
      expect(find.text('Quả táo'), findsNothing);
      expect(s.scans.length, 1);

      await t.tap(find.byKey(const Key('clear-history')));
      await t.pumpAndSettle();
      await t.tap(find.text('Hủy'));
      await t.pumpAndSettle();
      expect(s.scans.length, 1, reason: 'bấm Hủy thì không xóa');
      await t.tap(find.byKey(const Key('clear-history')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('confirm-clear-history')));
      await t.pumpAndSettle();
      expect(s.scans, isEmpty);
      expect(find.text('Chưa có lần quét nào'), findsOneWidget);
    },
  );

  testWidgets('CN 14: tìm theo tiếng Việt, tiếng Nhật và phiên âm', (t) async {
    final s = await makeState(onboarded: true, seed: true);
    await pumpApp(t, s);
    await t.tap(find.text('Sổ từ'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'ghế');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('word-chair')), findsOneWidget);
    expect(find.byKey(const Key('word-laptop')), findsNothing);
    await t.enterText(find.byType(TextField), 'ringo');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('word-apple')), findsOneWidget);
    expect(find.byKey(const Key('word-chair')), findsNothing);
    await t.enterText(find.byType(TextField), 'xyz');
    await t.pumpAndSettle();
    expect(find.text('Chưa có từ nào'), findsOneWidget);
  });

  testWidgets(
    'CN 24: xóa toàn bộ dữ liệu phải xác nhận, xong quay về màn giới thiệu',
    (t) async {
      final repo = MemoryRepository();
      final s = await makeState(onboarded: true, seed: true, repo: repo);
      s.setDarkMode(true);
      await s.flush();
      await pumpApp(t, s);
      await t.tap(find.text('Cá nhân'));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.byKey(const Key('clear-all')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      // Đưa hẳn lên khỏi thanh điều hướng dưới (danh sách dài thêm từ Giai đoạn 6).
      await t.ensureVisible(find.byKey(const Key('clear-all')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('clear-all')));
      await t.pumpAndSettle();
      expect(find.text('Xóa toàn bộ dữ liệu?'), findsOneWidget);
      await t.tap(find.text('Hủy'));
      await t.pumpAndSettle();
      expect(s.saved.length, 5);

      await t.tap(find.byKey(const Key('clear-all')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('confirm-clear-all')));
      await t.pumpAndSettle();
      expect(s.saved, isEmpty);
      expect(repo.words, isEmpty);
      expect(repo.settings, isEmpty);
      expect(find.text('Chụp đồ vật'), findsOneWidget);
    },
  );

  testWidgets('CN 24: giờ nhắc học hiển thị và tắt được', (t) async {
    final s = await makeState(onboarded: true);
    s.setReminder(const TimeOfDay(hour: 20, minute: 0));
    await pumpApp(t, s);
    await t.tap(find.text('Cá nhân'));
    await t.pumpAndSettle();
    expect(find.text('Mỗi ngày lúc 20:00'), findsOneWidget);
    await t.tap(find.byTooltip('Tắt nhắc học'));
    await t.pumpAndSettle();
    expect(find.text('Đang tắt'), findsOneWidget);
    expect(s.reminder, isNull);
  });

  testWidgets(
    'nhãn chưa có trong từ điển: vẫn hiện tên tiếng Anh, ghi "chưa có bản dịch"',
    (t) async {
      final s = await makeState(onboarded: true);
      await pumpScan(t, s);
      s.recordScan('Volcano', 0.7);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('open-history')));
      await t.pumpAndSettle();
      expect(find.textContaining('70%'), findsOneWidget);
      await t.tap(find.text('Volcano'));
      await t.pumpAndSettle();
      expect(find.text('Nhãn tiếng Anh · chưa có bản dịch'), findsOneWidget);
      expect(find.text('volcano'), findsOneWidget);
      expect(find.text('Chưa có bản dịch'), findsNWidgets(2)); // ja, ko
      await t.tap(find.byKey(const Key('save-word')));
      await t.pump();
      expect(s.saved.single.word.translated, isFalse);
    },
  );
}
