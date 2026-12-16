import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/services/recognition_tuning.dart';
import 'package:lens_vocab/widgets/object_boxes.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_services.dart';
import 'support/helpers.dart';
import 'support/mock_data.dart';

/// Ảnh giả 400×300: A = cái cốc ở giữa, B = quả táo ở góc trên trái.
const _a = Rect.fromLTRB(120, 80, 280, 240);
const _b = Rect.fromLTRB(10, 10, 110, 110);

ObjectBoxesPainter _painter(WidgetTester t) =>
    t.widget<CustomPaint>(find.byKey(const Key('object-boxes'))).painter!
        as ObjectBoxesPainter;

String _vi(WidgetTester t) =>
    t.widget<Text>(find.byKey(const Key('result-vi'))).data!;

/// Chờ việc đọc/ghi file thật (CN 38 xóa file cắt tạm) xong.
Future<void> _waitTap(WidgetTester t) async {
  for (var i = 0; i < 200; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await t.pump();
    if (i > 3 && find.byKey(const Key('tap-marker')).evaluate().isEmpty) break;
  }
  await t.pump(const Duration(milliseconds: 500));
}

Future<void> _tapAt(WidgetTester t, Offset local) async {
  await t.tapAt(t.getTopLeft(find.byKey(const Key('result-image'))) + local);
  await t.pump();
}

void main() {
  testWidgets(
    'CN 37: nhiều đồ vật → hiện đồ vật nổi bật nhất, viền hiện ~1 giây rồi mờ dần; bấm vùng đồ vật (viền đã ẩn) thì đổi kết quả',
    (t) async {
      final s = await makeState(onboarded: true);
      s.setAutoSpeak(false);
      final images = FakeImageTools();
      final labeler = FakeLabeler([
        const [Candidate('book', 0.5)], // cả ảnh: không đủ tin cậy
        const [Candidate('apple', 0.8)], // vùng B
        const [Candidate('cup', 0.9)], // vùng A
      ]);
      await pumpScan(
        t,
        s,
        services: fakeServices(
          images: images,
          labeler: labeler,
          detector: FakeObjectDetector([_b, _a]),
        ),
      );
      await t.tap(find.byKey(const Key('shutter')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      await t.pump(const Duration(milliseconds: 300));

      expect(
        _vi(t),
        mockDictionary().lookup('cup').vi,
        reason: 'cốc to và ở giữa ảnh',
      );
      expect(s.scans.single.label, 'cup');
      expect(find.text('Độ chính xác 90%'), findsOneWidget);
      expect(
        find.textContaining('Chạm vào'),
        findsNothing,
        reason: 'không có dòng gợi ý',
      );
      final boxes = _painter(t).rects;
      expect(boxes, hasLength(2));
      expect(_painter(t).opacity, 1);

      // Viền bắt đầu hiện từ lúc mở màn (đã qua 600 ms ở trên).
      await t.pump(Tuning.boxShowDuration - const Duration(milliseconds: 600));
      await t.pump(Tuning.boxFadeDuration ~/ 2);
      expect(
        _painter(t).opacity,
        inExclusiveRange(0, 1),
        reason: 'đang mờ dần',
      );
      await t.pumpAndSettle();
      expect(_painter(t).opacity, 0, reason: 'viền đã ẩn');

      // Viền đã ẩn nhưng vùng quả táo vẫn bấm được.
      await _tapAt(t, boxes[1].center);
      expect(_vi(t), mockDictionary().lookup('apple').vi);
      expect(find.text('Độ chính xác 80%'), findsOneWidget);
      expect(_painter(t).opacity, 1, reason: 'viền đồ vật vừa bấm sáng lại');
      expect(_painter(t).rects, [boxes[1]], reason: 'chỉ sáng viền đồ vật đó');
      expect(
        s.scans.single.label,
        'apple',
        reason: 'lịch sử theo đồ vật đang chọn',
      );
      expect(
        images.crops,
        hasLength(2),
        reason: 'bấm vào đồ vật không cắt/nhận diện lại',
      );
      await t.pumpAndSettle();

      await t.tap(find.byKey(const Key('save-word')));
      await t.pumpAndSettle();
      expect(
        s.savedOf(mockDictionary().lookup('apple')),
        isNotNull,
        reason: 'lưu đồ vật đang chọn',
      );

      // Bấm chỗ không có đồ vật → nhận diện vùng quanh chỗ bấm (CN 38).
      ScaffoldMessenger.of(t.element(find.byKey(const Key('result-vi'))))
          .hideCurrentSnackBar();
      await t.pumpAndSettle();
      final size = t.getSize(find.byKey(const Key('result-image')));
      await _tapAt(t, Offset(size.width - 12, size.height - 12));
      await _waitTap(t);
      expect(images.crops, hasLength(3));
      expect(find.text('Không nhận ra đồ vật ở đây'), findsOneWidget);
    },
  );

  testWidgets(
    'CN 37: mô hình chưa tải về (máy chưa có mạng) → chạy như cũ, không viền, không báo lỗi',
    (t) async {
      final s = await makeState(onboarded: true);
      s.setAutoSpeak(false);
      final detector = FakeObjectDetector([_a, _b])
        ..error = Exception('Waiting for the model to be downloaded');
      await pumpScan(t, s, services: fakeServices(detector: detector));
      await t.tap(find.byKey(const Key('shutter')));
      await t.pumpAndSettle();
      expect(detector.calls, 1);
      expect(_vi(t), mockDictionary().lookup('cup').vi);
      expect(find.byKey(const Key('object-boxes')), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    },
  );

  testWidgets(
    'CN 37: Object Detection treo → chờ tối đa Tuning.detectTimeout rồi chạy như cũ',
    (t) async {
      final s = await makeState(onboarded: true);
      s.setAutoSpeak(false);
      final detector = FakeObjectDetector([_a, _b])..hang = true;
      await pumpScan(t, s, services: fakeServices(detector: detector));
      await t.tap(find.byKey(const Key('shutter')));
      await t.pump();
      await t.pump(Tuning.detectTimeout);
      await t.pumpAndSettle();
      expect(_vi(t), mockDictionary().lookup('cup').vi);
      expect(find.byKey(const Key('object-boxes')), findsNothing);
    },
  );

  testWidgets(
    'CN 37: trang Quyền riêng tư nói mô hình tìm đồ vật có thể tải qua Google Play services, ảnh vẫn xử lý trên máy',
    (t) async {
      final s = await makeState(onboarded: true);
      await pumpApp(t, s);
      await t.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Cá nhân'),
        ),
      );
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.byKey(const Key('open-privacy')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('open-privacy')));
      await t.pumpAndSettle();
      final item = find.textContaining(
        'qua Google Play services khi máy có mạng',
      );
      await t.scrollUntilVisible(
        item,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Mô hình tìm đồ vật'), findsOneWidget);
      expect(
        find.textContaining('Ảnh vẫn được xử lý trên máy, không gửi đi'),
        findsOneWidget,
      );
    },
  );
}
