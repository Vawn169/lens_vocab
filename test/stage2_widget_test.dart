import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/services/vision.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_services.dart';
import 'support/helpers.dart';
import 'support/mock_data.dart';

String _resultName(WidgetTester t) =>
    t.widget<Text>(find.byKey(const Key('result-vi'))).data!;

Future<void> _scrollToTop(WidgetTester t) => t.scrollUntilVisible(
  find.byKey(const Key('result-vi')),
  -200,
  scrollable: _scrollable(),
);

Finder _scrollable() => find
    .descendant(
      of: find.byKey(const Key('result-list')),
      matching: find.byType(Scrollable),
    )
    .first;

void main() {
  testWidgets(
    'CN 1+2: xem trước camera, chụp → ML Kit → kết quả, ghi lịch sử kèm ảnh',
    (t) async {
      final cam = FakeCamera();
      final labeler = FakeLabeler();
      final s = await makeState(onboarded: true);
      await pumpScan(
        t,
        s,
        services: fakeServices(camera: cam, labeler: labeler),
      );
      expect(find.byKey(const Key('fake-preview')), findsOneWidget);
      expect(cam.isReady, isTrue);

      await t.tap(find.byKey(const Key('shutter')));
      await t.pumpAndSettle();
      expect(labeler.paths, ['/fake/cam_1.jpg']);
      expect(find.text('Cái cốc'), findsOneWidget);
      expect(find.text('Độ chính xác 94%'), findsOneWidget);
      final scan = s.scans.single;
      expect(scan.label, 'cup');
      expect(scan.imagePath, '/fake/cam_1.jpg');
      expect(scan.candidates.length, 3);
    },
  );

  testWidgets('CN 3: chọn ảnh thư viện để nhận diện; hủy thì không làm gì', (
    t,
  ) async {
    final gallery = FakeGallery(null);
    final labeler = FakeLabeler();
    final s = await makeState(onboarded: true);
    await pumpScan(
      t,
      s,
      services: fakeServices(gallery: gallery, labeler: labeler),
    );
    await t.tap(find.byKey(const Key('pick-gallery')));
    await t.pumpAndSettle();
    expect(gallery.opens, 1);
    expect(labeler.paths, isEmpty);
    expect(s.scans, isEmpty);

    gallery.path = '/fake/gallery.jpg';
    await t.tap(find.byKey(const Key('pick-gallery')));
    await t.pumpAndSettle();
    expect(labeler.paths, ['/fake/gallery.jpg']);
    expect(find.byKey(const Key('result-vi')), findsOneWidget);
    expect(s.scans.single.imagePath, '/fake/gallery.jpg');
  });

  testWidgets(
    'CN 4: hiện các kết quả khác kèm %, chọn lại tên, tìm trong từ điển',
    (t) async {
      final s = await makeState(onboarded: true);
      await pumpScan(t, s);
      await t.tap(find.byKey(const Key('shutter')));
      await t.pumpAndSettle();

      await t.scrollUntilVisible(
        find.byKey(const Key('alt-book')),
        200,
        scrollable: _scrollable(),
      );
      expect(find.text('Quyển sách · 41%'), findsOneWidget);
      expect(find.text('Cây cảnh · 33%'), findsOneWidget);
      await t.tap(find.byKey(const Key('alt-book')));
      await t.pumpAndSettle();
      await _scrollToTop(t);
      expect(_resultName(t), 'Quyển sách');
      expect(find.text('Độ chính xác 41%'), findsOneWidget);
      expect(s.scans.single.label, 'book');

      await t.scrollUntilVisible(
        find.byKey(const Key('alt-search')),
        200,
        scrollable: _scrollable(),
      );
      await t.tap(find.byKey(const Key('alt-search')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('dict-search')), 'ghế');
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('dict-chair')));
      await t.pumpAndSettle();
      await _scrollToTop(t);
      expect(_resultName(t), 'Cái ghế');
      expect(find.text('Bạn đã chọn'), findsOneWidget);
      expect(s.scans.single.label, 'chair');

      await t.tap(find.byKey(const Key('save-word')));
      await t.pump();
      expect(s.isSaved(wordById('chair')), isTrue);
      expect(s.isSaved(wordById('cup')), isFalse);
    },
  );

  testWidgets('CN 4 + 16: lịch sử hiện % của tên đã chọn lại', (t) async {
    final s = await makeState(onboarded: true);
    await pumpScan(t, s);
    await t.tap(find.byKey(const Key('shutter')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.byKey(const Key('alt-book')),
      200,
      scrollable: _scrollable(),
    );
    await t.tap(find.byKey(const Key('alt-book')));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Đóng'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-history')));
    await t.pumpAndSettle();
    expect(find.text('Quyển sách'), findsOneWidget);
    expect(find.textContaining('41%'), findsOneWidget);
  });

  testWidgets('không nhận ra đồ vật: báo người dùng, không ghi lịch sử', (
    t,
  ) async {
    final s = await makeState(onboarded: true);
    await pumpScan(
      t,
      s,
      services: fakeServices(labeler: FakeLabeler([const []])),
    );
    await t.tap(find.byKey(const Key('shutter')));
    await t.pumpAndSettle();
    // 8b (CN 36): câu báo đổi thành "Không tìm được kết quả".
    expect(find.text('Không tìm được kết quả'), findsOneWidget);
    expect(find.byKey(const Key('result-vi')), findsNothing);
    expect(s.scans, isEmpty);
  });

  testWidgets('CN 5: bật/tắt đèn flash, đổi camera trước/sau', (t) async {
    final cam = FakeCamera();
    await pumpScan(
      t,
      await makeState(onboarded: true),
      services: fakeServices(camera: cam),
    );
    await t.tap(find.byKey(const Key('torch')));
    await t.pumpAndSettle();
    expect(cam.torch, isTrue);
    expect(find.byTooltip('Tắt đèn flash'), findsOneWidget);
    await t.tap(find.byKey(const Key('torch')));
    await t.pumpAndSettle();
    expect(cam.torch, isFalse);

    // Chụp khi đang bật đèn: chụp xong đèn tự tắt.
    await t.tap(find.byKey(const Key('torch')));
    await t.pumpAndSettle();
    expect(cam.torch, isTrue);
    await t.tap(find.byKey(const Key('shutter')));
    await t.pumpAndSettle();
    expect(cam.torch, isFalse, reason: 'chụp xong phải tắt đèn flash');
    await t.tap(find.byTooltip('Đóng'));
    await t.pumpAndSettle();
    expect(find.byTooltip('Bật đèn flash'), findsOneWidget);

    await t.tap(find.byKey(const Key('switch-camera')));
    await t.pumpAndSettle();
    expect(cam.isFront, isTrue);
    expect(
      t.widget<IconButton>(find.byKey(const Key('torch'))).onPressed,
      isNull,
      reason: 'camera trước không có flash',
    );
    await t.tap(find.byKey(const Key('switch-camera')));
    await t.pumpAndSettle();
    expect(cam.isFront, isFalse);
  });

  testWidgets('CN 5: máy chỉ có 1 camera thì nút đổi camera bị khóa', (
    t,
  ) async {
    await pumpScan(
      t,
      await makeState(onboarded: true),
      services: fakeServices(camera: FakeCamera(cameras: 1)),
    );
    expect(
      t.widget<IconButton>(find.byKey(const Key('switch-camera'))).onPressed,
      isNull,
    );
  });

  testWidgets(
    'quyền CAMERA bị từ chối: hiện hướng dẫn, mở Cài đặt, cấp quyền xong Thử lại được',
    (t) async {
      final cam = FakeCamera(
        failure: const CameraFailure(CameraFailureKind.denied),
      );
      final settings = FakeSettings();
      await pumpScan(
        t,
        await makeState(onboarded: true),
        services: fakeServices(camera: cam, settings: settings),
      );
      expect(find.byKey(const Key('camera-denied')), findsOneWidget);
      expect(find.text('Chưa có quyền dùng camera'), findsOneWidget);
      expect(find.byKey(const Key('fake-preview')), findsNothing);

      await t.tap(
        find.byKey(const Key('shutter')),
      ); // bấm chụp khi chưa có quyền: không crash
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('open-settings')));
      await t.pumpAndSettle();
      expect(settings.opens, 1);

      cam.failure = null; // người dùng đã cấp quyền trong Cài đặt
      await t.tap(find.byKey(const Key('camera-retry')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('fake-preview')), findsOneWidget);
    },
  );

  testWidgets('quay lại app sau khi vào Cài đặt thì tự mở lại camera', (
    t,
  ) async {
    final cam = FakeCamera(
      failure: const CameraFailure(CameraFailureKind.denied),
    );
    await pumpScan(
      t,
      await makeState(onboarded: true),
      services: fakeServices(camera: cam),
    );
    cam.failure = null;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pumpAndSettle();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('fake-preview')), findsOneWidget);
  });

  testWidgets('máy không có camera: báo và vẫn dùng được thư viện ảnh', (
    t,
  ) async {
    final cam = FakeCamera(
      failure: const CameraFailure(CameraFailureKind.unavailable),
    );
    final s = await makeState(onboarded: true);
    await pumpScan(t, s, services: fakeServices(camera: cam));
    expect(find.byKey(const Key('camera-unavailable')), findsOneWidget);
    await t.tap(find.byKey(const Key('pick-gallery')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('result-vi')), findsOneWidget);
  });

  testWidgets(
    'camera chỉ bật ở màn chụp, tắt khi quay về hoặc app ra nền, mở lại khi quay lại',
    (t) async {
      final cam = FakeCamera();
      await pumpApp(
        t,
        await makeState(onboarded: true),
        services: fakeServices(camera: cam),
      );
      expect(cam.isReady, isFalse, reason: 'mở app vào Trang chủ, chưa bật camera');
      await t.tap(find.byKey(const Key('nav-capture')));
      await t.pumpAndSettle();
      expect(cam.isReady, isTrue);
      await t.tap(find.byKey(const Key('scan-back')));
      await t.pumpAndSettle();
      expect(cam.isReady, isFalse);
      await t.tap(find.byKey(const Key('nav-capture')));
      await t.pumpAndSettle();
      expect(cam.isReady, isTrue);

      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await t.pumpAndSettle();
      expect(cam.isReady, isFalse);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(cam.isReady, isTrue);
    },
  );

  testWidgets(
    'CN 9 + 12: tên theo ngôn ngữ đã chọn kèm phiên âm, câu ví dụ Anh–Việt',
    (t) async {
      final s = await makeState(onboarded: true);
      s.toggleLang('fr');
      await pumpScan(t, s);
      await t.tap(find.byKey(const Key('shutter')));
      await t.pumpAndSettle();
      expect(find.text('cup'), findsOneWidget);
      expect(find.text('Tiếng Anh · /kʌp/'), findsOneWidget);
      expect(find.text('Tiếng Nhật · kappu'), findsOneWidget);
      expect(find.text('Tiếng Hàn · keop'), findsOneWidget);
      expect(find.text('la tasse'), findsOneWidget);
      expect(
        find.text('Tiếng Trung · bēizi'),
        findsNothing,
        reason: 'chưa chọn tiếng Trung',
      );
      await t.scrollUntilVisible(
        find.byKey(const Key('example-card')),
        200,
        scrollable: _scrollable(),
      );
      expect(
        find.text('I drink coffee from a cup every morning.'),
        findsOneWidget,
      );
      expect(find.text('Mỗi sáng tôi uống cà phê bằng cốc.'), findsOneWidget);
    },
  );

  testWidgets(
    'chụp lại từ đã có: giữ ảnh cũ, bấm Lưu nhiều lần chỉ tính 1, có nút dùng ảnh mới',
    (t) async {
      final s = await makeState(onboarded: true);
      await pumpScan(
        t,
        s,
        services: fakeServices(
          labeler: FakeLabeler([
            const [Candidate('cup', 0.9)],
          ]),
        ),
      );
      await t.tap(find.byKey(const Key('shutter')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('save-word')));
      await t.pump();
      await t.tap(find.byTooltip('Đóng'));
      await t.pumpAndSettle();

      await t.tap(find.byKey(const Key('shutter')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('save-word')));
      await t.pump();
      await t.tap(find.byKey(const Key('save-word')));
      await t.pump();
      final cup = s.savedOf(wordById('cup'))!;
      expect(cup.seen, 2);
      expect(cup.imagePath, '/fake/cam_1.jpg');

      t
          .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
          .hideCurrentSnackBar(); // thông báo "đã có trong sổ" tự ẩn sau vài giây
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.byKey(const Key('use-this-photo')),
        200,
        scrollable: _scrollable(),
      );
      await t.ensureVisible(find.byKey(const Key('use-this-photo')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('use-this-photo')));
      await t.pumpAndSettle();
      expect(s.savedOf(wordById('cup'))!.imagePath, '/fake/cam_2.jpg');
      expect(find.byKey(const Key('use-this-photo')), findsNothing);
      expect(SettingKeys.onboarded, 'onboarded');
    },
  );
}
