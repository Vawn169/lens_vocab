import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/data/stats.dart';
import 'package:lens_vocab/screens/quiz_screen.dart';
import 'package:lens_vocab/screens/word_detail_screen.dart';
import 'package:lens_vocab/services/vision.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:lens_vocab/widgets/common.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_services.dart';
import 'support/helpers.dart';
import 'support/memory_repository.dart';
import 'support/mock_data.dart';

Future<void> _pumpPage(
  WidgetTester t,
  AppState s,
  Widget page, {
  Services? services,
}) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ServicesScope(
      services: services ?? fakeServices(),
      child: AppScope(
        state: s,
        child: MaterialApp(home: page),
      ),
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

bool get _isListen =>
    find.byKey(const Key('quiz-replay')).evaluate().isNotEmpty;

/// Đáp án câu đang hiện: câu nghe thì là từ vừa được đọc, câu nhìn ảnh thì là ảnh lớn.
String _answer(WidgetTester t, FakeTts tts, AppState s) {
  if (_isListen) {
    final (text, lang) = tts.spoken.last;
    return s.dict.words.firstWhere((w) => w.terms[lang]?.text == text).id;
  }
  return t
      .widget<ObjectThumb>(
        find.byWidgetPredicate((w) => w is ObjectThumb && w.size == 170),
      )
      .word
      .id;
}

Future<void> _pick(WidgetTester t, String id) async {
  await t.ensureVisible(find.byKey(Key('opt-$id')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key('opt-$id')));
  await t.pumpAndSettle();
  await t.ensureVisible(find.byKey(const Key('quiz-next')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('quiz-next')));
  await t.pumpAndSettle();
}

QuizKind _selectedKind(WidgetTester t) => t
    .widget<SegmentedButton<QuizKind>>(find.byType(SegmentedButton<QuizKind>))
    .selected
    .single;

void main() {
  testWidgets(
    '8a: Đố vui mặc định "Trộn cả hai"; đúng hết thì tính huy hiệu, mục tiêu; câu nghe ghi kiểu listen',
    (t) async {
      final tts = FakeTts();
      final s = await makeState(onboarded: true, seed: true);
      await _pumpPage(
        t,
        s,
        const QuizScreen(seed: 5),
        services: fakeServices(tts: tts),
      );
      expect(_selectedKind(t), QuizKind.mixed);
      for (final k in QuizKind.values) {
        expect(find.byKey(Key('kind-${k.name}')), findsOneWidget);
      }

      final kinds = <bool>[];
      for (var i = 0; i < quizLength; i++) {
        kinds.add(_isListen);
        await _pick(t, _answer(t, tts, s));
      }
      expect(find.text('5/5'), findsOneWidget);
      expect(kinds, containsAll([true, false]), reason: 'trộn cả hai dạng');
      expect(s.reviews.map((r) => r.mode == ReviewMode.listen).toList(), kinds);
      expect(s.reviews.every((r) => r.correct), isTrue);
      expect(s.perfectQuizzes, 1);
      expect(
        s.badges().firstWhere((b) => b.def.id == 'quiz_perfect').earned,
        isTrue,
      );
      expect(s.reviewsToday(), quizLength, reason: 'mục tiêu tính cả câu nghe');
    },
  );

  testWidgets(
    '8a: dạng "Nghe chọn ảnh": tự đọc, nghe lại, chọn ảnh sai/đúng; làm lại câu sai vẫn là câu nghe',
    (t) async {
      final tts = FakeTts();
      final s = await makeState(onboarded: true, seed: true);
      await _pumpPage(
        t,
        s,
        const QuizScreen(seed: 3),
        services: fakeServices(tts: tts),
      );
      await t.tap(find.byKey(const Key('kind-listen')));
      await t.pumpAndSettle();
      expect(_selectedKind(t), QuizKind.listen);
      expect(_isListen, isTrue);
      final spokenAtStart = tts.spoken.length;
      expect(spokenAtStart, greaterThanOrEqualTo(1), reason: 'tự đọc câu 1');
      await t.tap(find.byKey(const Key('quiz-replay')));
      await t.pumpAndSettle();
      expect(tts.spoken, hasLength(spokenAtStart + 1));
      expect(tts.spoken.last, tts.spoken[spokenAtStart - 1]);

      String? wrong;
      for (var i = 0; i < quizLength; i++) {
        expect(_isListen, isTrue);
        final id = _answer(t, tts, s);
        if (i == 0) {
          wrong = id;
          final other = s.dict.words.firstWhere(
            (w) =>
                w.id != id &&
                find.byKey(Key('opt-${w.id}')).evaluate().isNotEmpty,
          );
          await _pick(t, other.id);
        } else {
          await _pick(t, id);
        }
      }
      expect(find.text('4/5'), findsOneWidget);
      expect(s.reviews.every((r) => r.mode == ReviewMode.listen), isTrue);
      expect(s.reviews.where((r) => !r.correct).single.label, wrong);
      expect(s.perfectQuizzes, 0);

      await t.tap(find.byKey(const Key('retry-wrong')));
      await t.pumpAndSettle();
      expect(_isListen, isTrue);
      expect(find.byType(SegmentedButton<QuizKind>), findsNothing);
      await _pick(t, _answer(t, tts, s));
      expect(find.text('1/1'), findsOneWidget);
    },
  );

  testWidgets('8a: đổi sang "Nhìn ảnh chọn tên" thì không có câu nghe', (
    t,
  ) async {
    final tts = FakeTts();
    final s = await makeState(onboarded: true, seed: true);
    await _pumpPage(
      t,
      s,
      const QuizScreen(seed: 3, kind: QuizKind.listen),
      services: fakeServices(tts: tts),
    );
    await t.tap(find.byKey(const Key('kind-see')));
    await t.pumpAndSettle();
    for (var i = 0; i < quizLength; i++) {
      expect(_isListen, isFalse);
      await _pick(t, _answer(t, tts, s));
    }
    expect(s.reviews.every((r) => r.mode == ReviewMode.quiz), isTrue);
  });

  testWidgets('8a: tab Ôn tập không còn mục Đố nghe riêng', (t) async {
    final s = await makeState(onboarded: true, seed: true);
    await pumpApp(t, s);
    await _openTab(t, 'Ôn tập');
    await t.scrollUntilVisible(
      find.byKey(const Key('open-match')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.byKey(const Key('open-quiz')), findsOneWidget);
    expect(find.byKey(const Key('open-listen')), findsNothing);
    expect(find.text('Đố nghe'), findsNothing);
  });

  test('8a: dữ liệu ôn kiểu listen cũ vẫn được tính vào thống kê, mục tiêu, huy hiệu', () async {
    final now = DateTime(2026, 12, 13, 10);
    final repo = MemoryRepository();
    for (final l in ['en', 'ja', 'fr']) {
      repo.reviews.add(
        ReviewRecord(
          label: 'cup',
          lang: l,
          correct: true,
          mode: ReviewMode.listen,
          createdAt: now.subtract(const Duration(hours: 1)),
        ),
      );
    }
    final s = await makeState(repo: repo, now: now);
    expect(s.reviewsToday(), 3);
    expect(countsByMode(s.reviews)[ReviewMode.listen], 3);
    expect(accuracyOf(s.reviews).correct, 3);
    expect(
      s.badges().firstWhere((b) => b.def.id == 'three_langs').earned,
      isTrue,
    );
  });

  testWidgets(
    '8a: Chi tiết từ không còn "Song song"; "Đọc lần lượt" ở trên danh sách, dòng đang đọc tô sáng, dừng được',
    (t) async {
      final tts = FakeTts();
      final s = await makeState(onboarded: true, seed: true);
      final cup = wordById('cup');
      await _pumpPage(
        t,
        s,
        WordDetailScreen(word: cup),
        services: fakeServices(tts: tts),
      );
      expect(find.byKey(const Key('view-compare')), findsNothing);
      expect(find.byKey(const Key('view-list')), findsNothing);
      expect(find.byKey(const Key('compare-grid')), findsNothing);
      expect(find.text('Song song'), findsNothing);
      // Nút nằm trên dòng ngôn ngữ đầu tiên.
      expect(
        t.getTopLeft(find.byKey(const Key('read-all'))).dy,
        lessThan(t.getTopLeft(find.byKey(const Key('lang-row-en'))).dy),
      );

      bool selected(String code) =>
          t.widget<ListTile>(find.byKey(Key('lang-row-$code'))).selected;

      await t.ensureVisible(find.byKey(const Key('read-all')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('read-all')));
      await t.pump();
      expect(find.byKey(const Key('read-stop')), findsOneWidget);
      expect(selected('en'), isTrue);
      expect(selected('ja'), isFalse);
      // Mỗi ngôn ngữ đọc 0,5 giây + nghỉ 0,4 giây.
      await t.pump(const Duration(milliseconds: 950));
      expect(tts.spoken.map((e) => e.$2), ['en', 'ja']);
      expect(selected('en'), isFalse);
      expect(selected('ja'), isTrue);

      await t.tap(find.byKey(const Key('read-stop')));
      await t.pump();
      expect(tts.stops, greaterThanOrEqualTo(1));
      expect(selected('ja'), isFalse);
      await t.pump(const Duration(seconds: 5));
      expect(tts.spoken, hasLength(2), reason: 'đã dừng thì không đọc tiếp');
      expect(find.byKey(const Key('read-all')), findsOneWidget);

      // Đọc hết một lượt.
      tts.spoken.clear();
      await t.tap(find.byKey(const Key('read-all')));
      await t.pump();
      await t.pump(const Duration(seconds: 10));
      await t.pumpAndSettle();
      expect(tts.spoken.map((e) => e.$2).toList(), [
        for (final l in ['en', 'ja', 'ko', 'zh', 'fr', 'de', 'es'])
          if (cup.terms.containsKey(l)) l,
      ]);
      expect(find.byKey(const Key('read-all')), findsOneWidget);
    },
  );
}
