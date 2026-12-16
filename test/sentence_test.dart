import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/dictionary.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/data/sentence_drill.dart';
import 'package:lens_vocab/screens/sentence_screen.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_services.dart';
import 'support/helpers.dart';
import 'support/mock_data.dart';

void main() {
  group('Bài tập câu – dữ liệu', () {
    final real = Dictionary.fromJsonString(
      File('assets/data/tu_dien.json').readAsStringSync(),
    );

    test('mọi từ trong từ điển đều làm được bài điền từ', () {
      final bad = [
        for (final w in real.words)
          if (!canCloze(w)) w.id,
      ];
      expect(bad, isEmpty);
    });

    test('chỗ trống thay đúng từ, đáp án đúng nằm trong 4 lựa chọn, không trùng', () {
      final rng = Random(1);
      for (final w in real.words) {
        final q = makeQuestion(w, SentenceKind.cloze, real.words, rng)!;
        expect(q.blanked.contains(blank), isTrue, reason: w.id);
        expect(q.blanked.replaceFirst(blank, q.answer), q.sentence, reason: w.id);
        expect(q.options, contains(q.answer));
        expect(q.options.length, 4, reason: w.id);
        expect(
          q.options.map((o) => o.toLowerCase()).toSet().length,
          4,
          reason: w.id,
        );
      }
    });

    test('số nhiều và tên nhiều chữ', () {
      final fan = real.words.firstWhere((w) => w.id == 'Electric fan');
      final at = findTerm(fan)!;
      expect(fan.example!.substring(at.start, at.end).toLowerCase(), 'fan');
      final q = makeQuestion(fan, SentenceKind.cloze, real.words, Random(2))!;
      expect(q.answer.toLowerCase(), 'fan');
    });

    test('đáp án nhiễu cùng dạng số nhiều với đáp án đúng', () {
      final rng = Random(3);
      for (final w in real.words) {
        final at = findTerm(w)!;
        if (!at.plural) continue;
        final q = makeQuestion(w, SentenceKind.cloze, real.words, rng)!;
        for (final o in q.options) {
          expect(o.toLowerCase().endsWith('s'), isTrue, reason: '${w.id}: $o');
        }
      }
    });

    test('ghép câu: ô chữ ghép lại đúng câu gốc, không quá $maxOrderTokens ô', () {
      var n = 0;
      for (final w in real.words) {
        final q = makeQuestion(w, SentenceKind.order, real.words, Random(4));
        if (q == null) continue;
        n++;
        expect(q.tokens.join(' '), q.sentence.trim().replaceAll(RegExp(r'\s+'), ' '));
        expect(q.tokens.length, lessThanOrEqualTo(maxOrderTokens));
        expect(orderCorrect([...q.tokens], q.tokens), isTrue);
        if (q.tokens.length > 1) {
          expect(orderCorrect(q.tokens.reversed.toList(), q.tokens), isFalse);
        }
      }
      expect(n, greaterThan(0));
    });

    test('lượt bài tập: không lặp từ, đủ số câu', () {
      final qs = makeSession(real.words, real.words, Random(5));
      expect(qs.length, sentenceLength);
      expect(qs.map((q) => q.word.id).toSet().length, qs.length);
      final only = makeSession(
        real.words,
        real.words,
        Random(6),
        kind: SentenceKind.listen,
      );
      expect(only.every((q) => q.kind == SentenceKind.listen), isTrue);
    });
  });

  group('Bài tập câu – màn hình', () {
    testWidgets('tab Ôn tập có mục Bài tập câu', (
      t,
    ) async {
      final s = await makeState(onboarded: true);
      final tts = FakeTts();
      await pumpApp(t, s, services: fakeServices(tts: tts));
      await t.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Ôn tập'),
        ),
      );
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('open-sentence')), 200);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('open-sentence')));
      await t.pumpAndSettle();
      expect(find.byType(SentenceScreen), findsOneWidget);
      expect(find.textContaining('Câu 1/'), findsOneWidget);
    });

    Future<AppState> openKind(WidgetTester t, SentenceKind kind, FakeTts tts) async {
      final s = await makeState(onboarded: true);
      await pumpApp(t, s, services: fakeServices(tts: tts));
      final nav = Navigator.of(t.element(find.byType(NavigationBar)));
      nav.push(
        MaterialPageRoute<void>(
          builder: (_) => SentenceScreen(kind: kind, seed: 7),
        ),
      );
      await t.pumpAndSettle();
      return s;
    }

    String answerOf(WidgetTester t) {
      final blanked = t.widget<Text>(find.byKey(const Key('sentence-text'))).data!;
      for (final w in mockWords) {
        final at = findTerm(w);
        if (at == null || w.example == null) continue;
        if (w.example!.replaceRange(at.start, at.end, blank) == blanked) {
          return w.example!.substring(at.start, at.end);
        }
      }
      fail('không tìm thấy câu: $blanked');
    }

    testWidgets('điền từ: đúng → "Chính xác!", sai → hiện câu đúng; hết lượt có điểm', (
      t,
    ) async {
      final tts = FakeTts();
      final s = await openKind(t, SentenceKind.cloze, tts);
      // Mỗi câu có hình đồ vật làm gợi ý.
      expect(find.byKey(const Key('sentence-photo')), findsOneWidget);
      expect(find.text('Điền từ còn thiếu'), findsOneWidget);
      expect(find.byKey(const Key('sentence-meaning')), findsOneWidget);

      // Câu 1: chọn đúng.
      final ans = answerOf(t);
      await t.tap(find.widgetWithText(InkWell, ans));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('sentence-right')), findsOneWidget);
      expect(tts.spoken.last.$2, 'en', reason: 'đọc lại cả câu');
      expect(s.reviews.single.mode, ReviewMode.sentence);
      expect(s.reviews.single.correct, isTrue);
      await t.tap(find.byKey(const Key('sentence-next')));
      await t.pumpAndSettle();

      // Dữ liệu mẫu chỉ có 1 câu đủ Anh–Việt: hết lượt, có điểm; làm lượt mới rồi chọn sai.
      expect(find.text('Đúng 1/1 câu'), findsOneWidget);
      await t.tap(find.byKey(const Key('sentence-again')));
      await t.pumpAndSettle();
      final ans2 = answerOf(t);
      final opts = [
        for (var i = 0; i < 4; i++)
          if (find.byKey(Key('opt-$i')).evaluate().isNotEmpty) i,
      ];
      expect(opts, isNotEmpty);
      for (final i in opts) {
        final txt = t
            .widget<Text>(
              find.descendant(of: find.byKey(Key('opt-$i')), matching: find.byType(Text)),
            )
            .data;
        if (txt != ans2) {
          await t.tap(find.byKey(Key('opt-$i')));
          break;
        }
      }
      await t.pumpAndSettle();
      expect(find.byKey(const Key('sentence-wrong')), findsOneWidget);
      expect(find.text('Chưa đúng. Câu đúng là:'), findsOneWidget);
      expect(s.reviews.last.correct, isFalse);
    });

    testWidgets('ghép câu: chạm ô chữ theo thứ tự đúng thì đúng; chạm ô đã chọn để bỏ ra', (
      t,
    ) async {
      await openKind(t, SentenceKind.order, FakeTts());
      expect(find.text('Ghép thành câu tiếng Anh đúng'), findsOneWidget);
      final meaning = t.widget<Text>(find.byKey(const Key('sentence-meaning'))).data;
      final w = mockWords.firstWhere((w) => w.exampleVi == meaning);
      final tokens = tokenize(w.example!);
      expect(
        t.widget<FilledButton>(find.byKey(const Key('check-order'))).onPressed,
        isNull,
        reason: 'chưa chọn đủ ô',
      );

      // Chạm 1 ô rồi bỏ ra.
      await t.tap(find.byKey(const Key('tile-0')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('picked-0')), findsOneWidget);
      await t.tap(find.byKey(const Key('picked-0')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('picked-0')), findsNothing);

      // Chạm lần lượt theo câu gốc.
      for (final tok in tokens) {
        final tile = find.byWidgetPredicate(
          (x) =>
              x is ActionChip &&
              (x.key as ValueKey<String>?)?.value.startsWith('tile-') == true &&
              (x.label as Text).data == tok,
        );
        await t.tap(tile.first);
        await t.pumpAndSettle();
      }
      await t.tap(find.byKey(const Key('check-order')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('sentence-right')), findsOneWidget);
    });

    testWidgets('nghe câu: tự đọc cả câu tiếng Anh, chưa hiện nghĩa trước khi trả lời', (
      t,
    ) async {
      final tts = FakeTts();
      await openKind(t, SentenceKind.listen, tts);
      expect(find.text('Nghe câu và chọn từ còn thiếu'), findsOneWidget);
      expect(tts.spoken, isNotEmpty);
      final said = tts.spoken.last;
      expect(said.$2, 'en');
      expect(mockWords.any((w) => w.example == said.$1), isTrue);
      expect(find.byKey(const Key('sentence-meaning')), findsNothing);
      await t.tap(find.byKey(const Key('sentence-speak')));
      await t.pumpAndSettle();
      expect(tts.spoken.length, greaterThanOrEqualTo(2));
    });
  });

  group('Trang chủ và nút Chụp', () {
    testWidgets('mở app vào Trang chủ (chưa bật camera), Chụp mở màn chụp, quay lại về Trang chủ', (
      t,
    ) async {
      final cam = FakeCamera();
      final s = await makeState(onboarded: true);
      await pumpApp(t, s, services: fakeServices(camera: cam));
      expect(find.byKey(const Key('home-capture')), findsOneWidget);
      // Mục "Vừa quét" nằm dưới thẻ thử thách: cuộn xuống mới thấy.
      await t.scrollUntilVisible(find.byKey(const Key('home-empty')), 200);
      expect(find.byKey(const Key('home-empty')), findsOneWidget);
      expect(cam.isReady, isFalse);
      await t.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await t.pumpAndSettle();

      await t.tap(find.byKey(const Key('home-capture')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('shutter')), findsOneWidget);
      expect(cam.isReady, isTrue);

      // Chụp xong, đóng kết quả, quay lại: Trang chủ có ảnh vừa quét.
      await t.tap(find.byKey(const Key('shutter')));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Đóng'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('scan-back')));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('home-recent-0')), 200);
      expect(find.byKey(const Key('home-recent-0')), findsOneWidget);
      expect(cam.isReady, isFalse);
    });

    testWidgets('lối tắt Đọc chữ mở camera riêng cho đọc chữ; Chọn ảnh mở thư viện ngay', (
      t,
    ) async {
      final s = await makeState(onboarded: true);
      await pumpApp(t, s);
      await t.tap(find.byKey(const Key('home-text')));
      await t.pumpAndSettle();
      // Camera riêng cho đọc chữ: khung chữ nhật, không có nút chuyển sang Đồ vật.
      expect(find.byKey(const Key('text-title')), findsOneWidget);
      expect(find.byKey(const Key('text-frame')), findsOneWidget);
      expect(find.byKey(const Key('mode-object')), findsNothing);
      expect(find.byKey(const Key('scan-langs')), findsNothing);
      await t.tap(find.byKey(const Key('scan-back')));
      await t.pumpAndSettle();

      await t.tap(find.byKey(const Key('home-gallery')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('result-vi')), findsOneWidget);
    });

    testWidgets('thanh dưới: 5 nút, Chụp ở giữa; chọn tab vẫn đúng chỗ', (t) async {
      final s = await makeState(onboarded: true);
      await pumpApp(t, s);
      final bar = t.widget<NavigationBar>(find.byType(NavigationBar));
      expect(bar.destinations.length, 5);
      expect(
        (bar.destinations[2] as NavigationDestination).label,
        'Chụp',
      );
      for (final (label, key) in [
        ('Sổ từ', null),
        ('Ôn tập', 'open-cloze'),
        ('Cá nhân', 'open-stats'),
        ('Trang chủ', 'home-capture'),
      ]) {
        await t.tap(
          find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
        );
        await t.pumpAndSettle();
        if (key != null) expect(find.byKey(Key(key)), findsOneWidget, reason: label);
      }
    });

    testWidgets('bài tập câu được ghi vào thống kê kiểu "Bài tập câu"', (t) async {
      final s = await makeState(onboarded: true);
      s.recordReview(
        wordById('cup'),
        lang: 'en',
        correct: true,
        mode: ReviewMode.sentence,
      );
      expect(s.reviews.single.mode, ReviewMode.sentence);
      await pumpApp(t, s);
      await t.tap(
        find.descendant(of: find.byType(NavigationBar), matching: find.text('Cá nhân')),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('open-stats')));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('mode-sentence')), 200);
      expect(
        find.descendant(
          of: find.byKey(const Key('mode-sentence')),
          matching: find.text('1 lần'),
        ),
        findsOneWidget,
      );
    });
  });
}
