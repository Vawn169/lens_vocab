import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/screens/flashcard_screen.dart';
import 'package:lens_vocab/screens/quiz_screen.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:lens_vocab/widgets/common.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_services.dart';
import 'support/helpers.dart';
import 'support/memory_repository.dart';
import 'support/mock_data.dart';

/// Mở một màn hình riêng (không cần camera, giọng nói).
Future<void> _pumpPage(WidgetTester t, AppState s, Widget page) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    AppScope(
      state: s,
      child: MaterialApp(home: page),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _openTab(WidgetTester t, String label) async {
  await t.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await t.pumpAndSettle();
}

Future<void> _tapVisible(WidgetTester t, Key key) async {
  // Danh sách dựng dần: mục ở xa chưa có thì cuộn xuống tới khi thấy.
  if (find.byKey(key).evaluate().isEmpty) {
    await t.scrollUntilVisible(
      find.byKey(key),
      200,
      scrollable: find.byType(Scrollable).last,
    );
  }
  await t.ensureVisible(find.byKey(key));
  await t.pumpAndSettle();
  await t.tap(find.byKey(key));
  await t.pumpAndSettle();
}

String _quizWord(WidgetTester t) =>
    t.widget<ObjectThumb>(find.byType(ObjectThumb)).word.id;

void main() {
  testWidgets(
    'CN 18 + 20: đố vui hỏi từ trong sổ, ghi reviews, từ sai về hộp 1 và ôn lại được ngay',
    (t) async {
      final s = await makeState(onboarded: true, seed: true);
      await _pumpPage(t, s, const QuizScreen(seed: 3, kind: QuizKind.see));

      String? wrongId;
      for (var i = 0; i < quizLength; i++) {
        expect(find.text('Câu ${i + 1}/$quizLength'), findsOneWidget);
        final id = _quizWord(t);
        expect(
          s.isSaved(wordById(id)),
          isTrue,
          reason: 'sổ có đủ 5 từ nên chỉ hỏi từ trong sổ',
        );
        if (i == 0) {
          wrongId = id;
          final wrongOpt = find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('opt-') &&
                w.key != Key('opt-$id'),
          );
          await t.tap(wrongOpt.first);
        } else {
          await t.tap(find.byKey(Key('opt-$id')));
        }
        await t.pump();
        await t.tap(find.byKey(const Key('quiz-next')));
        await t.pumpAndSettle();
      }
      expect(find.text('4/5'), findsOneWidget);
      expect(s.reviews.length, 5);
      expect(s.reviews.every((r) => r.mode == ReviewMode.quiz), isTrue);
      for (final r in s.reviews) {
        expect(
          s.savedOf(wordById(r.label))!.record.box,
          r.correct ? 2 : 1,
          reason: r.label,
        );
      }
      expect(s.dueWords().map((w) => w.word.id), [
        wrongId,
      ], reason: 'chỉ còn từ sai đến hạn');

      await t.tap(find.byKey(const Key('retry-wrong')));
      await t.pumpAndSettle();
      expect(find.text('Câu 1/1'), findsOneWidget);
      expect(_quizWord(t), wrongId);
      await t.tap(find.byKey(Key('opt-$wrongId')));
      await t.pump();
      await t.tap(find.byKey(const Key('quiz-next')));
      await t.pumpAndSettle();
      expect(find.text('1/1'), findsOneWidget);
      expect(s.savedOf(wordById(wrongId!))!.record.box, 2);
      expect(find.text('Không có từ sai'), findsOneWidget);
    },
  );

  testWidgets('CN 18: đố vui dùng ảnh người dùng đã chụp', (t) async {
    final repo = MemoryRepository();
    repo.words['cup'] = WordRecord(
      label: 'cup',
      createdAt: DateTime(2026, 12, 1),
      imagePath: '/photos/cup.jpg',
    );
    final s = await makeState(onboarded: true, repo: repo);
    await _pumpPage(t, s, const QuizScreen(seed: 1, kind: QuizKind.see));
    var found = false;
    for (var i = 0; i < quizLength; i++) {
      final thumb = t.widget<ObjectThumb>(find.byType(ObjectThumb));
      if (thumb.word.id == 'cup') {
        expect(thumb.imagePath, '/photos/cup.jpg');
        found = true;
      }
      await t.tap(find.byKey(Key('opt-${thumb.word.id}')));
      await t.pump();
      await t.tap(find.byKey(const Key('quiz-next')));
      await t.pumpAndSettle();
    }
    expect(
      found,
      isTrue,
      reason: 'sổ chỉ có 1 từ: vẫn phải hỏi từ đó, còn lại lấy từ điển',
    );
  });

  testWidgets(
    'CN 19: thẻ lật: lật thẻ, "Chưa nhớ" gặp lại cuối lượt, "Nhớ" lên hộp',
    (t) async {
      final s = await makeState(onboarded: true, seed: true);
      await _pumpPage(t, s, const FlashcardScreen());
      expect(find.text('Thẻ 1/5'), findsOneWidget);
      expect(
        find.byKey(const Key('fc-know')),
        findsNothing,
        reason: 'chưa lật thì chưa chấm',
      );

      await t.tap(find.byKey(const Key('fc-card')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('fc-back')), findsOneWidget);
      final first = s.dueWords().first.word;
      expect(find.text(first.vi), findsOneWidget);
      await t.tap(find.byKey(const Key('fc-again')));
      await t.pumpAndSettle();
      expect(
        find.text('Thẻ 2/6'),
        findsOneWidget,
        reason: 'thẻ chưa nhớ được thêm vào cuối',
      );

      for (var i = 0; i < 5; i++) {
        await t.tap(find.byKey(const Key('fc-card')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('fc-know')));
        await t.pumpAndSettle();
      }
      expect(find.text('Xong lượt ôn!'), findsOneWidget);
      expect(find.textContaining('Nhớ ngay 4/5 thẻ'), findsOneWidget);
      expect(s.reviews.length, 6);
      expect(
        s.reviews.every(
          (r) => r.mode == ReviewMode.flashcard && r.lang == s.langs.first,
        ),
        isTrue,
      );
      expect(
        s.savedOf(first)!.record.box,
        1,
        reason: 'lần trả lời đầu là "Chưa nhớ"',
      );
      expect(s.boxCounts(), [1, 4, 0, 0, 0]);
    },
  );

  testWidgets(
    'CN 19: không có từ đến hạn thì báo đã ôn xong, vẫn ôn thêm được cả sổ',
    (t) async {
      final repo = MemoryRepository();
      for (final l in ['cup', 'chair']) {
        repo.words[l] = WordRecord(
          label: l,
          createdAt: DateTime(2026, 12, 1),
          box: 3,
          dueAt: DateTime.now().add(const Duration(days: 2)),
        );
      }
      final s = await makeState(onboarded: true, repo: repo);
      await _pumpPage(t, s, const FlashcardScreen());
      expect(find.text('Hôm nay đã ôn xong'), findsOneWidget);
      await t.tap(find.byKey(const Key('review-all')));
      await t.pumpAndSettle();
      expect(find.text('Thẻ 1/2'), findsOneWidget);

      await _pumpPage(
        t,
        await makeState(onboarded: true),
        const FlashcardScreen(key: Key('empty')),
      );
      expect(find.text('Sổ từ đang trống'), findsOneWidget);
    },
  );

  testWidgets(
    'CN 20 + 21: tab Ôn tập hiện số từ đến hạn, các hộp, chuỗi ngày tính cả lần ôn',
    (t) async {
      final s = await makeState(
        onboarded: true,
        seed: true,
        now: DateTime.now(),
      );
      await pumpApp(t, s);
      await _openTab(t, 'Ôn tập');
      String due() => t.widget<Text>(find.byKey(const Key('due-count'))).data!;
      expect(due(), '5');
      expect(
        find.descendant(
          of: find.byKey(const Key('box-1')),
          matching: find.text('5'),
        ),
        findsOneWidget,
      );

      s.recordReview(
        wordById('apple'),
        lang: 'en',
        correct: true,
        mode: ReviewMode.quiz,
      );
      await t.pumpAndSettle();
      expect(due(), '4');
      expect(
        find.descendant(
          of: find.byKey(const Key('box-2')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('review-streak')),
          matching: find.textContaining('ngày'),
        ),
        findsOneWidget,
      );
      expect(s.streakDays, greaterThanOrEqualTo(1));

      await _tapVisible(t, const Key('open-quiz'));
      expect(find.text('Đố vui'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await _tapVisible(t, const Key('open-flashcards'));
      expect(find.text('Thẻ lật'), findsWidgets);
    },
  );

  testWidgets(
    'CN 22: săn đồ vật: bắt đầu, mở màn chụp, chụp đúng thì được điểm; ảnh thư viện không tính',
    (t) async {
      final s = await makeState(onboarded: true);
      s.setAutoSpeak(false);
      final results = <List<Candidate>>[
        const [Candidate('Table', 0.9)],
      ];
      await pumpApp(
        t,
        s,
        services: fakeServices(labeler: FakeLabeler(results)),
      );
      await _openTab(t, 'Ôn tập');
      await _tapVisible(t, const Key('hunt-start'));
      final targets = s.hunt!.targets;
      expect(targets.length, 5);
      for (final l in targets) {
        expect(find.byKey(Key('hunt-target-$l')), findsOneWidget);
      }

      await _tapVisible(t, const Key('hunt-go'));
      expect(
        find.byKey(const Key('hunt-banner')),
        findsOneWidget,
        reason: 'đã mở màn chụp',
      );
      expect(find.textContaining('Săn đồ vật 0/5'), findsOneWidget);

      results[0] = [Candidate(targets[0], 0.9), const Candidate('Table', 0.5)];
      await t.tap(find.byKey(const Key('pick-gallery')));
      await t.pumpAndSettle();
      expect(
        s.hunt!.found,
        isEmpty,
        reason: 'ảnh chọn từ thư viện không tính điểm',
      );
      await t.tap(find.byTooltip('Đóng'));
      await t.pumpAndSettle();

      await t.tap(find.byKey(const Key('shutter')));
      await t.pumpAndSettle();
      expect(
        find.textContaining(
          'Săn được: ${wordById(targets[0]).vi}! +10 điểm (1/5)',
        ),
        findsOneWidget,
      );
      expect(s.hunt!.found, [targets[0]]);
      expect(s.hunt!.score, 10);
      expect(s.reviews.single.mode, ReviewMode.hunt);
      await t.tap(find.byTooltip('Đóng'));
      await t.pumpAndSettle();
      expect(find.textContaining('Săn đồ vật 1/5'), findsOneWidget);

      await t.tap(find.byKey(const Key('scan-back')));
      await t.pumpAndSettle();
      await _openTab(t, 'Ôn tập');
      expect(
        t.widget<Text>(find.byKey(const Key('hunt-score'))).data,
        '10 điểm',
      );
      await _tapVisible(t, const Key('hunt-end'));
      expect(s.hunt!.active, isFalse);
      expect(find.textContaining('Lượt trước: tìm được 1/5'), findsOneWidget);
      await t.tap(find.byKey(const Key('nav-capture')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('hunt-banner')), findsNothing);
    },
  );

  testWidgets(
    'CN 21: từ chối quyền thông báo → không bật nhắc, hướng dẫn mở Cài đặt; cho phép → hẹn giờ',
    (t) async {
      final reminders = FakeReminders(granted: false);
      final settings = FakeSettings();
      final s = await makeState(onboarded: true);
      await pumpApp(
        t,
        s,
        services: fakeServices(reminders: reminders, settings: settings),
      );
      await _openTab(t, 'Cá nhân');
      expect(reminders.requests, 0, reason: 'không xin quyền khi mở app');

      await t.tap(find.byKey(const Key('reminder-tile')));
      await t.pumpAndSettle();
      await t.tap(find.text('Lưu'));
      await t.pumpAndSettle();
      expect(reminders.requests, 1);
      expect(find.byKey(const Key('notif-denied')), findsOneWidget);
      expect(s.reminder, isNull);
      expect(reminders.scheduled, isNull);
      await t.tap(find.byKey(const Key('open-notif-settings')));
      await t.pumpAndSettle();
      expect(settings.notifOpens, 1);
      expect(find.text('Đang tắt'), findsOneWidget);

      reminders.granted = true;
      await t.tap(find.byKey(const Key('reminder-tile')));
      await t.pumpAndSettle();
      await t.tap(find.text('Lưu'));
      await t.pumpAndSettle();
      expect(reminders.scheduled, const TimeOfDay(hour: 20, minute: 0));
      expect(s.reminder, const TimeOfDay(hour: 20, minute: 0));
      expect(find.text('Sẽ nhắc học lúc 20:00 mỗi ngày'), findsOneWidget);
      // Thanh thông báo có thể che nút tắt khi danh sách Cá nhân dài ra.
      t
          .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
          .hideCurrentSnackBar();
      await t.pumpAndSettle();
      await t.ensureVisible(find.byTooltip('Tắt nhắc học'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Tắt nhắc học'));
      await t.pumpAndSettle();
      expect(reminders.cancels, 1);
      expect(reminders.scheduled, isNull);
      expect(s.reminder, isNull);
    },
  );

  testWidgets('CN 21 + 24: xóa toàn bộ dữ liệu thì hủy luôn lịch nhắc', (
    t,
  ) async {
    final reminders = FakeReminders();
    final s = await makeState(onboarded: true);
    s.setReminder(const TimeOfDay(hour: 7, minute: 30));
    await pumpApp(t, s, services: fakeServices(reminders: reminders));
    await _openTab(t, 'Cá nhân');
    await t.scrollUntilVisible(
      find.byKey(const Key('clear-all')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await t.ensureVisible(find.byKey(const Key('clear-all')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('clear-all')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('confirm-clear-all')));
    await t.pumpAndSettle();
    expect(reminders.cancels, 1);
    expect(s.reminder, isNull);
  });

  testWidgets(
    'CN 11 + 21: luyện nói được ghi vào nhật ký ôn tập (không đổi hộp Leitner)',
    (t) async {
      final s = await makeState(onboarded: true);
      s.setAutoSpeak(false);
      await pumpScan(
        t,
        s,
        services: fakeServices(
          labeler: FakeLabeler([
            const [Candidate('cup', 0.9)],
          ]),
        ),
      );
      await t.tap(find.byKey(const Key('shutter')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('practice-en')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('mic')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('verdict-correct')), findsOneWidget);
      final r = s.reviews.single;
      expect(
        (r.label, r.lang, r.correct, r.mode),
        ('cup', 'en', true, ReviewMode.speak),
      );
    },
  );
}
