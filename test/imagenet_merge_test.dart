import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/dictionary.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/services/imagenet_map.dart';
import 'package:lens_vocab/services/recognition.dart';
import 'package:lens_vocab/services/recognition_tuning.dart';

void main() {
  final dict = Dictionary.fromJsonString(
    File('assets/data/tu_dien.json').readAsStringSync(),
  );

  test('gộp nhãn: đổi sang từ điển, cộng nhãn cùng từ, bỏ nhãn không có trong bảng', () {
    final out = {
      for (final c in mergeLabels(
        const [Candidate('Hand', 0.9), Candidate('Cup', 0.5)],
        const [
          Candidate('ballpoint', 0.4),
          Candidate('fountain pen', 0.3),
          Candidate('coffee mug', 0.7),
          Candidate('crane', 0.2), // con sếu hay cần cẩu: không rõ nghĩa nên bỏ
        ],
        dict,
      ))
        c.label: c.confidence,
    };
    expect(out.keys, unorderedEquals(['Hand', 'Cup', 'Pen']));
    expect(out['Pen'], closeTo(0.7, 1e-9));
    expect(out['Hand'], closeTo(0.9 * Tuning.baseWeight, 1e-9));
    // Hai mô hình cùng thấy cái cốc: điểm cao hơn, cộng thêm một phần điểm thấp hơn.
    expect(
      out['Cup'],
      closeTo(0.7 + Tuning.bothModelsBonus * 0.5 * Tuning.baseWeight, 1e-9),
    );
  });

  test(
    'nhãn chung chung của ML Kit gốc không thắng nhãn cụ thể Lite4 chắc chắn',
    () {
      // Số đo thật trên ảnh quả bóng bay trong app (17/12/2026), trước đây ra "Đồ chơi".
      final sorted = topCandidates(
        mergeLabels(
          const [Candidate('Toy', 0.949), Candidate('Balloon', 0.947)],
          const [Candidate('balloon', 0.98)],
          dict,
        ),
      );
      expect(pickMain(sorted, dict)!.label, 'Balloon');
    },
  );

  test('nhãn không có trong từ điển bị hạ điểm', () {
    final out = mergeLabels(const [Candidate('Metal', 0.8)], const [], dict);
    expect(
      out.single.confidence,
      closeTo(0.8 * Tuning.baseUnknownWeight, 1e-9),
    );
  });

  test('bảng ghép thêm: nhãn có thật trong ImageNet, từ có trong từ điển, không trùng', () {
    final labels = File('test/fixtures/imagenet_labels.txt')
        .readAsLinesSync()
        .map((l) => l.trim())
        .toSet();
    final seen = <String>{};
    for (final e in moreImagenetLabels.entries) {
      expect(dict.find(e.key), isNotNull, reason: e.key);
      for (final l in e.value) {
        expect(labels, contains(l));
        expect(seen.add(l), isTrue, reason: 'trùng $l');
        expect(imagenetToDictionary.containsKey(l), isFalse, reason: l);
      }
    }
  });

  test('không có kết quả Lite4 thì giữ nguyên ML Kit gốc', () {
    const base = [Candidate('Hand', 0.9)];
    expect(mergeLabels(base, const [], dict).single.label, 'Hand');
  });

  test('bút đang cầm trên tay: kết quả chính là Cây bút', () {
    final sorted = topCandidates(
      mergeLabels(
        const [Candidate('Hand', 0.95), Candidate('Nail', 0.8)],
        const [Candidate('ballpoint', 0.62), Candidate('fountain pen', 0.2)],
        dict,
      ),
      max: 20,
    );
    expect(pickMain(sorted, dict)!.label, 'Pen');
    expect(dict.lookup('Pen').vi, 'Cây bút');
  });

  test('laptop: "Musical instrument" của ML Kit gốc đổi sang Laptop khi Lite4 thấy laptop', () {
    final sorted = topCandidates(
      mergeLabels(
        const [
          Candidate('Musical instrument', 0.92),
          Candidate('Computer', 0.6),
        ],
        const [Candidate('laptop', 0.5), Candidate('notebook', 0.3)],
        dict,
      ),
      max: 20,
    );
    expect(pickMain(sorted, dict)!.label, 'Laptop');
  });

  test('chai nước: "Tableware" chung chung đổi sang Cái chai', () {
    final sorted = topCandidates(
      mergeLabels(
        const [Candidate('Tableware', 0.8), Candidate('Flowerpot', 0.57)],
        const [Candidate('water bottle', 0.4), Candidate('pop bottle', 0.17)],
        dict,
      ),
      max: 20,
    );
    expect(pickMain(sorted, dict)!.label, 'Bottle');
  });

  test('tay cầm viên thuốc: không ra Cái chai (bỏ nhãn "pill bottle")', () {
    final out = mergeLabels(
      const [Candidate('Hand', 0.98)],
      const [Candidate('pill bottle', 0.8)],
      dict,
    );
    expect(out.map((c) => c.label), ['Hand']);
  });
}
