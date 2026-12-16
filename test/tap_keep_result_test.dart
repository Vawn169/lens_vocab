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
  testWidgets(
    'CN 38: chạm sang vật khác (vùng chạm có nhiều nhãn) vẫn bấm quay lại kết quả cũ được',
    (t) async {
      final s = await makeState(onboarded: true);
      s.setAutoSpeak(false);
      final labeler = FakeLabeler(const [
        // Ảnh chụp: kết quả chính là cup.
        [Candidate('cup', 0.94), Candidate('book', 0.41)],
        // Vùng chạm: 5 nhãn, đủ đẩy "cup" ra khỏi danh sách nếu không giữ lại.
        [
          Candidate('apple', 0.9),
          Candidate('Skin', 0.8),
          Candidate('Nail', 0.7),
          Candidate('Flesh', 0.6),
          Candidate('Mouth', 0.55),
        ],
      ]);
      await pumpScan(
        t,
        s,
        services: fakeServices(
          images: FakeImageTools(sharp: 1000),
          labeler: labeler,
        ),
      );
      await t.tap(find.byKey(const Key('shutter')));
      await t.pumpAndSettle();
      final cup = mockDictionary().lookup('cup').vi;
      expect(_vi(t), cup);

      await t.tap(find.byKey(const Key('result-image')));
      await t.pump();
      await _waitTap(t);
      expect(_vi(t), mockDictionary().lookup('apple').vi);

      final back = find.byKey(const Key('alt-cup'));
      await t.scrollUntilVisible(
        back,
        200,
        scrollable: find.descendant(
          of: find.byKey(const Key('result-list')),
          matching: find.byType(Scrollable),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(back);
      await t.pumpAndSettle();
      await t.drag(find.byKey(const Key('result-list')), const Offset(0, 2000));
      await t.pumpAndSettle();
      expect(_vi(t), cup);
    },
  );
}
