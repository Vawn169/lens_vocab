import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_services.dart';
import 'support/helpers.dart';
import 'support/mock_data.dart';

/// Chờ việc đọc/ghi file thật (xóa file cắt tạm) xong: chạy thật một chút rồi vẽ lại.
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

String _vi(WidgetTester t) =>
    t.widget<Text>(find.byKey(const Key('result-vi'))).data!;

void main() {
  testWidgets('CN 36: tin cậy mà ảnh hơi mờ → vẫn hiện kết quả kèm cảnh báo', (
    t,
  ) async {
    final s = await makeState(onboarded: true);
    s.setAutoSpeak(false);
    await pumpScan(
      t,
      s,
      services: fakeServices(images: FakeImageTools(sharp: 5)),
    );
    await t.tap(find.byKey(const Key('shutter')));
    await t.pumpAndSettle();
    expect(_vi(t), mockDictionary().lookup('cup').vi);
    expect(find.byKey(const Key('blur-warning')), findsOneWidget);
    expect(
      find.text('Ảnh hơi mờ, kết quả có thể chưa chính xác'),
      findsOneWidget,
    );
    expect(s.scans, hasLength(1));
  });

  testWidgets('CN 36: ảnh nét thì không có cảnh báo mờ', (t) async {
    final s = await makeState(onboarded: true);
    s.setAutoSpeak(false);
    await pumpScan(t, s);
    await t.tap(find.byKey(const Key('shutter')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('result-vi')), findsOneWidget);
    expect(find.byKey(const Key('blur-warning')), findsNothing);
  });

  testWidgets(
    'CN 36: mờ và không đủ tin cậy → báo chụp lại; nét mà không tin cậy → không tìm được kết quả (cả ảnh thư viện)',
    (t) async {
      final s = await makeState(onboarded: true);
      final images = FakeImageTools(sharp: 5);
      await pumpScan(
        t,
        s,
        services: fakeServices(
          images: images,
          labeler: FakeLabeler([
            const [Candidate('cup', 0.4)],
          ]),
        ),
      );
      await t.tap(find.byKey(const Key('shutter')));
      await t.pumpAndSettle();
      expect(
        find.text(
          'Ảnh quá mờ, không nhận diện được. Hãy giữ máy yên rồi chụp lại',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('result-vi')), findsNothing);
      expect(s.scans, isEmpty);

      ScaffoldMessenger.of(t.element(find.byKey(const Key('shutter'))))
          .hideCurrentSnackBar();
      await t.pumpAndSettle();
      images.sharp = 1000;
      await t.tap(find.byKey(const Key('pick-gallery')));
      await t.pumpAndSettle();
      expect(find.text('Không tìm được kết quả'), findsOneWidget);
      expect(find.byKey(const Key('result-vi')), findsNothing);
      expect(s.scans, isEmpty);
    },
  );

  testWidgets(
    'CN 38: chạm vào ảnh → cắt vùng quanh điểm chạm, nhận diện và đổi kết quả',
    (t) async {
      final s = await makeState(onboarded: true);
      s.setAutoSpeak(false);
      final images = FakeImageTools(sharp: 5);
      final labeler =
          FakeLabeler(); // lần 1: cup (ảnh chụp), lần 2: apple (vùng chạm)
      await pumpScan(
        t,
        s,
        services: fakeServices(images: images, labeler: labeler),
      );
      await t.tap(find.byKey(const Key('shutter')));
      await t.pumpAndSettle();
      expect(_vi(t), mockDictionary().lookup('cup').vi);
      expect(
        find.byKey(const Key('tap-hint')),
        findsNothing,
        reason: 'không có dòng gợi ý',
      );
      expect(find.textContaining('Chạm vào'), findsNothing);
      expect(find.byKey(const Key('blur-warning')), findsOneWidget);

      await t.tap(find.byKey(const Key('result-image')));
      await t.pump();
      expect(
        find.byKey(const Key('tap-marker')),
        findsOneWidget,
        reason: 'đánh dấu chỗ đang nhận diện',
      );
      await _waitTap(t);

      expect(images.crops, hasLength(1));
      final r = images.crops.single;
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(1));
      expect(
        r.center.dx,
        closeTo(0.5, 0.01),
        reason: 'chạm giữa ảnh thì cắt giữa ảnh',
      );
      expect(
        labeler.paths.last,
        images.cropPaths.single,
        reason: 'ML Kit đọc vùng đã cắt',
      );
      expect(_vi(t), mockDictionary().lookup('apple').vi);
      expect(find.text('Độ chính xác 87%'), findsOneWidget);
      expect(
        find.byKey(const Key('blur-warning')),
        findsNothing,
        reason: 'cảnh báo mờ chỉ cho kết quả cả ảnh',
      );
      expect(find.byKey(const Key('tap-marker')), findsNothing);
      expect(
        s.scans.single.label,
        'apple',
        reason: 'lịch sử ghi theo kết quả mới',
      );
    },
  );

  testWidgets(
    'CN 38: vùng chạm không nhận ra gì đủ tin cậy → "Không nhận ra đồ vật ở đây", giữ kết quả cũ',
    (t) async {
      final s = await makeState(onboarded: true);
      s.setAutoSpeak(false);
      final labeler = FakeLabeler([
        const [Candidate('cup', 0.94)],
        const [Candidate('apple', 0.3)],
      ]);
      await pumpScan(t, s, services: fakeServices(labeler: labeler));
      await t.tap(find.byKey(const Key('shutter')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('result-image')));
      await _waitTap(t);
      expect(find.text('Không nhận ra đồ vật ở đây'), findsOneWidget);
      expect(_vi(t), mockDictionary().lookup('cup').vi);
      expect(s.scans.single.label, 'cup');
    },
  );
}
