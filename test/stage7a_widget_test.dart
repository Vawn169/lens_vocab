import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/screens/quiz_screen.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:lens_vocab/widgets/common.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_services.dart';
import 'support/helpers.dart';
import 'support/mock_data.dart';

Future<void> _openTab(WidgetTester t, String label) async {
  await t.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await t.pumpAndSettle();
}

Future<void> _scrollTo(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).last);
  await t.pumpAndSettle();
}

/// Cho thông báo thành tích (dải trên cùng) tự ẩn.
Future<void> _waitToast(WidgetTester t) async {
  await t.pump(const Duration(seconds: 5));
  await t.pumpAndSettle();
}

String _text(WidgetTester t, String key) =>
    t.widget<Text>(find.byKey(Key(key))).data!;

void main() {
  testWidgets(
    'CN 25: thẻ Từ của ngày ở tab Ôn tập: tên Việt + ngôn ngữ học, nghe phát âm, lưu vào sổ',
    (t) async {
      final tts = FakeTts();
      final s = await makeState(onboarded: true, seed: true);
      await pumpApp(t, s, services: fakeServices(tts: tts));
      await _openTab(t, 'Ôn tập');

      final w = s.wordOfDay()!;
      expect(s.isSaved(w), isFalse);
      expect(find.byKey(const Key('wotd')), findsOneWidget);
      expect(_text(t, 'wotd-vi'), w.vi);
      expect(_text(t, 'wotd-term'), contains(w.nameIn(s.langs.first)));

      await t.tap(find.byKey(const Key('wotd-speak')));
      await t.pumpAndSettle();
      expect(tts.spoken.last, (w.nameIn(s.langs.first), s.langs.first));

      await t.tap(find.byKey(const Key('wotd-save')));
      await t.pumpAndSettle();
      expect(s.isSaved(w), isTrue);
      expect(find.byKey(const Key('wotd-saved')), findsOneWidget);
      expect(_text(t, 'wotd-vi'), w.vi, reason: 'vẫn giữ từ đó trong ngày');
    },
  );

  testWidgets(
    'CN 29: vòng mục tiêu x / mục tiêu, đổi mục tiêu, đạt thì chúc mừng',
    (t) async {
      final s = await makeState(onboarded: true, seed: true);
      await pumpApp(t, s);
      await _openTab(t, 'Ôn tập');
      expect(_text(t, 'daily-goal-text'), '0/10');
      expect(find.byKey(const Key('goal-reached')), findsNothing);

      expect(find.byKey(const Key('daily-goal-ring')), findsOneWidget);
      await t.tap(find.byKey(const Key('daily-goal-card')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('goal-5')));
      await t.pumpAndSettle();
      expect(s.dailyGoal, 5);
      expect(_text(t, 'daily-goal-text'), '0/5');

      for (var i = 0; i < 4; i++) {
        s.recordReview(
          wordById('apple'),
          lang: 'en',
          correct: true,
          mode: ReviewMode.flashcard,
        );
      }
      await t.pumpAndSettle();
      expect(_text(t, 'daily-goal-text'), '4/5');
      expect(find.byKey(const Key('goal-reached')), findsNothing);

      s.recordReview(
        wordById('apple'),
        lang: 'en',
        correct: true,
        mode: ReviewMode.quiz,
      );
      await t.pumpAndSettle();
      expect(_text(t, 'daily-goal-text'), '5/5');
      expect(find.byKey(const Key('goal-reached')), findsOneWidget);
      expect(find.text('Đạt mục tiêu hôm nay: 5 lượt ôn!'), findsOneWidget);
      await _waitToast(t);
      expect(find.byKey(const Key('achievement-toast')), findsNothing);

      // Ôn thêm không chúc mừng lại.
      s.recordReview(
        wordById('apple'),
        lang: 'en',
        correct: true,
        mode: ReviewMode.quiz,
      );
      await t.pumpAndSettle();
      expect(find.text('Đạt mục tiêu hôm nay: 5 lượt ôn!'), findsNothing);

      // Đổi mục tiêu ở màn Cá nhân.
      await _openTab(t, 'Cá nhân');
      await t.tap(find.byKey(const Key('daily-goal')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('goal-20')));
      await t.pumpAndSettle();
      expect(s.dailyGoal, 20);
      expect(find.text('20 lượt ôn'), findsOneWidget);
    },
  );

  testWidgets(
    'CN 26: sao yêu thích trên thẻ và trong Chi tiết từ; lọc Yêu thích kết hợp lọc khác',
    (t) async {
      final s = await makeState(onboarded: true, seed: true);
      await pumpApp(t, s);
      await _openTab(t, 'Sổ từ');

      await _scrollTo(t, find.byKey(const Key('star-apple')));
      await t.tap(find.byKey(const Key('star-apple')));
      await t.pumpAndSettle();
      expect(s.savedOf(wordById('apple'))!.favorite, isTrue);
      await t.scrollUntilVisible(
        find.byKey(const Key('word-laptop')),
        -200,
        scrollable: find.byType(Scrollable).last,
      );
      await t.pumpAndSettle();

      await t.tap(find.byKey(const Key('word-laptop')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('favorite')));
      await t.pumpAndSettle();
      expect(s.savedOf(wordById('laptop'))!.favorite, isTrue);
      await t.pageBack();
      await t.pumpAndSettle();

      await t.tap(find.byKey(const Key('filter-favorite')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('word-apple')), findsOneWidget);
      expect(find.byKey(const Key('word-laptop')), findsOneWidget);
      expect(find.byKey(const Key('word-chair')), findsNothing);

      // apple đã thuộc, laptop chưa thuộc.
      await t.tap(find.text('Chưa thuộc'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('word-apple')), findsNothing);
      expect(find.byKey(const Key('word-laptop')), findsOneWidget);

      await t.tap(find.byKey(const Key('star-laptop')));
      await t.pumpAndSettle();
      expect(s.savedOf(wordById('laptop'))!.favorite, isFalse);
      expect(find.byKey(const Key('word-laptop')), findsNothing);
    },
  );

  testWidgets(
    'CN 27: viết ghi chú trong Chi tiết từ; tìm trong Sổ từ theo ghi chú',
    (t) async {
      final s = await makeState(onboarded: true, seed: true);
      await pumpApp(t, s);
      await _openTab(t, 'Sổ từ');
      await t.tap(find.byKey(const Key('word-chair')));
      await t.pumpAndSettle();

      await _scrollTo(t, find.byKey(const Key('note-card')));
      expect(_text(t, 'note-text'), startsWith('Chưa có'));
      await t.tap(find.byKey(const Key('note-card')));
      await t.pumpAndSettle();
      await t.enterText(
        find.byKey(const Key('note-field')),
        'Ghế gỗ ở phòng khách',
      );
      await t.tap(find.byKey(const Key('note-save')));
      await t.pumpAndSettle();
      expect(s.savedOf(wordById('chair'))!.note, 'Ghế gỗ ở phòng khách');
      expect(_text(t, 'note-text'), 'Ghế gỗ ở phòng khách');

      // Hủy thì giữ nguyên.
      await t.tap(find.byKey(const Key('note-card')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('note-field')), 'khác');
      await t.tap(find.text('Hủy'));
      await t.pumpAndSettle();
      expect(s.savedOf(wordById('chair'))!.note, 'Ghế gỗ ở phòng khách');

      await t.pageBack();
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'phòng khách');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('word-chair')), findsOneWidget);
      expect(find.byKey(const Key('word-apple')), findsNothing);
    },
  );

  testWidgets(
    'CN 28: màn Huy hiệu mở từ Cá nhân, có tiến độ; đạt huy hiệu mới thì báo trong app',
    (t) async {
      final s = await makeState(onboarded: true);
      await pumpApp(t, s);
      await _openTab(t, 'Cá nhân');
      await t.tap(find.byKey(const Key('open-badges')));
      await t.pumpAndSettle();
      expect(
        _text(t, 'badges-earned'),
        'Đã đạt 0/${s.badges().length} huy hiệu',
      );
      expect(_text(t, 'badge-progress-words_10'), '0/10');

      s.save(wordById('cup'));
      await t.pumpAndSettle();
      expect(find.text('Huy hiệu mới: Từ đầu tiên'), findsOneWidget);
      expect(
        _text(t, 'badges-earned'),
        'Đã đạt 1/${s.badges().length} huy hiệu',
      );
      expect(_text(t, 'badge-progress-words_10'), '1/10');

      // Thông báo không chặn thao tác bên dưới.
      await t.tap(find.byTooltip('Back'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('open-badges')), findsOneWidget);
      await _waitToast(t);
      expect(find.byKey(const Key('achievement-toast')), findsNothing);
    },
  );

  testWidgets('CN 28: đố vui đủ câu, đúng hết thì được tính', (t) async {
    final s = await makeState(onboarded: true, seed: true);
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      AppScope(
        state: s,
        child: const MaterialApp(home: QuizScreen(seed: 1, kind: QuizKind.see)),
      ),
    );
    await t.pumpAndSettle();
    for (var i = 0; i < quizLength; i++) {
      final answer = t
          .widget<ObjectThumb>(
            find.byWidgetPredicate((w) => w is ObjectThumb && w.size == 170),
          )
          .word;
      await t.tap(find.byKey(Key('opt-${answer.id}')));
      await t.pump();
      await t.tap(find.byKey(const Key('quiz-next')));
      await t.pumpAndSettle();
    }
    expect(s.perfectQuizzes, 1);
    expect(
      s.badges().firstWhere((b) => b.def.id == 'quiz_perfect').earned,
      isTrue,
    );
  });

  testWidgets(
    'CN 34: trang Quyền riêng tư thay cho "sắp có", nêu đủ quyền và cách xóa dữ liệu',
    (t) async {
      final s = await makeState(onboarded: true);
      await pumpApp(t, s);
      await _openTab(t, 'Cá nhân');
      await _scrollTo(t, find.byKey(const Key('open-privacy')));
      await t.tap(find.byKey(const Key('open-privacy')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('privacy')), findsOneWidget);
      // Theo thứ tự trên trang.
      for (final s in [
        'Camera',
        'Micro (ghi âm)',
        'Android 13 trở lên',
        'RECEIVE_BOOT_COMPLETED',
        'INTERNET, ACCESS_NETWORK_STATE',
        'WAKE_LOCK',
        'lens_vocab.db',
        'File sao lưu (.lvbak)',
        'không được Android tự sao lưu',
        'Tải gói dịch',
        'Nhận giọng nói trực tuyến',
        'Xóa toàn bộ dữ liệu',
      ]) {
        await _scrollTo(t, find.textContaining(s));
        expect(find.textContaining(s), findsOneWidget, reason: s);
      }
    },
  );

  testWidgets('CN 25 + 21: bật nhắc học thì thông báo kèm từ của ngày', (
    t,
  ) async {
    final reminders = FakeReminders();
    final s = await makeState(onboarded: true);
    await pumpApp(t, s, services: fakeServices(reminders: reminders));
    await _openTab(t, 'Cá nhân');
    await _scrollTo(t, find.byKey(const Key('reminder-tile')));
    await t.tap(find.byKey(const Key('reminder-tile')));
    await t.pumpAndSettle();
    await t.tap(find.text('Lưu'));
    await t.pumpAndSettle();
    expect(reminders.scheduled, const TimeOfDay(hour: 20, minute: 0));
    expect(reminders.bodies, hasLength(14));
    expect(reminders.bodies, everyElement(startsWith('Từ của ngày:')));
  });
}
