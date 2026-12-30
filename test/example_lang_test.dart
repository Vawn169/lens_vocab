import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/dictionary.dart';
import 'package:lens_vocab/data/language.dart';
import 'package:lens_vocab/data/word.dart';
import 'package:lens_vocab/services/cloud_vision.dart';
import 'package:lens_vocab/widgets/common.dart';
import 'package:material_ui/material_ui.dart';

/// Lỗi 30/12/2026: đang học tiếng Hàn mà câu ví dụ lại là tiếng Anh.
void main() {
  final dict = Dictionary.fromJsonString(
    File('assets/data/tu_dien.json').readAsStringSync(),
  );
  final cup = dict.find('Cup')!;

  Future<void> show(WidgetTester t, Word w, List<String> langs) =>
      t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: ExampleCard(w, langs: langs)),
          ),
        ),
      );

  for (final l in languages) {
    testWidgets('chỉ học ${l.name}: câu ví dụ đúng tiếng đó', (t) async {
      await show(t, cup, [l.code]);
      expect(find.text(cup.exampleIn(l.code)!.text), findsOneWidget);
      expect(find.text(cup.exampleVi!), findsOneWidget);
      expect(find.byKey(const Key('example-fallback')), findsNothing);
      if (l.code != 'en') expect(find.text(cup.example!), findsNothing);
    });
  }

  testWidgets('học nhiều tiếng: mỗi tiếng một câu, có tên tiếng, một câu dịch', (t) async {
    await show(t, cup, ['ja', 'ko']);
    expect(find.byKey(const Key('example-ja')), findsOneWidget);
    expect(find.byKey(const Key('example-ko')), findsOneWidget);
    expect(find.byKey(const Key('example-en')), findsNothing);
    expect(find.text('Tiếng Hàn'), findsOneWidget);
    expect(find.text(cup.exampleIn('ko')!.reading!), findsOneWidget);
    expect(find.text(cup.exampleVi!), findsOneWidget);
  });

  testWidgets('từ AI cũ chỉ có câu tiếng Anh: ghi rõ "Ví dụ tiếng Anh"', (t) async {
    final old = Word.fromJson('Lighter', {
      'vi': 'Cái bật lửa',
      'terms': {'en': {'t': 'lighter'}, 'ko': {'t': '라이터'}},
      'example': {'en': 'Keep the lighter away.', 'vi': 'Để bật lửa xa ra.'},
      'ai': true,
    });
    await show(t, old, ['ko']);
    expect(find.text('Ví dụ tiếng Anh'), findsOneWidget);
    expect(find.text('Keep the lighter away.'), findsOneWidget);
  });

  test('lưu rồi đọc lại vẫn giữ câu ví dụ và phiên âm', () {
    final back = Word.fromJson(
      cup.id,
      jsonDecode(jsonEncode(cup.toJson())) as Map<String, dynamic>,
    );
    expect(back.toJson(), cup.toJson());
    expect(back.exampleIn('zh')!.reading, isNotEmpty);
  });

  group('từ mới do Gemini tạo', () {
    Map<String, String> answer() => {
      for (final f in ['ja', 'ja_romaji', 'ko', 'ko_roman', 'zh', 'zh_pinyin', 'fr', 'de', 'es', 'ipa'])
        f: 'x',
      'en': 'lighter',
      'vi': 'Cái bật lửa',
      'emoji': '🔥',
      'topic': 'other',
      'example_en': 'Keep the lighter away.',
      'example_vi': 'Để bật lửa xa ra.',
      'example_ko': '라이터를 멀리 두세요.',
      'example_fr': 'Garde le briquet loin.',
    };

    test('nhận câu ví dụ các tiếng', () {
      final w = newWordFromJson(answer())!;
      expect(w.exampleIn('ko')!.text, '라이터를 멀리 두세요.');
      expect(w.exampleIn('fr')!.text, 'Garde le briquet loin.');
      expect(w.exampleIn('en')!.text, 'Keep the lighter away.');
    });

    test('câu thiếu, quá dài hoặc sai kiểu: chỉ bỏ câu đó, vẫn nhận từ', () {
      final w = newWordFromJson({...answer(), 'example_ko': 'a' * 161, 'example_de': 5})!;
      expect(w.exampleIn('ko'), isNull);
      expect(w.exampleIn('de'), isNull);
      expect(w.exampleIn('ja'), isNull);
      expect(w.exampleIn('fr'), isNotNull);
    });
  });
}
