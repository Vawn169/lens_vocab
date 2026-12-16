import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/dictionary.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/services/imagenet_map.dart';
import 'package:lens_vocab/services/recognition.dart';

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
          Candidate('Shih-Tzu', 0.2),
        ],
      ))
        c.label: c.confidence,
    };
    expect(out.keys, unorderedEquals(['Hand', 'Cup', 'Pen']));
    expect(out['Pen'], closeTo(0.7, 1e-9));
    expect(out['Cup'], closeTo(0.7, 1e-9)); // lấy điểm cao hơn của hai mô hình
    expect(out['Hand'], 0.9);
  });

  test('không có kết quả Lite4 thì giữ nguyên ML Kit gốc', () {
    const base = [Candidate('Hand', 0.9)];
    expect(mergeLabels(base, const []).single.label, 'Hand');
  });

  test('bút đang cầm trên tay: kết quả chính là Cây bút', () {
    final sorted = topCandidates(
      mergeLabels(
        const [Candidate('Hand', 0.95), Candidate('Nail', 0.8)],
        const [Candidate('ballpoint', 0.62), Candidate('fountain pen', 0.2)],
      ),
      max: 20,
    );
    expect(pickMain(sorted, dict)!.label, 'Pen');
    expect(dict.lookup('Pen').vi, 'Cây bút');
  });

  test('laptop: "Musical instrument" của ML Kit gốc đổi sang Laptop khi Lite4 thấy laptop', () {
    final sorted = topCandidates(
      mergeLabels(
        const [Candidate('Musical instrument', 0.92), Candidate('Computer', 0.6)],
        const [Candidate('laptop', 0.5), Candidate('notebook', 0.3)],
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
      ),
      max: 20,
    );
    expect(pickMain(sorted, dict)!.label, 'Bottle');
  });

  test('tay cầm viên thuốc: không ra Cái chai (bỏ nhãn "pill bottle")', () {
    final out = mergeLabels(
      const [Candidate('Hand', 0.98)],
      const [Candidate('pill bottle', 0.8)],
    );
    expect(out.map((c) => c.label), ['Hand']);
  });
}
