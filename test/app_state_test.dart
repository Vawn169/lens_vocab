import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/photo_store.dart';
import 'package:lens_vocab/data/language.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/data/word.dart';
import 'package:lens_vocab/data/sqlite_repository.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/mock_data.dart';

void main() {
  sqfliteFfiInit();
  late Directory tmp;
  late PhotoStore photos;
  final opened = <SqliteRepository>[];

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('lv_state_');
    photos = PhotoStore(Directory(p.join(tmp.path, 'photos')));
  });
  tearDown(() async {
    for (final r in opened) {
      await r.close();
    }
    opened.clear();
    tmp.deleteSync(recursive: true);
  });

  /// Mô phỏng "mở app": mở database trên đĩa và nạp trạng thái.
  Future<AppState> launch() async {
    final repo = await SqliteRepository.open(
      databaseFactoryFfi,
      p.join(tmp.path, 'lens_vocab.db'),
    );
    opened.add(repo);
    return AppState.load(repo: repo, dict: mockDictionary(), photos: photos);
  }

  /// Tạo một file ảnh giả như ảnh camera để thử lưu ảnh.
  Future<String> fakeCameraPhoto() async {
    final f = File(
      p.join(tmp.path, 'cam_${DateTime.now().microsecondsSinceEpoch}.jpg'),
    );
    await f.writeAsBytes([0xFF, 0xD8, 0xFF, 0xD9]);
    return photos.keep(f.path);
  }

  test('CN 8 + 24: ngôn ngữ và cài đặt vẫn còn khi tắt app mở lại', () async {
    var s = await launch();
    expect(s.onboarded, isFalse);
    expect(s.langs, ['en', 'ja', 'ko']);
    expect(s.autoSpeak, isTrue);
    s.finishOnboarding();
    s.toggleLang('ko');
    s.toggleLang('fr');
    s.setDarkMode(true);
    s.setAutoSpeak(false);
    s.setReminder(const TimeOfDay(hour: 7, minute: 5));
    await s.flush();

    s = await launch();
    expect(s.onboarded, isTrue);
    expect(s.langs, ['en', 'ja', 'fr']);
    expect(s.darkMode, isTrue);
    expect(s.autoSpeak, isFalse);
    expect(s.reminder, const TimeOfDay(hour: 7, minute: 5));

    s.setReminder(null);
    await s.flush();
    expect((await launch()).reminder, isNull);
  });

  test('CN 13: lưu từ kèm ảnh, mở lại app vẫn còn từ và file ảnh', () async {
    var s = await launch();
    final img = await fakeCameraPhoto();
    expect(s.save(wordById('cup'), imagePath: img), isTrue);
    expect(s.save(wordById('cup')), isFalse); // lưu lần 2: chỉ tăng số lần gặp
    s.setLearned(wordById('cup'), true);
    await s.flush();

    s = await launch();
    final cup = s.savedOf(wordById('cup'))!;
    expect(cup.imagePath, img);
    expect(File(img).existsSync(), isTrue);
    expect(cup.seen, 2);
    expect(cup.learned, isTrue);
    expect(cup.topic, 'kitchen');
    expect(cup.word.vi, 'Cái cốc');

    s.remove(wordById('cup'));
    await s.flush();
    expect(
      File(img).existsSync(),
      isFalse,
      reason: 'xóa từ thì xóa luôn ảnh không còn dùng',
    );
    expect((await launch()).saved, isEmpty);
  });

  test(
    'CN 16: lịch sử quét lưu cả từ chưa lưu; xóa lịch sử giữ ảnh của từ đã lưu',
    () async {
      var s = await launch();
      final a = await fakeCameraPhoto();
      final b = await fakeCameraPhoto();
      s.recordScan('cup', 0.9, imagePath: a);
      s.recordScan('Volcano', 0.6, imagePath: b); // nhãn ngoài từ điển
      s.save(wordById('cup'), imagePath: a);
      await s.flush();

      s = await launch();
      expect(s.scans.map((e) => e.label), ['Volcano', 'cup']);
      expect(s.dict.lookup(s.scans.first.label).translated, isFalse);

      s.deleteScan(s.scans.first);
      await s.flush();
      expect(File(b).existsSync(), isFalse);
      expect((await launch()).scans.map((e) => e.label), ['cup']);

      s.clearHistory();
      await s.flush();
      expect(s.scans, isEmpty);
      expect(
        File(a).existsSync(),
        isTrue,
        reason: 'ảnh còn dùng cho từ trong sổ',
      );
      expect((await launch()).scans, isEmpty);
    },
  );

  test('CN 24: xóa toàn bộ dữ liệu đưa app về trạng thái mới cài', () async {
    var s = await launch();
    final img = await fakeCameraPhoto();
    s.finishOnboarding();
    s.toggleLang('de');
    s.setDarkMode(true);
    s.save(wordById('cup'), imagePath: img);
    s.recordScan('cup', 0.9, imagePath: img);
    await s.flush();

    await s.clearAll();
    expect(s.onboarded, isFalse);
    expect(s.saved, isEmpty);
    expect(File(img).existsSync(), isFalse);

    s = await launch();
    expect(s.onboarded, isFalse);
    expect(s.langs, ['en', 'ja', 'ko']);
    expect(s.darkMode, isFalse);
    expect(s.saved, isEmpty);
    expect(s.scans, isEmpty);
  });

  test('lưu lại nhãn đã có: giữ ảnh cũ, tăng số lần gặp; "Dùng ảnh này" thì thay và xóa ảnh cũ', () async {
    var s = await launch();
    final a = await fakeCameraPhoto();
    final b = await fakeCameraPhoto();
    s.save(wordById('cup'), imagePath: a);
    expect(s.save(wordById('cup'), imagePath: b), isFalse);
    expect(s.savedOf(wordById('cup'))!.imagePath, a);
    expect(s.savedOf(wordById('cup'))!.seen, 2);

    s.replacePhoto(wordById('cup'), b);
    await s.flush();
    expect(File(a).existsSync(), isFalse, reason: 'ảnh cũ không còn ai dùng');
    s = await launch();
    expect(s.savedOf(wordById('cup'))!.imagePath, b);
  });

  test('CN 4: chọn lại tên cho lần quét được lưu xuống máy', () async {
    var s = await launch();
    final rec = s.recordScan(
      'cup',
      0.9,
      candidates: const [Candidate('cup', 0.9), Candidate('book', 0.4)],
    );
    s.relabelScan(rec, 'book');
    await s.flush();
    s = await launch();
    expect(s.scans.single.label, 'book');
    expect(s.scans.single.candidates.map((c) => c.label), ['cup', 'book']);
  });

  test('CN 15: chủ đề mặc định theo từ điển, đổi được và vẫn còn sau khi mở lại app', () async {
    var s = await launch();
    s.save(wordById('cup'));
    s.save(wordById('chair'));
    s.save(wordById('laptop'));
    expect(s.savedOf(wordById('cup'))!.topic, 'kitchen');
    expect(s.topicCounts(), [
      ('kitchen', 1),
      ('electronics', 1),
      ('furniture', 1),
    ]);
    s.setTopic(wordById('chair'), 'kitchen');
    await s.flush();
    s = await launch();
    expect(s.savedOf(wordById('chair'))!.topic, 'kitchen');
    expect(s.topicCounts(), [('kitchen', 2), ('electronics', 1)]);
  });

  test('chuỗi ngày học tính từ dữ liệu thật', () {
    final now = DateTime(2026, 12, 10, 20);
    DateTime d(int day, [int h = 9]) => DateTime(2026, 12, day, h);
    expect(computeStreak([], now), 0);
    expect(computeStreak([d(10), d(9), d(8), d(6)], now), 3);
    expect(
      computeStreak([d(9), d(8)], now),
      2,
      reason: 'hôm nay chưa học vẫn giữ chuỗi tới hôm qua',
    );
    expect(computeStreak([d(8)], now), 0);
    expect(computeStreak([d(10, 1), d(10, 23)], now), 1);
    expect(
      computeStreak([
        DateTime(2026, 11, 30),
        DateTime(2026, 12, 1),
      ], DateTime(2026, 12, 1, 8)),
      2,
      reason: 'qua tháng',
    );
  });

  test('đọc/ghi giờ nhắc', () {
    expect(formatTime(const TimeOfDay(hour: 7, minute: 5)), '07:05');
    expect(parseTime('20:30'), const TimeOfDay(hour: 20, minute: 30));
    expect(parseTime('25:00'), isNull);
    expect(parseTime(null), isNull);
  });

  test('từ Gemini tạo: thêm vào từ điển, mở lại app vẫn còn, lưu vào sổ được', () async {
    final s1 = await launch();
    const w = Word(
      id: 'Zipper',
      emoji: '🤐',
      vi: 'Khóa kéo',
      terms: {'en': Term('zipper', '/ˈzɪpər/'), 'ja': Term('ファスナー', 'fasunā')},
      example: 'Close the zipper.',
      exampleVi: 'Kéo khóa lại.',
      onlineOnly: true,
      aiMade: true,
    );
    s1.addAiWord(w);
    expect(s1.dict.find('zipper')?.vi, 'Khóa kéo');
    s1.addAiWord(w); // thêm lần nữa không sao
    await s1.flush();

    final s2 = await launch();
    final back = s2.dict.find('Zipper')!;
    expect(back.vi, 'Khóa kéo');
    expect(back.aiMade, isTrue);
    expect(back.terms['ja']!.reading, 'fasunā');
    expect(s2.dict.lookup('Zipper').translated, isTrue);
  });
}
