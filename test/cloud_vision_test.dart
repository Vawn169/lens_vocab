import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/dictionary.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/data/word.dart';
import 'package:lens_vocab/services/cloud_vision.dart';
import 'package:lens_vocab/services/name_aliases.dart';
import 'package:lens_vocab/services/recognition.dart';

import 'support/fake_services.dart';
import 'support/mock_data.dart';

/// Gemini giả: trả [answer] (null = mất mạng / lỗi / không chắc).
class _FakeCloud implements CloudLabelerService {
  _FakeCloud(this.answer);

  final CloudAnswer? answer;
  int calls = 0;

  @override
  Future<CloudAnswer?> identify(
    String imagePath,
    Dictionary dict, {
    bool region = false,
  }) async {
    calls++;
    return answer;
  }
}

const _a = ui.Rect.fromLTRB(120, 80, 280, 240);
const _b = ui.Rect.fromLTRB(10, 10, 110, 110);

void main() {
  final dict = mockDictionary();
  String id(String label) => dict.find(label)!.id;

  group('Đọc câu trả lời của Gemini', () {
    CloudGuess guess(String object, [String name = '', double c = 0.9]) =>
        parseCloudGuess(
          jsonEncode({'object': object, 'name': name, 'confidence': c}),
        )!;

    test('lượt 1 đúng định dạng, tên trong danh sách → dùng', () {
      final g = guess('cup', 'mug', 0.92);
      expect(g.confidence, 0.92);
      expect(resolveGuess(g, dict)!.id, id('cup'));
    });

    test('lượt 1 không dùng: kém chắc, sai định dạng, rỗng', () {
      for (final t in [
        '{"object": "cup", "name": "cup", "confidence": 0.3}',
        '{"object": "cup"}',
        '{"name": "cup", "confidence": 0.9}',
        'cup',
        '[1, 2]',
        null,
      ]) {
        expect(parseCloudGuess(t), isNull, reason: '$t');
      }
    });

    test('độ chắc ngoài 0..1 bị kẹp lại', () {
      expect(guess('cup', 'cup', 7).confidence, 1.0);
    });

    test('tên tự do có trong từ điển → ưu tiên hơn tên chọn trong danh sách', () {
      // Từ điển giả: chọn "book" nhưng gọi tên "cup" → cup.
      expect(resolveGuess(guess('book', 'cup'), dict)!.id, id('cup'));
      // Tên tự do lạ → giữ tên chọn trong danh sách.
      expect(resolveGuess(guess('book', 'novel'), dict)!.id, id('book'));
    });

    test('NONE nhưng tên tự do có trong từ điển hoặc bảng tên gọi khác → dùng luôn', () {
      expect(resolveGuess(guess(cloudNone, 'Cups'), dict)!.id, id('cup'));
      expect(resolveGuess(guess(cloudNone, 'smartphone'), dict), isNull,
          reason: 'từ điển giả không có "Mobile phone"');
      expect(resolveGuess(guess(cloudNone, 'a book.'), dict)!.id, id('book'));
    });

    test('NONE, tên tự do lạ → cần tạo từ mới; NONE/rỗng/quá dài → không', () {
      final g = guess(cloudNone, 'stethoscope');
      expect(resolveGuess(g, dict), isNull);
      expect(newWordName(g), 'stethoscope');
      expect(newWordName(guess(cloudNone, cloudNone)), isNull);
      expect(newWordName(guess(cloudNone)), isNull);
      expect(newWordName(guess(cloudNone, 'a' * 41)), isNull);
    });

    test('câu hỏi: mặc định chỉ gửi đồ vật; "all" gửi đủ', () {
      final real = Dictionary.fromJsonString(
        File('assets/data/tu_dien.json').readAsStringSync(),
      );
      final short = cloudPromptFor(real);
      final full = cloudPromptFor(real, list: 'all');
      expect(short, contains(cloudNone));
      for (final w in real.words) {
        expect(full, contains(w.id));
        if (const {'people', 'scenery', 'activity'}.contains(w.topic)) {
          expect(short, isNot(contains(', ${w.id},')), reason: w.id);
        }
      }
      expect(short, contains('Lighter'));
      expect(short.length, lessThan(full.length));
    });

    test('lượt 2: từ mới đủ trường → từ do AI tạo, chỉ nhận khi có mạng', () {
      final w = parseNewWord(_newWord('lighter'))!;
      expect(w.id, 'Lighter');
      expect(w.vi, 'Cái bật lửa');
      expect(w.aiMade, isTrue);
      expect(w.onlineOnly, isTrue);
      expect(w.topic, 'other');
      expect(w.terms['ja']!.text, 'ライター');
      expect(w.terms['ja']!.reading, 'raitā');
      expect(w.terms['de']!.text, 'das Feuerzeug');
      expect(w.example, 'Keep the lighter away.');
      // Lưu rồi đọc lại (AppState lưu bằng toJson).
      final back = Word.fromJson(
        w.id,
        jsonDecode(jsonEncode(w.toJson())) as Map<String, dynamic>,
      );
      expect(back.aiMade, isTrue);
      expect(back.toJson(), w.toJson());
    });

    test('tên tiếng Việt viết thường → viết hoa chữ đầu', () {
      final w = parseNewWord(_newWord('stethoscope', vi: 'cái ống nghe'))!;
      expect(w.vi, 'Cái ống nghe');
      expect(w.id, 'Stethoscope');
    });

    test('từ mới thiếu trường, tên quá dài, chủ đề lạ hoặc sai định dạng → bỏ', () {
      expect(parseNewWord(_newWord('lighter', drop: 'zh')), isNull);
      expect(parseNewWord(_newWord('a' * 41)), isNull);
      expect(parseNewWord(_newWord('lighter', topic: 'people')), isNull);
      expect(parseNewWord(_newWord('lighter', exampleVi: 'a' * 161)), isNull);
      expect(
        parseNewWord(_newWord('lighter', exampleVi: 'a' * 120)),
        isNotNull,
        reason: 'câu ví dụ được dài tới 160 ký tự',
      );
      expect(parseNewWord('lighter'), isNull);
      expect(parseNewWord(null), isNull);
    });

    test('không có cấu hình Firebase lúc test → không bật AI trực tuyến', () async {
      expect(CloudConfig.configured, isFalse);
      expect(await startCloud(), isNull);
      expect(await const NoCloudLabeler().identify('/x.jpg', dict), isNull);
    });
  });

  group('Tên gọi khác', () {
    final real = Dictionary.fromJsonString(
      File('assets/data/tu_dien.json').readAsStringSync(),
    );

    test('mọi tên gọi khác đều trỏ tới từ có thật trong từ điển', () {
      for (final e in nameAliases.entries) {
        expect(real.find(e.value), isNotNull, reason: '${e.key} → ${e.value}');
        expect(e.key, e.key.toLowerCase(), reason: 'khóa phải viết thường');
      }
    });

    test('dò tên: đúng tên, tên gọi khác, số nhiều, mạo từ', () {
      String? f(String n) => findByName(n, real)?.id;
      expect(f('Hand'), 'Hand');
      expect(f('palm'), 'Hand');
      expect(f('Seaside'), 'Beach');
      expect(f('smartphone'), 'Mobile phone');
      expect(f('the scissors'), 'Scissors');
      expect(f('lighters'), 'Lighter');
      expect(f('mountain landscape'), 'Mountain');
      expect(f('beach scene'), 'Beach');
      expect(f('stethoscope'), isNull);
      expect(f(''), isNull);
    });
  });

  group('Recognizer + Gemini: có mạng chỉ dùng Gemini, không thì offline', () {
    Future<(RecognitionOutcome, FakeLabeler)> run(
      CloudLabelerService? cloud,
      List<List<Candidate>> labels, {
      List<ui.Rect> boxes = const [],
    }) async {
      final labeler = FakeLabeler(labels);
      final r = await Recognizer(
        labeler: labeler,
        dict: dict,
        images: FakeImageTools(),
        detector: FakeObjectDetector(boxes),
        tempDir: () async => Directory.systemTemp,
        cloud: cloud,
      ).recognize('/fake/photo.jpg');
      return (r, labeler);
    }

    test('Gemini trả lời được → chỉ kết quả Gemini, không chạy nhận diện offline', () async {
      final cloud = _FakeCloud(CloudAnswer(Candidate(id('cup'), 0.95)));
      final (r, labeler) = await run(cloud, [
        const [Candidate('chair', 0.9), Candidate('cup', 0.4)],
      ]);
      final rec = r.recognition!;
      expect(cloud.calls, 1);
      expect(labeler.paths, isEmpty, reason: 'có Gemini thì không gọi ML Kit / Lite4');
      expect(rec.best.label, id('cup'));
      expect(rec.cloud, isTrue);
      expect(rec.candidates.map((c) => c.label), [id('cup')]);
      expect(rec.objects, isEmpty);
    });

    test('Gemini không trả lời (mất mạng/lỗi) → nhận diện offline như cũ', () async {
      final (r, labeler) = await run(_FakeCloud(null), [
        const [Candidate('chair', 0.9)],
      ]);
      expect(labeler.paths, isNotEmpty);
      expect(r.recognition!.best.label, 'chair');
      expect(r.recognition!.cloud, isFalse);
    });

    test('offline không nhận ra gì nhưng Gemini nhận ra → vẫn có kết quả', () async {
      final (r, _) = await run(_FakeCloud(CloudAnswer(Candidate(id('book'), 0.8))), [
        const [Candidate('chair', 0.2)],
      ]);
      expect(r.recognition!.best.label, id('book'));
    });

    test('ảnh nhiều đồ vật: có Gemini thì không dùng khung offline', () async {
      final (r, _) = await run(
        _FakeCloud(CloudAnswer(Candidate(id('apple'), 0.9))),
        [
          const [Candidate('book', 0.5)],
          const [Candidate('apple', 0.8)],
          const [Candidate('cup', 0.9)],
        ],
        boxes: [_b, _a],
      );
      final rec = r.recognition!;
      expect(rec.best.label, id('apple'));
      expect(rec.objects, isEmpty);
      expect(rec.imageSize, isNull);
    });

    test('Gemini lỗi, ảnh nhiều đồ vật → khung offline như cũ', () async {
      final (r, _) = await run(
        _FakeCloud(null),
        [
          const [Candidate('book', 0.5)],
          const [Candidate('apple', 0.8)],
          const [Candidate('cup', 0.9)],
        ],
        boxes: [_b, _a],
      );
      expect(r.recognition!.objects, hasLength(2));
      expect(r.recognition!.cloud, isFalse);
    });

    test('Gemini tạo từ mới → kết quả mang từ mới để app thêm vào từ điển', () async {
      final w = parseNewWord(_newWord('lighter'))!;
      final (r, _) = await run(_FakeCloud(CloudAnswer(Candidate(w.id, 0.9), w)), [
        const [Candidate('Tie', 0.63)],
      ]);
      final rec = r.recognition!;
      expect(rec.best.label, 'Lighter');
      expect(rec.newWord?.vi, 'Cái bật lửa');
      expect(rec.cloud, isTrue);
    });

    test('vùng chạm dùng câu hỏi riêng (gọi tên thứ ở giữa, kể cả bàn tay)', () {
      expect(cloudPromptFor(dict, region: true), contains('tapped'));
      expect(cloudPromptFor(dict), isNot(contains('tapped')));
    });
  });
}

/// Câu trả lời lượt 2 giả: từ mới.
String _newWord(
  String en, {
  String? drop,
  String topic = 'other',
  String vi = 'Cái bật lửa',
  String exampleVi = 'Để bật lửa xa ra.',
}) {
  final w = <String, String>{
    'en': en,
    'vi': vi,
    'emoji': '🔥',
    'topic': topic,
    'ipa': '/ˈlaɪtər/',
    'ja': 'ライター',
    'ja_romaji': 'raitā',
    'ko': '라이터',
    'ko_roman': 'raiteo',
    'zh': '打火机',
    'zh_pinyin': 'dǎhuǒjī',
    'fr': 'le briquet',
    'de': 'das Feuerzeug',
    'es': 'el encendedor',
    'example_en': 'Keep the lighter away.',
    'example_vi': exampleVi,
  }..remove(drop);
  return jsonEncode(w);
}
