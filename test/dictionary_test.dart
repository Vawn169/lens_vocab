import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/dictionary.dart';
import 'package:lens_vocab/data/language.dart';

void main() {
  final source = File('assets/data/tu_dien.json').readAsStringSync();
  final dict = Dictionary.fromJsonString(source);
  final mlkitLabels = {
    for (final l in File('test/fixtures/mlkit_labels.txt').readAsLinesSync())
      if (l.isNotEmpty && !l.startsWith('#')) l.split('\t')[1].trim(),
  };

  test('tu_dien.json có 200 nhãn (100 ban đầu + 100 thêm ở Giai đoạn 8b), khóa đều là nhãn thật của ML Kit', () {
    expect(mlkitLabels.length, 430);
    expect(dict.length, 200);
    for (final w in dict.words) {
      expect(
        mlkitLabels,
        contains(w.id),
        reason: '${w.id} không có trong label map của ML Kit',
      );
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
