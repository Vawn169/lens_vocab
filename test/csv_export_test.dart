import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/services/csv_export.dart';
import 'package:lens_vocab/services/vision.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:path/path.dart' as p;

import 'support/fake_services.dart';
import 'support/mock_data.dart';

SavedWord _saved(
  String id, {
  bool learned = false,
  int seen = 1,
  String? topic,
}) => SavedWord(
  mockDictionary().lookup(id),
  WordRecord(
    label: id,
    createdAt: DateTime(2026, 12, 11, 9, 5),
    learned: learned,
    seen: seen,
    topic: topic,
  ),
);

void main() {
  final dict = mockDictionary();

  test('ô CSV: bọc ngoặc khi có dấu phẩy / ngoặc kép / xuống dòng; chặn công thức Excel', () {
    expect(csvField('cup'), 'cup');
    expect(csvField(null), '');
    expect(csvField(3), '3');
    expect(csvField('a, b'), '"a, b"');
    expect(csvField('say "hi"'), '"say ""hi"""');
    expect(csvField('dòng 1\ndòng 2'), '"dòng 1\ndòng 2"');
    expect(csvField('=1+1'), "'=1+1");
    expect(csvField('-x'), "'-x");
  });

  test('tên file có ngày giờ', () {
    expect(
      exportFileName(DateTime(2026, 12, 1, 7, 3)),
      'lensvocab_so_tu_20261201_0703.csv',
    );
  });

  test('CN 17: CSV có BOM, dòng CRLF, đủ cột 7 ngôn ngữ + phiên âm, tiếng Việt giữ nguyên', () {
    final csv = buildNotebookCsv([
      _saved('cup', learned: true, seen: 3),
      _saved('Volcano'),
    ], dict);
    expect(csv.startsWith('﻿'), isTrue);
    expect(csv.endsWith('\r\n'), isTrue);
    final lines = csv.substring(1).split('\r\n')..removeLast();
    expect(lines.length, 3);
    final header = lines[0].split(',');
    expect(header.take(3), ['Nhãn (ML Kit)', 'Tiếng Việt', 'Chủ đề']);
    expect(
      header,
      containsAll([
        'Tiếng Nhật',
        'Phiên âm Tiếng Nhật',
        'Tiếng Tây Ban Nha',
        'Câu ví dụ (VI)',
        'Đã thuộc',
        'Ngày lưu',
      ]),
    );
    expect(header, isNot(contains('Phiên âm Tiếng Pháp')));
    expect(header.length, 3 + 7 + 4 + 6);

    final cup = lines[1].split(',');
    expect(cup[0], 'cup');
    expect(cup[1], 'Cái cốc');
    expect(cup[2], 'Nhà bếp');
    expect(cup[header.indexOf('Tiếng Nhật')], 'カップ');
    expect(cup[header.indexOf('Phiên âm Tiếng Nhật')], 'kappu');
    expect(cup[header.indexOf('Tiếng Pháp')], 'la tasse');
    expect(
      cup[header.indexOf('Câu ví dụ (VI)')],
      'Mỗi sáng tôi uống cà phê bằng cốc.',
    );
    expect(cup[header.indexOf('Đã thuộc')], 'Có');
    expect(cup[header.indexOf('Số lần gặp')], '3');
    expect(cup[header.indexOf('Ngày lưu')], '11/12/2026 09:05');

    final v = lines[2].split(',');
    expect(v[1], 'Volcano');
    expect(v[header.indexOf('Tiếng Anh')], 'volcano');
    expect(v[header.indexOf('Tiếng Nhật')], '');
    expect(v.last, 'Chưa');
  });

  test('sổ trống vẫn xuất được dòng tiêu đề', () {
    expect(
      buildNotebookCsv(
        [],
        dict,
      ).substring(1).split('\r\n').where((l) => l.isNotEmpty).length,
      1,
    );
  });

  group('xuất file và chia sẻ', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('lv_csv_'));
    tearDown(() => tmp.deleteSync(recursive: true));

    test(
      'ghi file UTF-8 có BOM, mở chia sẻ dạng text/csv, xong thì xóa file tạm',
      () async {
        final share = FakeShare();
        final r = await exportNotebook(
          words: [_saved('cup')],
          dict: dict,
          share: share,
          tempDir: tmp,
          now: DateTime(2026, 12, 11, 21, 30),
        );
        expect(r.outcome, ShareOutcome.shared);
        expect(r.fileName, 'lensvocab_so_tu_20261211_2130.csv');
        expect(r.count, 1);
        expect(p.basename(share.paths.single), r.fileName);
        expect(share.mimeTypes.single, 'text/csv');
        expect(share.contents.single.take(3), [
          0xEF,
          0xBB,
          0xBF,
        ], reason: 'BOM UTF-8');
        expect(utf8.decode(share.contents.single), contains('Cái cốc'));
        expect(
          File(share.paths.single).existsSync(),
          isFalse,
          reason: 'file tạm đã xóa',
        );
      },
    );

    test('người dùng hủy hoặc chia sẻ lỗi: vẫn xóa file tạm', () async {
      final dismissed = FakeShare(outcome: ShareOutcome.dismissed);
      final r = await exportNotebook(
        words: [_saved('cup')],
        dict: dict,
        share: dismissed,
        tempDir: tmp,
        now: DateTime(2026),
      );
      expect(r.outcome, ShareOutcome.dismissed);
      expect(File(dismissed.paths.single).existsSync(), isFalse);

      final broken = FakeShare(error: Exception('không có app nào'));
      await expectLater(
        exportNotebook(
          words: [_saved('cup')],
          dict: dict,
          share: broken,
          tempDir: tmp,
          now: DateTime(2026),
        ),
        throwsException,
      );
      expect(File(broken.paths.single).existsSync(), isFalse);
    });
  });
}
