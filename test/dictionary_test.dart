import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/dictionary.dart';
import 'package:lens_vocab/data/language.dart';
import 'package:lens_vocab/data/word.dart';
import 'package:lens_vocab/services/imagenet_map.dart';

void main() {
  final source = File('assets/data/tu_dien.json').readAsStringSync();
  final dict = Dictionary.fromJsonString(source);
  final mlkitLabels = {
    for (final l in File('test/fixtures/mlkit_labels.txt').readAsLinesSync())
      if (l.isNotEmpty && !l.startsWith('#')) l.split('\t')[1].trim(),
  };

  test('tu_dien.json có 275 nhãn; khóa nhận diện được offline, hoặc ghi rõ chỉ nhận khi có mạng', () {
    expect(mlkitLabels.length, 430);
    expect(dict.length, 275);
    final fromLite4 = imagenetToDictionary.values.toSet();
    var online = 0;
    for (final w in dict.words) {
      final offline = mlkitLabels.contains(w.id) || fromLite4.contains(w.id);
      if (w.onlineOnly) online++;
      expect(
        offline != w.onlineOnly,
        isTrue,
        reason: offline
            ? '${w.id} nhận diện offline được, không cần "online"'
            : '${w.id} không có trong ML Kit lẫn Lite4 nên phải có "online": true',
      );
      expect(w.aiMade, isFalse, reason: 'từ "ai" chỉ do Gemini tạo trên máy');
    }
    expect(online, 20);
  });

  test('Word.toJson đọc lại ra đúng từ đó', () {
    for (final w in dict.words) {
      final back = Word.fromJson(w.id, jsonDecode(jsonEncode(w.toJson())) as Map<String, dynamic>);
      expect(back.toJson(), w.toJson(), reason: w.id);
    }
  });

  test('Dictionary.add: thêm từ mới, không ghi đè từ có sẵn', () {
    final d = Dictionary.fromJsonString(source);
    expect(d.add(const Word(id: 'cup', emoji: 'x', vi: 'x', terms: {})), isFalse);
    expect(d.find('cup')!.vi, isNot('x'));
    expect(d.add(const Word(id: 'Zipper', emoji: '🤐', vi: 'Khóa kéo', terms: {}, aiMade: true)), isTrue);
    expect(d.find('zipper')!.vi, 'Khóa kéo');
    expect(d.length, 276);
  });

  test('bảng ghép Lite4: nhãn có thật trong mô hình, từ có trong từ điển', () {
    final imagenet = [
      for (final l in File('test/fixtures/imagenet_labels.txt').readAsLinesSync())
        if (l.trim().isNotEmpty && !l.startsWith('#')) l.trim(),
    ];
    expect(imagenet.length, 1000);
    for (final e in imagenetToDictionary.entries) {
      expect(imagenet, contains(e.key), reason: e.key);
      expect(dict.find(e.value), isNotNull, reason: e.value);
    }
  });

  test('mỗi từ có đủ 7 ngôn ngữ, phiên âm en/ja/ko/zh, chủ đề, emoji, câu ví dụ Anh–Việt', () {
    for (final w in dict.words) {
      expect(w.translated, isTrue);
      expect(w.vi, isNotEmpty);
      expect(w.emoji, isNotEmpty);
      expect(dict.topics, contains(w.topic), reason: w.id);
      for (final l in languages) {
        expect(
          w.terms[l.code]?.text,
          isNotEmpty,
          reason: '${w.id} thiếu ${l.code}',
        );
      }
      for (final c in ['en', 'ja', 'ko', 'zh']) {
        expect(
          w.terms[c]!.reading,
          isNotEmpty,
          reason: '${w.id} thiếu phiên âm $c',
        );
      }
      expect(w.example, isNotEmpty, reason: w.id);
      expect(w.exampleVi, isNotEmpty, reason: w.id);
      for (final l in languages) {
        final e = w.exampleIn(l.code);
        expect(e?.text, isNotEmpty, reason: '${w.id} thiếu câu ví dụ ${l.code}');
        if (l.code != 'en') {
          expect(e!.text, isNot(w.example), reason: '${w.id}: câu ${l.code} trùng câu tiếng Anh');
        }
        if (const {'ja', 'ko', 'zh'}.contains(l.code)) {
          expect(e!.reading, isNotEmpty, reason: '${w.id} thiếu phiên âm câu ${l.code}');
        }
      }
      for (final a in w.alternatives) {
        expect(
          dict.find(a),
          isNotNull,
          reason: '${w.id}: gợi ý "$a" không có trong từ điển',
        );
      }
    }
  });

  test('có ghi chú "do AI soạn, chưa kiểm chứng" trong file', () {
    final j = jsonDecode(source) as Map<String, dynamic>;
    expect(j['_note'] as String, contains('CHUA'));
  });

  test(
    'tra cứu không phân biệt hoa thường; nhãn lạ vẫn hiện tên tiếng Anh',
    () {
      expect(dict.find('cup')!.vi, 'Cái cốc');
      expect(dict.find(' MOBILE PHONE ')!.id, 'Mobile phone');
      final u = dict.lookup('Volcano');
      expect(u.translated, isFalse);
      expect(u.vi, 'Volcano');
      expect(u.nameIn('ja'), 'volcano');
      expect(u.terms['ja'], isNull);
      expect(dict.topicName('kitchen'), 'Nhà bếp');
      expect(dict.topicName('???'), 'Khác');
    },
  );

  test(
    'CN 39: có chủ đề mới Con người, Cảnh vật, Hoạt động, mỗi chủ đề đều có từ',
    () {
      expect(dict.topicName('people'), 'Con người');
      expect(dict.topicName('scenery'), 'Cảnh vật');
      expect(dict.topicName('activity'), 'Hoạt động');
      for (final code in dict.topics.keys) {
        expect(
          dict.words.where((w) => w.topic == code),
          isNotEmpty,
          reason: code,
        );
      }
      const people = [
        'Crowd',
        'Person',
        'Baby',
        'Smile',
        'Selfie',
        'Team',
        'Hand',
        'Hair',
        'Beard',
      ];
      const scenery = [
        'Sky',
        'Sunset',
        'Beach',
        'Lake',
        'River',
        'Mountain',
        'Forest',
        'Road',
        'Bridge',
        'Building',
        'Stadium',
      ];
      const activity = ['Running', 'Dance', 'Concert', 'Party'];
      for (final (topic, labels) in [
        ('people', people),
        ('scenery', scenery),
        ('activity', activity),
      ]) {
        for (final l in labels) {
          expect(dict.find(l)?.topic, topic, reason: l);
        }
      }
    },
  );

  test('không có 2 nhãn trùng nhau (không phân biệt hoa thường)', () {
    final ids = dict.words.map((w) => w.id.toLowerCase()).toList();
    expect(ids.toSet().length, ids.length);
  });
}
