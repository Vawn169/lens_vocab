import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/dictionary.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/services/imagenet_map.dart';
import 'package:lens_vocab/services/recognition.dart';

import 'support/fake_services.dart';

/// Nhãn ML Kit trả về trên điện thoại thật (14/12) cho ảnh tay cầm iPhone quay mặt lưng,
/// thêm "Mobile phone" 76% (mức đo được ở ảnh trẻ em cầm điện thoại), xếp sau 3 nhãn về tay.
const _handWithPhone = [
  Candidate('Hand', 0.97),
  Candidate('Skin', 0.94),
  Candidate('Nail', 0.88),
  Candidate('Mobile phone', 0.76),
  Candidate('Flesh', 0.69),
  Candidate('Selfie', 0.61),
];

/// Điểm thô của ML Kit gốc (đo trên máy thật) → thang điểm app dùng để so (17/12/2026).
List<Candidate> scaled(Dictionary dict, List<Candidate> raw) =>
    topCandidates(mergeLabels(raw, const [], dict), max: raw.length);

void main() {
  final dict = Dictionary.fromJsonString(
    File('assets/data/tu_dien.json').readAsStringSync(),
  );

  test('Từ điển thật: Hand/Selfie là con người, Mobile phone là đồ vật', () {
    expect(nonObjectTopics, contains(dict.find('Hand')!.topic));
    expect(nonObjectTopics, contains(dict.find('Selfie')!.topic));
    expect(nonObjectTopics, isNot(contains(dict.find('Mobile phone')!.topic)));
  });

  test(
    'Kết quả chính ưu tiên đồ vật đủ tin cậy (≥70%) dù xếp sau các nhãn về tay',
    () {
      expect(pickMain(_handWithPhone, dict)!.label, 'Mobile phone');
    },
  );

  test('Đồ vật chưa đủ chắc (dưới 70%) thì vẫn giữ con người (ảnh tay cầm thuốc ra "Trái cây" 63%)', () {
    expect(
      pickMain(
        scaled(dict, const [
          Candidate('Hand', 0.97),
          Candidate('Mobile phone', 0.63),
        ]),
        dict,
      )!.label,
      'Hand',
    );
  });

  test('Ảnh chỉ có con người / cảnh vật thì giữ nguyên', () {
    expect(
      pickMain(const [
        Candidate('Crowd', 0.9),
        Candidate('Sky', 0.8),
      ], dict)!.label,
      'Crowd',
    );
  });

  test('Chạm vào vùng bàn tay (CN 38 dùng pickBest) thì ra "Hand"', () {
    expect(pickBest(_handWithPhone, dict)!.label, 'Hand');
  });

  test('Chụp ảnh: kết quả là đồ vật, các nhãn khác vẫn để chọn lại', () async {
    final r = Recognizer(
      labeler: FakeLabeler(const [_handWithPhone]),
      dict: dict,
    );
    final out = await r.recognize('/fake/hand.jpg');
    final rec = out.recognition!;
    expect(rec.best.label, 'Mobile phone');
    expect(rec.candidates.first.label, 'Mobile phone');
    expect(rec.candidates.map((c) => c.label), contains('Hand'));
    expect(rec.candidates.length, lessThanOrEqualTo(maxSuggestions));
  });

  realPhoneData();
}

