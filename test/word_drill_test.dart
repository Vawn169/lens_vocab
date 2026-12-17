import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/dictionary.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/data/word.dart';
import 'package:lens_vocab/data/word_drill.dart';
import 'package:lens_vocab/screens/album_screen.dart';
import 'package:lens_vocab/screens/speed_screen.dart';
import 'package:lens_vocab/screens/spell_screen.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:lens_vocab/widgets/common.dart';
import 'package:material_ui/material_ui.dart';

import 'support/helpers.dart';
import 'support/mock_data.dart';

void main() {
  group('Logic bài tập theo từ (từ điển thật)', () {
    final dict = Dictionary.fromJsonString(File('assets/data/tu_dien.json').readAsStringSync());

    test('đa số từ trong từ điển dùng được cho gõ từ / xếp chữ', () {
      final ok = dict.words.where(canSpell).toList();
      expect(ok.length, greaterThan(200));
      for (final w in ok) {
        expect(RegExp(r'^[A-Za-z \-]+$').hasMatch(spellAnswer(w)), isTrue, reason: w.id);
      }
    });

    test('so đáp án gõ tay: không phân biệt hoa thường, khoảng trắng thừa, gạch nối', () {
      final fan = dict.find('Electric fan')!;
      expect(answerMatches('  Electric   FAN ', fan), isTrue);
      expect(answerMatches('electric-fan', fan), isTrue);
      expect(answerMatches('electric fa', fan), isFalse);
      expect(spellHint('electric fan', 1), startsWith('e _ _'));
      expect(spellHint('cup', 2), 'c u _');
      expect(letterCount('electric fan'), 11);
    });

    test('xếp chữ: xáo khác thứ tự gốc, đủ chữ cái; ghép lại có dấu cách đúng chỗ', () {
      final rng = Random(3);
      for (final w in dict.words.where(canSpell)) {
        final a = spellAnswer(w).toLowerCase();
        final tiles = scrambleLetters(a, rng);
        final letters = a.replaceAll(RegExp(r'[ \-]'), '').split('');
        expect([...tiles]..sort(), [...letters]..sort(), reason: w.id);
        if (letters.toSet().length > 1) expect(tiles.join(), isNot(letters.join()), reason: w.id);
        expect(fillGaps(a, letters), a);
      }
    });

    test('thẻ Đúng/Sai: khoảng một nửa đúng; thẻ sai hiện tên của đồ vật khác', () {
      final rng = Random(1);
      final pool = dict.words.where((w) => w.translated).toList();
      var trues = 0;
      for (var i = 0; i < 400; i++) {
        final w = pool[rng.nextInt(pool.length)];
        final c = makeSpeedCard(w, pool, 'ja', rng);
        if (c.isTrue) {
          trues++;
          expect(c.shown, w.nameIn('ja'));
        } else {
          expect(c.shown, isNot(w.nameIn('ja')));
        }
      }
      expect(trues, inInclusiveRange(150, 250));
    });

    test('album: mọi đồ vật thuộc đúng một chủ đề; đếm đã sưu tập đúng; có rồi đứng trước', () {
      final topics = albumTopics(dict, {'Cup', 'Spoon', 'Cat'});
      expect(topics.fold<int>(0, (a, t) => a + t.total), dict.words.length);
      expect(topics.fold<int>(0, (a, t) => a + t.have), 3);
      final kitchen = topics.firstWhere((t) => t.code == 'kitchen');
      expect(kitchen.name, 'Nhà bếp');
      expect(kitchen.have, 2);
      expect(kitchen.words.take(2).map((w) => w.id).toSet(), {'Cup', 'Spoon'});
      expect(topics.first.have, greaterThanOrEqualTo(topics.last.have));
    });
  });

  Word currentSpellWord(WidgetTester t) {
    final vi = t.widget<Text>(find.byKey(const Key('spell-vi'))).data!;
    return mockWords.firstWhere((w) => w.vi == vi);
  }

  Future<AppState> open(WidgetTester t, Widget page, {bool seed = false}) async {
    final s = await makeState(onboarded: true, seed: seed);
    await pumpApp(t, s);
    Navigator.of(t.element(find.byType(NavigationBar))).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );
    await t.pumpAndSettle();
    return s;
  }

  testWidgets('A1 gõ từ: có ảnh + nghĩa; gõ đúng → Chính xác; gõ sai → hiện từ đúng; gợi ý thêm chữ', (
    t,
  ) async {
    final s = await open(t, const SpellScreen(kind: SpellKind.typing, seed: 2));
    expect(find.byKey(const Key('spell-photo')), findsOneWidget);
    expect(find.textContaining('Gõ từ 1/8'), findsOneWidget);

    var w = currentSpellWord(t);
    final a = spellAnswer(w);
    expect(t.widget<Text>(find.byKey(const Key('spell-hint'))).data, spellHint(a, 1));
    await t.tap(find.byKey(const Key('spell-more-hint')));
    await t.pump();
    expect(t.widget<Text>(find.byKey(const Key('spell-hint'))).data, spellHint(a, 2));

    await t.enterText(find.byKey(const Key('spell-input')), a.toUpperCase());
    await t.pump();
    await t.tap(find.byKey(const Key('spell-check')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('spell-right')), findsOneWidget);
    await t.tap(find.byKey(const Key('spell-next')));
    await t.pumpAndSettle();

    w = currentSpellWord(t);
    await t.enterText(find.byKey(const Key('spell-input')), 'zzz');
    await t.pump();
    await t.tap(find.byKey(const Key('spell-check')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('spell-wrong')), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const Key('spell-answer'))).data, spellAnswer(w));

    final modes = s.reviews.map((r) => r.mode).toSet();
    expect(modes, {ReviewMode.typing});
    expect(s.reviews.map((r) => r.correct), [true, false]);
  });

  testWidgets('A2 xếp chữ: chạm đúng thứ tự thì đúng; xóa chữ cuối; chạm sai thứ tự thì sai', (
    t,
  ) async {
    final s = await open(t, const SpellScreen(kind: SpellKind.scramble, seed: 4));
    String tile(int i) => t
        .widget<Text>(find.descendant(of: find.byKey(Key('letter-$i')), matching: find.byType(Text)))
        .data!;
    int letters() => find.byType(InkWell).evaluate().where((e) {
      final k = e.widget.key;
      return k is ValueKey<String> && k.value.startsWith('letter-');
    }).length;

    Future<void> tapInOrder(String answer, {bool reverse = false}) async {
      final used = <int>{};
      final chars = answer.replaceAll(' ', '').split('');
      for (final ch in reverse ? chars.reversed : chars) {
        final i = List.generate(letters(), (i) => i).firstWhere((i) => !used.contains(i) && tile(i) == ch);
        used.add(i);
        await t.tap(find.byKey(Key('letter-$i')));
        await t.pump();
      }
    }

    var w = currentSpellWord(t);
    expect(letters(), letterCount(spellAnswer(w)));
    // Chạm 1 chữ rồi xóa đi.
    await t.tap(find.byKey(const Key('letter-0')));
    await t.pump();
    expect(find.byKey(const Key('spell-undo')), findsOneWidget);
    await t.tap(find.byKey(const Key('spell-undo')));
    await t.pump();
    expect(find.byKey(const Key('spell-undo')), findsNothing);

    await tapInOrder(spellAnswer(w));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('spell-right')), findsOneWidget);
    await t.tap(find.byKey(const Key('spell-next')));
    await t.pumpAndSettle();

    w = currentSpellWord(t);
    await tapInOrder(spellAnswer(w), reverse: true);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('spell-wrong')), findsOneWidget);
    expect(s.reviews.map((r) => (r.mode, r.correct)), [
      (ReviewMode.scramble, true),
      (ReviewMode.scramble, false),
    ]);
  });

  testWidgets('A3 Đúng/Sai: đếm giờ, trả lời đúng được điểm, hết giờ lưu kỷ lục', (t) async {
    final s = await open(t, const SpeedScreen(seed: 5, round: Duration(seconds: 5)));
    expect(find.byKey(const Key('speed-best')), findsNothing);
    // Có nhiều ngôn ngữ học thì chọn được ngôn ngữ.
    await t.tap(find.byKey(const Key('speed-lang-ja')));
    await t.pump();
    await t.tap(find.byKey(const Key('speed-start')));
    await t.pump();
    expect(find.text('5 giây'), findsOneWidget);

    Future<void> answer({required bool right}) async {
      final w = t.widget<ObjectThumb>(find.byKey(const Key('speed-photo'))).word;
      final shown = t.widget<Text>(find.byKey(const Key('speed-name'))).data!;
      final isTrue = shown == w.nameIn('ja');
      await t.tap(find.byKey(Key((isTrue == right) ? 'speed-true' : 'speed-false')));
      await t.pump();
      // Sai thì nút bị khóa một lúc, chờ hết khóa rồi mới trả lời tiếp.
      await t.pump(right ? const Duration(milliseconds: 250) : const Duration(milliseconds: 800));
    }

    await answer(right: true);
    await answer(right: true);
    await answer(right: false);
    await answer(right: true);
    // Điểm = đúng − sai = 3 − 1.
    expect(t.widget<Text>(find.byKey(const Key('speed-score'))).data, '2 điểm');

    await t.pump(const Duration(seconds: 5));
    await t.pump();
    expect(find.text('Hết giờ! 2 điểm'), findsOneWidget);
    expect(find.text('Đúng 3 · Sai 1 · Chuỗi đúng dài nhất 2'), findsOneWidget);
    expect(find.text('Kỷ lục mới!'), findsOneWidget);
    expect(s.bestSpeed, 2);
    // Trò Đúng hay Sai không tính vào mục tiêu ôn hôm nay.
    expect(s.reviewsToday(), 0);
    expect(s.reviews.where((r) => r.mode == ReviewMode.speed), hasLength(4));
    expect(s.reviews.every((r) => r.lang == 'ja'), isTrue);
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();

    // Chơi lại mà không trả lời: 0 điểm, kỷ lục giữ nguyên.
    await t.tap(find.byKey(const Key('speed-again')));
    await t.pump(const Duration(seconds: 6));
    await t.pump();
    expect(find.text('Hết giờ! 0 điểm'), findsOneWidget);
    expect(find.text('Kỷ lục: 2 điểm'), findsOneWidget);
    expect(s.bestSpeed, 2);
  });

  testWidgets('B2 album: mở từ Trang chủ, đếm theo chủ đề, ô chưa có thì khóa và mời đi chụp', (
    t,
  ) async {
    final s = await makeState(onboarded: true, seed: true);
    await pumpApp(t, s);
    await t.scrollUntilVisible(find.byKey(const Key('home-album')), 200);
    await t.tap(find.byKey(const Key('home-album')));
    await t.pumpAndSettle();
    expect(find.text('Đã sưu tập 5/8 đồ vật'), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const Key('album-count-electronics'))).data, '1/2');
    expect(t.widget<Text>(find.byKey(const Key('album-count-study'))).data, '1/2');

    await t.scrollUntilVisible(find.byKey(const Key('album-topic-study')), 200);
    await t.tap(find.byKey(const Key('album-topic-study')));
    await t.pumpAndSettle();
    expect(find.byType(AlbumTopicScreen), findsOneWidget);
    expect(find.byKey(const Key('album-have-book')), findsOneWidget);
    expect(find.byKey(const Key('album-missing-backpack')), findsOneWidget);
    await t.tap(find.byKey(const Key('album-item-backpack')));
    await t.pump();
    expect(find.textContaining('để thêm vào album'), findsOneWidget);
    expect(find.text('Chụp'), findsWidgets);
  });

  test('album chỉ tính từ đã lưu vào sổ, chỉ chụp (có thể nhận sai) thì chưa tính', () async {
    final s = await makeState(onboarded: true);
    s.recordScan('cup', 0.9);
    expect(s.collectedIds(), isEmpty);
    s.save(s.dict.find('cup')!);
    expect(s.collectedIds(), {'cup'});
  });

  testWidgets('tab Ôn tập có Gõ từ, Xếp chữ cái, Đúng hay Sai', (t) async {
    final s = await makeState(onboarded: true);
    await pumpApp(t, s);
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Ôn tập')));
    await t.pumpAndSettle();
    for (final k in ['open-typing', 'open-scramble', 'open-speed']) {
      await t.scrollUntilVisible(find.byKey(Key(k)), 200, scrollable: find.byType(Scrollable).last);
      expect(find.byKey(Key(k)), findsOneWidget);
    }
    await t.tap(find.byKey(const Key('open-speed')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('speed-start')), findsOneWidget);
  });
}
