import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/screens/stats_screen.dart';
import 'package:lens_vocab/services/recognition_tuning.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_services.dart';
import 'support/helpers.dart';
import 'support/mock_data.dart';

Future<void> _tapVisible(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> _openTab(WidgetTester t, String label) async {
  await t.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'CN 6: bật quét liên tục hiện nhãn trực tiếp; chụp thì tạm dừng luồng, quay lại thì chạy tiếp',
    (t) async {
      final cam = FakeCamera();
      final labeler = FakeLabeler([
        const [Candidate('cup', 0.94)],
      ]);
      final s = await makeState(onboarded: true);
      s.setAutoSpeak(false);
      await pumpScan(
        t,
        s,
        services: fakeServices(camera: cam, labeler: labeler),
      );
      expect(cam.streaming, isFalse, reason: 'mặc định tắt');
      cam.emitFrame();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('live-label')), findsNothing);

      await t.tap(find.byKey(const Key('live-toggle')));
      await t.pumpAndSettle();
      expect(s.liveScan, isTrue);
      expect(cam.streaming, isTrue);
      expect(find.text('Đang quét… rê camera tới đồ vật'), findsOneWidget);
      cam.emitFrame();
      await t.pumpAndSettle();
      // 8b (CN 35): cần ít nhất Tuning.liveMinVotes khung cùng nhãn mới hiện.
      expect(find.byKey(const Key('live-label')), findsNothing);
      await t.runAsync(() => Future<void>.delayed(Tuning.liveFrameInterval));
      cam.emitFrame();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('live-label')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('live-label')),
          matching: find.text('Cái cốc'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('EN: cup · 81%'), findsOneWidget);
      expect(s.scans, isEmpty, reason: 'quét liên tục không ghi lịch sử');

      // Bấm vào nhãn = chụp: FakeCamera báo lỗi nếu chụp khi luồng còn chạy.
      await t.tap(find.byKey(const Key('live-label')));
      await t.pumpAndSettle();
      expect(cam.shots, 1);
      expect(find.text('Độ chính xác 94%'), findsOneWidget);
      expect(cam.streaming, isFalse, reason: 'đang ở màn kết quả');
      await t.tap(find.byTooltip('Đóng'));
      await t.pumpAndSettle();
      expect(cam.streaming, isTrue, reason: 'quay lại thì quét tiếp');
      expect(cam.frameStarts, 2);

      // Quay về Trang chủ thì tắt camera, bấm Chụp lại thì chạy tiếp.
      await t.tap(find.byKey(const Key('scan-back')));
      await t.pumpAndSettle();
      expect(cam.streaming, isFalse);
      await t.tap(find.byKey(const Key('nav-capture')));
      await t.pumpAndSettle();
      expect(cam.streaming, isTrue);

      await t.tap(find.byKey(const Key('live-toggle')));
      await t.pumpAndSettle();
      expect(cam.streaming, isFalse);
      expect(s.liveScan, isFalse);
      expect(find.byKey(const Key('live-label')), findsNothing);
    },
  );

  testWidgets(
    'CN 7: đọc chữ → tra từ điển offline, chưa có gói thì không gọi dịch; tải gói xong thì dịch được',
    (t) async {
      final reader = FakeTextReader();
      final translator = FakeTranslator();
      final s = await makeState(onboarded: true);
      s.setLiveScan(true);
      final cam = FakeCamera();
      await pumpScan(
        t,
        s,
        services: fakeServices(
          camera: cam,
          text: reader,
          translator: translator,
        ),
      );
      expect(cam.streaming, isTrue);

      await t.tap(find.byKey(const Key('mode-text')));
      await t.pumpAndSettle();
      expect(
        cam.streaming,
        isFalse,
        reason: 'chế độ đọc chữ không quét liên tục',
      );
      expect(
        find.text('Đưa dòng chữ vào trong khung rồi bấm chụp'),
        findsOneWidget,
      );
      await t.tap(find.byKey(const Key('shutter')));
      await t.pumpAndSettle();
      // Chỉ đọc phần ảnh trong khung đọc chữ (file cắt tạm), không đọc cả ảnh.
      expect(reader.paths, hasLength(1));
      expect(reader.paths.single, contains('text_crop_'));
      expect(find.text('Chữ trên ảnh'), findsOneWidget);
      expect(find.byKey(const Key('ocr-text')), findsOneWidget);
      expect(s.scans, isEmpty, reason: 'đọc chữ không lưu ảnh hay lịch sử');

      // Từ điển offline: "Apple" → Quả táo, lưu vào sổ được.
      expect(find.text('apple → Quả táo'), findsOneWidget);
      await t.tap(find.byKey(const Key('save-apple')));
      await t.pumpAndSettle();
      expect(s.isSaved(wordById('apple')), isTrue);

      // Chưa có gói dịch: báo thiếu, không gọi dịch.
      expect(find.byKey(const Key('mt-missing')), findsOneWidget);
      expect(
        find.textContaining('Cần tải gói dịch: Tiếng Anh, Tiếng Việt'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('translate')), findsNothing);

      await _tapVisible(t, find.byKey(const Key('open-offline-data')));
      expect(find.text('Dữ liệu ngoại tuyến'), findsOneWidget);
      for (final code in ['en', 'vi']) {
        await _tapVisible(t, find.byKey(Key('dl-$code')));
        expect(find.byKey(const Key('dl-dialog')), findsOneWidget);
        expect(find.textContaining('khoảng 30 MB'), findsWidgets);
        await t.tap(find.byKey(const Key('dl-confirm')));
        await t.pumpAndSettle();
      }
      expect(translator.downloads, [
        ('en', true),
        ('vi', true),
      ], reason: 'mặc định chỉ tải khi có Wi-Fi');
      await t.pageBack();
      await t.pumpAndSettle();

      expect(find.byKey(const Key('mt-missing')), findsNothing);
      await _tapVisible(t, find.byKey(const Key('translate')));
      expect(find.byKey(const Key('mt-result')), findsOneWidget);
      expect(translator.translations.single.$2, 'en');
      expect(translator.translations.single.$3, 'vi');

      // Đổi sang chữ tiếng Pháp: cần thêm gói tiếng Pháp.
      await t.tap(find.byKey(const Key('ocr-from')));
      await t.pumpAndSettle();
      await t.tap(find.text('Tiếng Pháp').last);
      await t.pumpAndSettle();
      expect(
        find.textContaining('Cần tải gói dịch: Tiếng Pháp'),
        findsOneWidget,
      );
      expect(translator.translations.length, 1);
    },
  );

  testWidgets(
    'CN 7: ảnh không có chữ thì nhắc chụp lại; ảnh thư viện cũng đọc được',
    (t) async {
      final reader = FakeTextReader('   ');
      await pumpScan(
        t,
        await makeState(onboarded: true),
        services: fakeServices(text: reader),
      );
      await t.tap(find.byKey(const Key('mode-text')));
      await t.pumpAndSettle();
      expect(
        find.byKey(const Key('live-toggle')),
        findsNothing,
        reason: 'đọc chữ thì ẩn nút quét liên tục',
      );
      expect(find.byKey(const Key('text-frame')), findsOneWidget);
      await t.tap(find.byKey(const Key('shutter')));
      await t.pumpAndSettle();
      expect(find.textContaining('Chưa thấy chữ nào'), findsOneWidget);

      reader.text = 'Book';
      t
          .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
          .hideCurrentSnackBar();
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('pick-gallery')));
      await t.pumpAndSettle();
      expect(reader.paths.last, '/fake/gallery.jpg');
      expect(find.text('book → Quyển sách'), findsOneWidget);
    },
  );

  testWidgets(
    'CN 7: quản lý gói dịch: hủy thì không tải, bỏ chọn Wi-Fi, tải lỗi, xóa gói',
    (t) async {
      final translator = FakeTranslator(downloaded: {'fr'});
      await pumpApp(
        t,
        await makeState(onboarded: true),
        services: fakeServices(translator: translator),
      );
      await _openTab(t, 'Cá nhân');
      await t.scrollUntilVisible(
        find.byKey(const Key('open-offline-data')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await _tapVisible(t, find.byKey(const Key('open-offline-data')));
      expect(find.text('GÓI DỊCH · ĐÃ TẢI 1/8'), findsOneWidget);
      expect(find.text('Tiếng Anh · đang học'), findsOneWidget);
      expect(
        translator.downloads,
        isEmpty,
        reason: 'mở màn này không tự tải gì',
      );

      await _tapVisible(t, find.byKey(const Key('dl-ja')));
      await t.tap(find.text('Hủy'));
      await t.pumpAndSettle();
      expect(translator.downloads, isEmpty);

      await _tapVisible(t, find.byKey(const Key('dl-ja')));
      await t.tap(find.byKey(const Key('wifi-only')));
      await t.pump();
      await t.tap(find.byKey(const Key('dl-confirm')));
      await t.pumpAndSettle();
      expect(translator.downloads, [('ja', false)]);
      expect(find.text('Đã tải gói Tiếng Nhật'), findsOneWidget);

      translator.downloadOk = false;
      await _tapVisible(t, find.byKey(const Key('dl-ko')));
      await t.tap(find.byKey(const Key('dl-confirm')));
      await t.pumpAndSettle();
      expect(
        find.textContaining('Chưa tải được gói Tiếng Hàn'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('dl-ko')), findsOneWidget);

      await _tapVisible(t, find.byKey(const Key('del-fr')));
      expect(find.byKey(const Key('del-dialog')), findsOneWidget);
      await t.tap(find.byKey(const Key('del-confirm')));
      await t.pumpAndSettle();
      expect(translator.deletes, ['fr']);
      expect(find.text('Đã xóa gói Tiếng Pháp'), findsOneWidget);
      expect(find.byKey(const Key('dl-fr')), findsOneWidget);
    },
  );

  testWidgets(
    'CN 23: thống kê 7 ngày, tỉ lệ đúng, theo ngôn ngữ, mở từ màn Cá nhân',
    (t) async {
      // Màn Thống kê mở từ tab Cá nhân lấy ngày thật của máy, nên dữ liệu phải ở hôm nay
      // (trước dùng ngày cố định 11/12/2026, sang 18/12 thì rơi ra ngoài 7 ngày và test lỗi).
      final today = DateTime.now();
      final now = DateTime(today.year, today.month, today.day, 12);
      const weekdays = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
      final wd = weekdays[now.weekday - 1];
      final dm =
          '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}';
      final s = await makeState(onboarded: true, seed: true, now: now);
      s.recordReview(
        wordById('apple'),
        lang: 'en',
        correct: true,
        mode: ReviewMode.quiz,
      );
      s.recordReview(
        wordById('chair'),
        lang: 'ja',
        correct: false,
        mode: ReviewMode.flashcard,
      );
      s.recordReview(
        wordById('chair'),
        lang: 'en',
        correct: true,
        mode: ReviewMode.speak,
      );
      s.recordReview(
        wordById('cup'),
        lang: 'en',
        correct: true,
        mode: ReviewMode.hunt,
      );

      await pumpApp(t, s);
      await _openTab(t, 'Cá nhân');
      await t.tap(find.byKey(const Key('open-stats')));
      await t.pumpAndSettle();
      expect(find.byType(StatsScreen), findsOneWidget);
      expect(t.widget<Text>(find.byKey(const Key('accuracy'))).data, '67%');
      expect(
        find.text('2/3 lần đúng (mọi kiểu ôn, trừ săn đồ vật và Đúng hay Sai)'),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('lang-stat-en')),
          matching: find.text('3 từ · đúng 100%'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('lang-stat-ja')),
          matching: find.text('1 từ · đúng 0%'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('lang-stat-ko')),
          matching: find.text('0 từ · chưa chấm điểm'),
        ),
        findsOneWidget,
      );

      // Hôm nay: plant, book (lưu trong ngày) + apple, chair, cup (ôn) = 5 từ.
      expect(find.bySemanticsLabel(RegExp('$wd $dm: 5 từ')), findsOneWidget);
      await _tapVisible(t, find.byKey(const Key('day-table')));
      expect(find.text('$wd, $dm'), findsOneWidget);
      expect(find.text('5 từ'), findsOneWidget);
      await t.scrollUntilVisible(
        find.byKey(const Key('mode-hunt')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('mode-hunt')),
          matching: find.text('1 lần'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('CN 23: chưa có dữ liệu thì không lỗi', (t) async {
    final s = await makeState(onboarded: true);
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      AppScope(
        state: s,
        child: MaterialApp(home: StatsScreen(now: DateTime(2026, 12, 11))),
      ),
    );
    await t.pumpAndSettle();
    expect(t.widget<Text>(find.byKey(const Key('accuracy'))).data, '–');
    expect(
      find.text('Chưa có lần ôn nào. Thử đố vui hoặc thẻ lật nhé.'),
      findsOneWidget,
    );
    await t.tap(find.byKey(const Key('chart-7d')));
    await t.pumpAndSettle();
  });
}
