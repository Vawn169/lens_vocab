import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/text_frame.dart';
import 'package:lens_vocab/screens/quiz_screen.dart';
import 'package:lens_vocab/screens/sentence_screen.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_services.dart';
import 'support/helpers.dart';

void main() {
  group('Khung đọc chữ', () {
    test('ảnh cùng tỉ lệ màn hình: khung giữa màn → phần giữa ảnh', () {
      final r = textCropRect(
        const Size(400, 800),
        const Rect.fromLTWH(20, 310, 360, 180),
        const Size(1000, 2000),
        margin: 0,
      )!;
      expect(r.left, closeTo(0.05, 1e-9));
      expect(r.right, closeTo(0.95, 1e-9));
      expect(r.top, closeTo(310 / 800, 1e-9));
      expect(r.bottom, closeTo(490 / 800, 1e-9));
    });

    test('ảnh rộng hơn màn (bị cắt hai bên khi xem trước) vẫn tính đúng', () {
      // Ảnh 3:4, màn 1:2 → ảnh phóng theo chiều cao, hai bên bị che.
      final r = textCropRect(
        const Size(400, 800),
        const Rect.fromLTWH(0, 300, 400, 200),
        const Size(600, 800),
        margin: 0,
      )!;
      // Ảnh hiện rộng 600, lệch trái 100 → khung 0..400 ứng với 100..500 / 600.
      expect(r.left, closeTo(100 / 600, 1e-9));
      expect(r.right, closeTo(500 / 600, 1e-9));
      expect(r.top, closeTo(300 / 800, 1e-9));
    });

    test('nới thêm lề nhưng không ra ngoài ảnh', () {
      final r = textCropRect(
        const Size(400, 800),
        const Rect.fromLTWH(0, 0, 400, 800),
        const Size(400, 800),
      )!;
      expect(r, const Rect.fromLTRB(0, 0, 1, 1));
      expect(
        textCropRect(Size.zero, Rect.zero, const Size(1, 1)),
        isNull,
      );
    });

    test('bỏ dòng rác không có chữ cái hoặc chỉ 1 ký tự', () {
      expect(
        cleanReadText('FRESH MILK\n=\n12345\nx\n  Keep cool  \n—'),
        'FRESH MILK\nKeep cool',
      );
    });

    testWidgets('chụp ở chế độ đọc chữ: chỉ đọc phần ảnh trong khung', (t) async {
      final images = FakeImageTools(imageSize: const Size(1080, 2400));
      final reader = FakeTextReader('FRESH MILK\n=\nKeep cool');
      await pumpApp(
        t,
        await makeState(onboarded: true),
        services: fakeServices(images: images, text: reader),
      );
      await t.tap(find.byKey(const Key('home-text')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('shutter')));
      await t.pumpAndSettle();

      expect(images.crops, hasLength(1));
      final r = images.crops.single;
      expect(r.width, lessThan(1), reason: 'không đọc cả ảnh');
      expect(r.height, lessThan(0.3), reason: 'khung dẹt cho dòng chữ');
      expect(reader.paths.single, images.cropPaths.single);
      expect(find.text('FRESH MILK\nKeep cool'), findsOneWidget);
    });

    testWidgets('ảnh thư viện: đọc cả ảnh (không có khung)', (t) async {
      final images = FakeImageTools();
      final reader = FakeTextReader('Book');
      await pumpApp(
        t,
        await makeState(onboarded: true),
        services: fakeServices(images: images, text: reader),
      );
      await t.tap(find.byKey(const Key('home-text')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('pick-gallery')));
      await t.pumpAndSettle();
      expect(images.crops, isEmpty);
      expect(reader.paths, hasLength(1));
    });

    testWidgets('không cắt được khung thì đọc cả ảnh', (t) async {
      final images = FakeImageTools()..cropOk = false;
      final reader = FakeTextReader('Book');
      await pumpApp(
        t,
        await makeState(onboarded: true),
        services: fakeServices(images: images, text: reader),
      );
      await t.tap(find.byKey(const Key('home-text')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('shutter')));
      await t.pumpAndSettle();
      expect(images.crops, hasLength(1));
      expect(reader.paths.single, isNot(images.cropPaths.single));
    });
  });

  group('Đố vui theo từng ngôn ngữ', () {
    Future<AppState> pumpQuiz(WidgetTester t, QuizKind kind) async {
      final s = await makeState(onboarded: true);
      s.toggleLang('ja');
      if (!s.langs.contains('ja')) s.toggleLang('ja');
      await pumpApp(t, s);
      Navigator.of(t.element(find.byType(NavigationBar))).push(
        MaterialPageRoute<void>(builder: (_) => QuizScreen(seed: 2, kind: kind)),
      );
      await t.pumpAndSettle();
      return s;
    }

    Future<void> answerAll(WidgetTester t) async {
      for (var i = 0; i < quizLength; i++) {
        await t.tap(find.byWidgetPredicate(
          (w) => w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('opt-'),
        ).first);
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('quiz-next')));
        await t.pumpAndSettle();
      }
    }

    testWidgets('cả lượt chỉ hỏi một ngôn ngữ; chọn ngôn ngữ khác thì làm lượt mới', (
      t,
    ) async {
      final s = await pumpQuiz(t, QuizKind.see);
      expect(s.langs.length, greaterThan(1));
      final first = s.langs.first;
      expect(
        t.widget<ChoiceChip>(find.byKey(Key('quiz-lang-$first'))).selected,
        isTrue,
      );
      await t.tap(find.byKey(const Key('quiz-lang-ja')));
      await t.pumpAndSettle();
      await answerAll(t);
      expect(s.reviews, hasLength(quizLength));
      expect(s.reviews.map((r) => r.lang).toSet(), {'ja'});
    });

    testWidgets('nghe chọn ảnh: đáp án chỉ dùng hình minh họa, không trộn ảnh tự chụp', (
      t,
    ) async {
      final s = await pumpQuiz(t, QuizKind.listen);
      expect(find.byType(Image), findsNothing);
      await answerAll(t);
      expect(s.reviews.map((r) => r.lang).toSet(), {s.langs.first});
    });
  });

  group('Tab Ôn tập có mục bài tập theo câu', () {
    testWidgets('3 nút Điền từ / Nghe câu / Ghép câu mở đúng dạng', (t) async {
      await pumpApp(t, await makeState(onboarded: true));
      await t.tap(
        find.descendant(of: find.byType(NavigationBar), matching: find.text('Ôn tập')),
      );
      await t.pumpAndSettle();
      expect(find.text('BÀI TẬP THEO CÂU'), findsOneWidget);
      for (final (key, title) in [
        ('open-cloze', 'Điền từ còn thiếu'),
        ('open-order', 'Ghép thành câu tiếng Anh đúng'),
      ]) {
        await t.scrollUntilVisible(find.byKey(Key(key)), 200);
        await t.pumpAndSettle();
        await t.tap(find.byKey(Key(key)));
        await t.pumpAndSettle();
        expect(find.byType(SentenceScreen), findsOneWidget);
        expect(find.text(title), findsOneWidget, reason: key);
        await t.pageBack();
        await t.pumpAndSettle();
      }
    });
  });
}
