import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/language.dart';
import 'package:lens_vocab/screens/quiz_screen.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:material_ui/material_ui.dart';

import 'support/helpers.dart';
import 'support/mock_data.dart';

const _pump = pumpApp;

void main() {
  test('mỗi từ mẫu có đủ tên cho mọi ngôn ngữ', () {
    for (final w in mockWords) {
      for (final l in languages) {
        expect(w.terms[l.code], isNotNull, reason: '${w.id} thiếu ${l.code}');
      }
    }
  });

  test('chọn ngôn ngữ: không bỏ được ngôn ngữ cuối cùng', () async {
    final s = await makeState();
    s.toggleLang('ja');
    s.toggleLang('ko');
    expect(s.langs, ['en']);
    s.toggleLang('en');
    expect(s.langs, ['en']);
    s.toggleLang('fr');
    expect(s.langs, ['en', 'fr']);
  });

  testWidgets('lần đầu: giới thiệu → chọn ngôn ngữ → vào Trang chủ, bấm Chụp mới mở camera', (t) async {
    await _pump(t, await makeState());
    expect(find.text('Chụp đồ vật'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await t.tap(find.byKey(const Key('onboarding-next')));
      await t.pumpAndSettle();
    }
    expect(find.text('Bạn muốn học những ngôn ngữ nào?'), findsOneWidget);
    await t.tap(find.byKey(const Key('lang-fr')));
    await t.pump();
    expect(find.text('Đã chọn 4 · chọn ít nhất 1'), findsOneWidget);
    await t.tap(find.byKey(const Key('lang-continue')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home-capture')), findsOneWidget);
    expect(find.byKey(const Key('shutter')), findsNothing);
    await t.tap(find.byKey(const Key('nav-capture')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('shutter')), findsOneWidget);
    expect(find.text('FR'), findsOneWidget);
  });

  testWidgets('chụp → kết quả nhiều thứ tiếng → lưu vào sổ', (t) async {
    final s = await makeState(onboarded: true);
    await _pump(t, s);
    await t.tap(find.byKey(const Key('nav-capture')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('shutter')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('result-vi')), findsOneWidget);
    expect(find.text('Cái cốc'), findsOneWidget);
    expect(find.text('Độ chính xác 94%'), findsOneWidget);
    expect(find.text('cup'), findsOneWidget);
    expect(find.text('カップ'), findsOneWidget);
    expect(find.text('컵'), findsOneWidget);
    expect(s.isSaved(wordById('cup')), isFalse);
    await t.tap(find.byKey(const Key('save-word')));
    await t.pump();
    expect(s.isSaved(wordById('cup')), isTrue);
    expect(find.text('Đã lưu "Cái cốc" vào sổ từ'), findsOneWidget);
  });

  testWidgets('sổ từ: lọc, mở chi tiết, đánh dấu đã thuộc', (t) async {
    final s = await makeState(onboarded: true, seed: true);
    await _pump(t, s);
    await t.tap(find.text('Sổ từ'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('word-laptop')), findsOneWidget);
    await t.tap(find.text('Đã thuộc').first);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('word-laptop')), findsNothing);
    expect(find.byKey(const Key('word-apple')), findsOneWidget);
    await t.tap(find.text('Tất cả'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('word-laptop')));
    await t.pumpAndSettle();
    expect(find.text('ノートパソコン'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('Đã thuộc từ này'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await t.tap(find.text('Đã thuộc từ này'));
    await t.pump();
    expect(s.savedOf(wordById('laptop'))!.learned, isTrue);
  });

  testWidgets('ôn tập: trả lời đủ câu thì ra điểm', (t) async {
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
      expect(find.text('Câu ${i + 1}/$quizLength'), findsOneWidget);
      await t.tap(
        find
            .byWidgetPredicate(
              (w) =>
                  w.key is ValueKey<String> &&
                  (w.key! as ValueKey<String>).value.startsWith('opt-'),
            )
            .first,
      );
      await t.pump();
      await t.tap(find.byKey(const Key('quiz-next')));
      await t.pumpAndSettle();
    }
    expect(find.byKey(const Key('quiz-score')), findsOneWidget);
  });

  testWidgets('cá nhân: bật chế độ tối', (t) async {
    final s = await makeState(onboarded: true);
    await _pump(t, s);
    await t.tap(find.text('Cá nhân'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('Chế độ tối'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Chế độ tối'));
    await t.pumpAndSettle();
    expect(s.darkMode, isTrue);
  });
}
