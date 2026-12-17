import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/dictionary.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/data/stats.dart';
import 'package:lens_vocab/data/word_drill.dart';
import 'package:lens_vocab/screens/match_screen.dart';
import 'package:lens_vocab/screens/speed_screen.dart';
import 'package:lens_vocab/screens/spell_screen.dart';
import 'package:lens_vocab/screens/text_result_screen.dart';
import 'package:lens_vocab/services/translation.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:lens_vocab/widgets/common.dart';
import 'package:material_ui/material_ui.dart';

import 'support/helpers.dart';
import 'support/mock_data.dart';

/// Sửa các lỗi từ buổi thử trên máy 16–17/12/2026 (docs/kiem_thu_tren_may.md).
void main() {
  Future<AppState> open(WidgetTester t, Widget page, {AppState? state}) async {
    final s = state ?? await makeState(onboarded: true);
    await pumpApp(t, s);
    Navigator.of(t.element(find.byType(NavigationBar))).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );
    await t.pumpAndSettle();
    return s;
  }

  ReviewRecord r(ReviewMode m, {bool ok = true, String label = 'cup'}) =>
      ReviewRecord(label: label, lang: 'en', correct: ok, mode: m, createdAt: DateTime.now());

  group('A1 + C9: Gõ từ', () {
    testWidgets('có nút nộp ngay trong ô nhập (không bị bàn phím che); trả lời xong hiện đủ chữ', (
      t,
    ) async {
      final s = await open(t, const SpellScreen(kind: SpellKind.typing, seed: 2));
      final vi = t.widget<Text>(find.byKey(const Key('spell-vi'))).data!;
      final w = mockWords.firstWhere((x) => x.vi == vi);
      final a = spellAnswer(w);
      final field = t.widget<TextField>(find.byKey(const Key('spell-input')));
      expect(field.scrollPadding.bottom, greaterThanOrEqualTo(120));

      await t.enterText(find.byKey(const Key('spell-input')), a);
      await t.pump();
      await t.tap(find.byKey(const Key('spell-submit')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('spell-right')), findsOneWidget);
      expect(t.widget<Text>(find.byKey(const Key('spell-hint'))).data, spellHint(a, letterCount(a)));
      expect(t.widget<Text>(find.byKey(const Key('spell-hint'))).data, isNot(contains('_')));
      expect(s.reviews.single.correct, isTrue);
    });
  });

  testWidgets('A3: chơi xong một lượt Ghép cặp thì Thống kê đếm đủ số lần nối', (t) async {
    final s = await open(t, const MatchScreen(seed: 3));
    final ids = [
      for (final e in find
          .byWidgetPredicate(
            (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('match-img-'),
          )
          .evaluate())
        (e.widget.key! as ValueKey<String>).value.substring('match-img-'.length),
    ];
    expect(ids, hasLength(matchPairs));
    for (final id in ids) {
      await t.tap(find.byKey(Key('match-img-$id')));
      await t.pump();
      await t.tap(find.byKey(Key('match-name-$id')));
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(find.byKey(const Key('match-done')), findsOneWidget);
    expect(countsByMode(s.reviews)[ReviewMode.match], matchPairs);
  });

  group('B4: Đúng hay Sai', () {
    testWidgets('điểm = đúng − sai (không âm): bấm bừa không phá được kỷ lục', (t) async {
      final s = await open(t, const SpeedScreen(seed: 5, round: Duration(seconds: 5)));
      await t.tap(find.byKey(const Key('speed-start')));
      await t.pump();
      Future<void> answer({required bool right}) async {
        final w = t.widget<ObjectThumb>(find.byKey(const Key('speed-photo'))).word;
        final shown = t.widget<Text>(find.byKey(const Key('speed-name'))).data!;
        final isTrue = shown == w.nameIn(s.langs.first);
        await t.tap(find.byKey(Key((isTrue == right) ? 'speed-true' : 'speed-false')));
        await t.pump();
        await t.pump(right ? const Duration(milliseconds: 250) : const Duration(milliseconds: 800));
      }

      await answer(right: true);
      await answer(right: false);
      await answer(right: false);
      expect(t.widget<Text>(find.byKey(const Key('speed-score'))).data, '0 điểm');
      await t.pump(const Duration(seconds: 5));
      await t.pump();
      expect(find.text('Hết giờ! 0 điểm'), findsOneWidget);
      expect(s.bestSpeed, isNull);
    });

    testWidgets('trả lời sai thì khóa nút khoảng 0,7 giây, bấm trong lúc khóa không tính', (t) async {
      final s = await open(t, const SpeedScreen(seed: 5, round: Duration(seconds: 10)));
      await t.tap(find.byKey(const Key('speed-start')));
      await t.pump();
      Key wrongKey() {
        final w = t.widget<ObjectThumb>(find.byKey(const Key('speed-photo'))).word;
        final shown = t.widget<Text>(find.byKey(const Key('speed-name'))).data!;
        return Key(shown == w.nameIn(s.langs.first) ? 'speed-false' : 'speed-true');
      }

      final before = s.reviews.length;
      await t.tap(find.byKey(wrongKey()));
      await t.pump();
      expect(s.reviews.length, before + 1);
      // Đang khóa: nút tắt, bấm không ghi thêm câu trả lời.
      expect(t.widget<FilledButton>(find.byKey(const Key('speed-true'))).onPressed, isNull);
      await t.tap(find.byKey(const Key('speed-true')), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 300));
      expect(s.reviews.length, before + 1);
      // Hết khóa thì bấm lại được.
      await t.pump(const Duration(milliseconds: 600));
      expect(t.widget<FilledButton>(find.byKey(const Key('speed-true'))).onPressed, isNotNull);
      await t.tap(find.byKey(const Key('speed-true')));
      await t.pump();
      expect(s.reviews.length, before + 2);
      await t.pump(const Duration(seconds: 10));
      await t.pump();
    });

    test('lượt Đúng hay Sai không tính vào mục tiêu ngày, biểu đồ, tỉ lệ đúng, thử thách', () async {
      final s = await makeState(onboarded: true);
      final w = s.dict.find('cup')!;
      for (var i = 0; i < 30; i++) {
        s.recordReview(w, lang: 'en', correct: i.isEven, mode: ReviewMode.speed, schedule: false);
      }
      s.recordReview(w, lang: 'en', correct: true, mode: ReviewMode.quiz);
      expect(s.reviewsToday(), 1);
      final reviews = [r(ReviewMode.speed, ok: false), r(ReviewMode.quiz, label: 'book')];
      expect(accuracyOf(reviews).total, 1);
      expect(
        wordsPerDay(saved: const [], reviews: reviews, now: DateTime.now()).last.words,
        1,
      );
      expect(statsByLanguage(reviews, ['en']).first.words, 1);
      // Vẫn đếm trong "Theo kiểu ôn".
      expect(countsByMode(reviews)[ReviewMode.speed], 1);
    });

    test('kỷ lục cũ (cách tính không trừ câu sai) không còn được dùng', () {
      expect(SettingKeys.speedBest, isNot('speed_best'));
    });
  });

  group('B6: đọc chữ tiếng Việt', () {
    final dict = Dictionary.fromJsonString(File('assets/data/tu_dien.json').readAsStringSync());

    test('nhận ra chữ Việt; tiếng Pháp / Anh có dấu thì không nhầm', () {
      expect(ocrSourceLangs, contains('vi'));
      expect(looksVietnamese('Cấm hút thuốc trong phòng học'), isTrue);
      expect(looksVietnamese('Café crème à emporter'), isFalse);
      expect(looksVietnamese('Hello world, this is a test'), isFalse);
    });

    test('tra từ điển theo tên Việt, bỏ chữ "cái" đứng đầu', () {
      final hits = dictionaryMatches('Xin đừng ngồi lên ghế, hãy dùng cốc giấy', dict, 'vi');
      final vi = {for (final w in hits) w.vi};
      expect(vi.any((v) => v.toLowerCase().endsWith('ghế')), isTrue, reason: '$vi');
    });

    testWidgets('màn chữ trên ảnh: chữ Việt thì tự chọn nguồn Tiếng Việt, dịch sang Tiếng Anh', (
      t,
    ) async {
      await open(t, const TextResultScreen(text: 'Cấm hút thuốc. Giữ trật tự.'));
      expect(t.widget<DropdownButton<String>>(find.byKey(const Key('ocr-from'))).value, 'vi');
      expect(t.widget<DropdownButton<String>>(find.byKey(const Key('ocr-to'))).value, 'en');
    });

    testWidgets('chữ Anh vẫn mặc định Tiếng Anh → Tiếng Việt', (t) async {
      await open(t, const TextResultScreen(text: 'Keep the door closed'));
      expect(t.widget<DropdownButton<String>>(find.byKey(const Key('ocr-from'))).value, 'en');
      expect(t.widget<DropdownButton<String>>(find.byKey(const Key('ocr-to'))).value, 'vi');
    });
  });

  testWidgets('B5: kết quả nhận diện trên máy có nhãn "Nhận diện trên máy"', (t) async {
    final s = await makeState(onboarded: true);
    await pumpScan(t, s);
    await t.tap(find.byKey(const Key('shutter')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('result-offline')), findsOneWidget);
    expect(find.byKey(const Key('result-cloud')), findsNothing);
  });

  group('C8: mục tiêu không hiện số vượt', () {
    testWidgets('Trang chủ ghi "Đã đạt ✓", vòng ở Ôn tập ghi 10/10', (t) async {
      final s = await makeState(onboarded: true);
      final w = s.dict.find('cup')!;
      for (var i = 0; i < 15; i++) {
        s.recordReview(w, lang: 'en', correct: true, mode: ReviewMode.quiz);
      }
      await pumpApp(t, s);
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(
        find.descendant(of: find.byKey(const Key('home-goal')), matching: find.text('Đã đạt ✓')),
        findsOneWidget,
      );
      await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Ôn tập')));
      await t.pumpAndSettle();
      expect(t.widget<Text>(find.byKey(const Key('daily-goal-text'))).data, '10/10');
      expect(find.textContaining('Đã ôn 15 lượt'), findsOneWidget);
    });
  });
}
