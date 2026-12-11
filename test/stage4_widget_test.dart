import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/services/vision.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_services.dart';
import 'support/helpers.dart';
import 'support/mock_data.dart';

Future<void> _openNotebook(WidgetTester t) async {
  await t.tap(find.text('Sổ từ'));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('CN 15: lọc theo chủ đề, kết hợp với lọc Đã thuộc', (t) async {
    await pumpApp(t, await makeState(onboarded: true, seed: true));
    await _openNotebook(t);
    expect(find.byKey(const Key('topic-all')), findsOneWidget);
    expect(find.text('Đồ ăn (1)'), findsOneWidget);
    final row = find.descendant(
      of: find.byKey(const Key('topic-filter')),
      matching: find.byType(Scrollable),
    );
    await t.scrollUntilVisible(
      find.byKey(const Key('topic-electronics')),
      120,
      scrollable: row,
    );
    await t.ensureVisible(find.byKey(const Key('topic-electronics')));
    await t.pumpAndSettle();
    expect(find.text('Đồ điện tử (1)'), findsOneWidget);

    await t.tap(find.byKey(const Key('topic-electronics')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('word-laptop')), findsOneWidget);
    expect(find.byKey(const Key('word-apple')), findsNothing);
    expect(find.byKey(const Key('word-chair')), findsNothing);

    await t.tap(find.text('Đã thuộc').first);
    await t.pumpAndSettle();
    expect(
      find.text('Chưa có từ nào'),
      findsOneWidget,
      reason: 'laptop chưa thuộc',
    );

    await t.tap(find.text('Tất cả'));
    await t.tap(
      find.byKey(const Key('topic-electronics')),
    ); // bấm lại chip đang chọn = bỏ lọc
    await t.pumpAndSettle();
    expect(find.byKey(const Key('word-apple')), findsOneWidget);
    expect(find.byKey(const Key('word-chair')), findsOneWidget);
  });

  testWidgets('CN 15: đổi chủ đề trong màn chi tiết, bộ lọc cập nhật theo', (
    t,
  ) async {
    final s = await makeState(onboarded: true, seed: true);
    await pumpApp(t, s);
    await _openNotebook(t);
    await t.tap(find.byKey(const Key('word-chair')));
    await t.pumpAndSettle();
    expect(find.text('Nội thất'), findsOneWidget);
    await t.tap(find.byKey(const Key('change-topic')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pick-topic-kitchen')));
    await t.pumpAndSettle();
    expect(s.savedOf(wordById('chair'))!.topic, 'kitchen');
    expect(find.text('Nhà bếp'), findsOneWidget);

    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Nhà bếp (1)'), findsOneWidget);
    expect(find.textContaining('Nội thất'), findsNothing);
  });

  testWidgets(
    'CN 17: xuất CSV → chia sẻ file có BOM, báo tên file, xóa file tạm',
    (t) async {
      final share = FakeShare();
      final tmp = Directory.systemTemp.createTempSync('lv_csv_w_');
      addTearDown(() => tmp.deleteSync(recursive: true));
      await pumpApp(
        t,
        await makeState(onboarded: true, seed: true),
        services: fakeServices(share: share, tempDir: tmp),
      );
      await _openNotebook(t);
      await t.runAsync(() async {
        await t.tap(find.byKey(const Key('export-csv')));
        // Ghi file là thao tác thật trên đĩa: chờ cho xong.
        for (var i = 0; i < 50 && share.paths.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await t.pumpAndSettle();
      expect(share.paths, hasLength(1));
      expect(share.contents.single.take(3), [
        0xEF,
        0xBB,
        0xBF,
      ], reason: 'BOM UTF-8 (utf8.decode tự bỏ BOM nên kiểm tra byte)');
      final csv = utf8.decode(share.contents.single);
      expect(csv, contains('ノートパソコン'));
      expect('\r\n'.allMatches(csv).length, 6, reason: 'tiêu đề + 5 từ');
      expect(
        find.textContaining('Đã xuất 5 từ ra file lensvocab_so_tu_'),
        findsOneWidget,
      );
      expect(File(share.paths.single).existsSync(), isFalse);
    },
  );

  testWidgets(
    'CN 17: hủy chia sẻ thì báo đã hủy; sổ trống thì nút xuất bị khóa',
    (t) async {
      final share = FakeShare(outcome: ShareOutcome.dismissed);
      await pumpApp(
        t,
        await makeState(onboarded: true, seed: true),
        services: fakeServices(share: share),
      );
      await _openNotebook(t);
      await t.runAsync(() async {
        await t.tap(find.byKey(const Key('export-csv')));
        for (var i = 0; i < 50 && share.paths.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await t.pumpAndSettle();
      expect(find.text('Đã hủy chia sẻ'), findsOneWidget);
    },
  );

  testWidgets('CN 17: sổ trống thì không bấm xuất được', (t) async {
    await pumpApp(t, await makeState(onboarded: true));
    await _openNotebook(t);
    expect(
      t.widget<IconButton>(find.byKey(const Key('export-csv'))).onPressed,
      isNull,
    );
  });
}
