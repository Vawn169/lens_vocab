import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/data/stats.dart';
import 'package:lens_vocab/services/live_scan.dart';
import 'package:lens_vocab/services/recognition_tuning.dart';
import 'package:lens_vocab/services/translation.dart';
import 'package:lens_vocab/services/vision.dart';
import 'package:lens_vocab/state/app_state.dart';

import 'support/fake_services.dart';
import 'support/helpers.dart';
import 'support/memory_repository.dart';
import 'support/mock_data.dart';

void main() {
  group('CN 6: quét liên tục', () {
    late FakeCamera cam;
    late FakeLabeler labeler;
    late DateTime now;
    late List<String?> results;
    late LiveScanner live;

    setUp(() {
      cam = FakeCamera();
      labeler = FakeLabeler();
      now = DateTime(2026, 12, 11, 9);
      results = [];
      live = LiveScanner(
        camera: cam,
        labeler: labeler,
        dict: mockDictionary(),
        clock: () => now,
        onResult: (best, _) => results.add(best?.label),
      );
    });

    test('mỗi khoảng Tuning.liveFrameInterval xử lý 1 khung, bỏ khung khi đang bận; 8b: cần đủ phiếu mới hiện; dừng thì tắt luồng', () async {
      labeler.frameResults = [
        [const Candidate('Room', 0.8), const Candidate('chair', 0.7)],
        [const Candidate('Room', 0.8), const Candidate('chair', 0.7)],
        [],
      ];
      const step = Tuning.liveFrameInterval;
      await live.start();
      expect(cam.streaming, isTrue);
      final first = live.handle(const CameraFrame(1));
      expect(first, isNotNull);
      expect(live.handle(const CameraFrame(2)), isNull, reason: 'đang bận');
      await first;
      expect(
        results,
        isEmpty,
        reason: 'mới 1 khung, chưa đủ ${Tuning.liveMinVotes} phiếu',
      );

      now = now.add(step ~/ 2);
      expect(
        live.handle(const CameraFrame(3)),
        isNull,
        reason: 'chưa đủ khoảng cách giữa hai khung',
      );
      now = now.add(step);
      await live.handle(const CameraFrame(4));
      expect(results, [
        'chair',
      ], reason: 'ưu tiên nhãn có trong từ điển như khi chụp');

      // Các phiếu "chair" đã quá cửa sổ gộp; hai khung trống liên tiếp mới ẩn nhãn.
      now = now.add(Tuning.liveWindow * 2);
      await live.handle(const CameraFrame(5));
      expect(results, ['chair'], reason: '1 khung trống chưa đủ để ẩn');
      now = now.add(step);
      await live.handle(const CameraFrame(6));
      expect(results, [
        'chair',
        null,
      ], reason: 'các khung gần đây không nhận ra gì');
      expect(labeler.frames, 4);

      await live.stop();
      expect(cam.streaming, isFalse);
      now = now.add(const Duration(seconds: 2));
      expect(live.handle(const CameraFrame(7)), isNull);
    });

    test('bật/tắt quét liên tục được lưu lại', () async {
      final repo = MemoryRepository();
      final s = await makeState(repo: repo);
      expect(s.liveScan, isFalse);
      s.setLiveScan(true);
      await s.flush();
      expect((await makeState(repo: repo)).liveScan, isTrue);
    });
  });

  group('CN 7: đọc chữ và dịch', () {
    test(
      'tìm từ có trong từ điển theo tiếng Anh, không bắt nhầm một phần của từ',
      () {
        final hits = dictionaryMatches(
          'FRESH APPLE juice\nMobile PHONE case, cupboard, a Book!',
          mockDictionary(),
          'en',
        );
        expect(hits.map((w) => w.id), ['apple', 'phone', 'book']);
      },
    );

    test('tiếng Pháp: bỏ mạo từ khi so', () {
      final hits = dictionaryMatches(
        'Une tasse de café et une pomme',
        mockDictionary(),
        'fr',
      );
      expect(hits.map((w) => w.id), ['cup', 'apple']);
      expect(dictionaryMatches('Une tasse', mockDictionary(), 'en'), isEmpty);
    });

    test('dịch luôn cần gói tiếng Anh; chỉ báo những gói còn thiếu', () async {
      expect(requiredModels('fr', 'vi'), ['fr', 'vi', 'en']);
      expect(requiredModels('en', 'vi'), ['en', 'vi']);
      final t = FakeTranslator(downloaded: {'en'});
      expect(await missingModels(t, 'fr', 'vi'), ['fr', 'vi']);
      t.downloaded.addAll({'fr', 'vi'});
      expect(await missingModels(t, 'fr', 'vi'), isEmpty);
    });
  });

  group('CN 23: thống kê', () {
    final now = DateTime(2026, 12, 11, 20);
    DateTime ago(int days, [int h = 10]) => DateTime(2026, 12, 11 - days, h);
    ReviewRecord rv(
      String label,
      String lang,
      bool ok,
      ReviewMode mode,
      DateTime at,
    ) => ReviewRecord(
      label: label,
      lang: lang,
      correct: ok,
      mode: mode,
      createdAt: at,
    );

    final saved = [
      WordRecord(label: 'cup', createdAt: ago(0, 8)),
      WordRecord(label: 'apple', createdAt: ago(2)),
      WordRecord(label: 'book', createdAt: ago(9)),
    ];
    final reviews = [
      rv('cup', 'en', true, ReviewMode.quiz, ago(0, 9)),
      rv('Cup', 'ja', false, ReviewMode.flashcard, ago(0, 11)),
      rv('chair', 'en', true, ReviewMode.speak, ago(0, 12)),
      rv('apple', 'ja', true, ReviewMode.quiz, ago(6)),
      rv('phone', 'en', true, ReviewMode.hunt, ago(1)),
    ];

    test('số từ khác nhau mỗi ngày trong 7 ngày, hôm nay ở cuối', () {
      final days = wordsPerDay(saved: saved, reviews: reviews, now: now);
      expect(days.length, 7);
      expect(days.first.day, DateTime(2026, 12, 5));
      expect(days.last.day, DateTime(2026, 12, 11));
      expect(
        [for (final d in days) d.words],
        [1, 0, 0, 0, 1, 1, 2],
        reason: 'hôm nay: cup (lưu + ôn 2 lần) và chair',
      );
    });

    test(
      'tỉ lệ đúng không tính săn đồ vật; theo ngôn ngữ giữ thứ tự ngôn ngữ học',
      () {
        final acc = accuracyOf(reviews);
        expect((acc.correct, acc.total), (3, 4));
        final byLang = statsByLanguage(reviews, ['en', 'ja', 'ko']);
        expect(
          [
            for (final l in byLang)
              (l.lang, l.words, l.accuracy.correct, l.accuracy.total),
          ],
          [('en', 3, 2, 2), ('ja', 2, 1, 2), ('ko', 0, 0, 0)],
        );
        expect(byLang.last.accuracy.rate, isNull);
        expect(countsByMode(reviews), {
          ReviewMode.quiz: 2,
          ReviewMode.flashcard: 1,
          ReviewMode.speak: 1,
          ReviewMode.hunt: 1,
          ReviewMode.listen: 0,
          ReviewMode.match: 0,
          ReviewMode.sentence: 0,
          ReviewMode.typing: 0,
          ReviewMode.scramble: 0,
          ReviewMode.speed: 0,
        });
      },
    );
  });

  test('xóa toàn bộ dữ liệu tắt luôn quét liên tục', () async {
    final AppState s = await makeState();
    s.setLiveScan(true);
    await s.clearAll();
    expect(s.liveScan, isFalse);
  });
}