/// Số liệu ML Kit đo trên điện thoại thật (15/12/2026) với ảnh mẫu Wikimedia Commons.
void realPhoneData() {
  final dict = Dictionary.fromJsonString(
    File('assets/data/tu_dien.json').readAsStringSync(),
  );

  test('Khung quanh điện thoại đang cầm (ảnh 05): tên khung là Điện thoại', () {
    expect(
      pickForBox(const [
        Candidate('Hand', 0.94),
        Candidate('Mobile phone', 0.78),
        Candidate('Nail', 0.71),
        Candidate('Paper', 0.66),
      ], dict)!.label,
      'Mobile phone',
    );
  });

  test('Khung tay cầm iPhone (ảnh 05): "Paper" sát "Mobile phone", khung kia là điện thoại', () {
    const box = [
      Candidate('Hand', 0.92),
      Candidate('Paper', 0.78),
      Candidate('Mobile phone', 0.74),
      Candidate('Nail', 0.62),
    ];
    expect(
      pickForBox(box, dict, prefer: {'mobile phone'})!.label,
      'Mobile phone',
    );
    // Không khung nào khác là điện thoại thì giữ thứ tự cũ.
    expect(pickForBox(box, dict)!.label, 'Paper');
  });

  test('Khung chỉ có bàn tay thì vẫn là Bàn tay', () {
    expect(
      pickForBox(const [
        Candidate('Skin', 0.97),
        Candidate('Hand', 0.96),
        Candidate('Nail', 0.95),
      ], dict)!.label,
      'Hand',
    );
  });

  test('Laptop (ảnh 11, 14): "Musical instrument" có "Computer" đủ tin cậy → Computer', () {
    expect(
      pickMain(const [
        Candidate('Musical instrument', 0.86),
        Candidate('Chair', 0.80),
        Candidate('Computer', 0.57),
      ], dict)!.label,
      'Computer',
    );
    expect(
      pickForBox(const [
        Candidate('Musical instrument', 0.95),
        Candidate('Computer', 0.75),
        Candidate('Mobile phone', 0.68),
      ], dict)!.label,
      'Computer',
    );
    // Không có "Computer" đủ tin cậy thì giữ nguyên (có thể là nhạc cụ thật).
    expect(
      pickMain(const [
        Candidate('Musical instrument', 0.92),
        Candidate('Computer', 0.40),
      ], dict)!.label,
      'Musical instrument',
    );
  });

  test('Tay cầm điện thoại nghiêng: "Điện thoại" 41% vẫn có trong danh sách chọn tên khác', () {
    final sorted = scaled(dict, const [
      Candidate('Hand', 0.92),
      Candidate('Nail', 0.54),
      Candidate('Musical instrument', 0.51),
      Candidate('Flesh', 0.47),
      Candidate('Goggles', 0.46),
      Candidate('Tableware', 0.46),
      Candidate('Cutlery', 0.46),
      Candidate('Eyelash', 0.44),
      Candidate('Windshield', 0.43),
      Candidate('Mobile phone', 0.41),
    ]);
    expect(pickMain(sorted, dict)!.label, 'Hand');
    final list = suggestions(sorted.first, sorted, dict).map((c) => c.label);
    expect(list.first, 'Hand');
    expect(list, contains('Mobile phone'));
    // Nhãn không có trong từ điển ("Nail", "Flesh") không chiếm chỗ của đồ vật.
    expect(list, isNot(contains('Nail')));
    expect(list.length, maxSuggestions);
  });

  test(
    'Chạm (ảnh 05): đang xem Bàn tay, chạm vào điện thoại thì ra Điện thoại',
    () {
      const crop = [
        Candidate('Hand', 0.94),
        Candidate('Mobile phone', 0.78),
        Candidate('Nail', 0.71),
      ];
      expect(pickTap(crop, dict, current: 'Hand')!.label, 'Mobile phone');
      // Đang xem Điện thoại, chạm vào tay thì ra Bàn tay; chạm lại thì đổi qua lại.
      expect(pickTap(crop, dict, current: 'Mobile phone')!.label, 'Hand');
      // Vùng chỉ có bàn tay: chạm mấy lần vẫn là Bàn tay, không nhảy sang "Lông mi", "Miệng".
      expect(
        pickTap(
          const [
            Candidate('Hand', 0.97),
            Candidate('Eyelash', 0.82),
            Candidate('Mouth', 0.80),
          ],
          dict,
          current: 'Hand',
        )!.label,
        'Hand',
      );
    },
  );
}
