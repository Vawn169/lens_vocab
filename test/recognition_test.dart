import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/photo_store.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/services/recognition.dart';
import 'package:path/path.dart' as p;

import 'support/fake_services.dart';
import 'support/mock_data.dart';

void main() {
  final dict = mockDictionary();

  test('CN 4: gộp nhãn trùng, sắp giảm dần, tối đa 5 kết quả', () {
    final out = topCandidates(const [
      Candidate('a', 0.2),
      Candidate('b', 0.9),
      Candidate('A', 0.6),
      Candidate('c', 0.5),
      Candidate('d', 0.4),
      Candidate('e', 0.35),
      Candidate('f', 0.31),
    ]);
    expect(out.map((c) => c.label), ['b', 'A', 'c', 'd', 'e']);
    expect(topCandidates(const []), isEmpty);
  });

  test(
    'CN 4: ưu tiên nhãn có trong từ điển khi độ tin cậy gần bằng nhãn cao nhất',
    () {
      expect(
        pickBest(const [
          Candidate('cup', 0.9),
          Candidate('Room', 0.8),
        ], dict)!.label,
        'cup',
      );
      expect(
        pickBest(const [
          Candidate('Room', 0.8),
          Candidate('chair', 0.7),
        ], dict)!.label,
        'chair',
      );
      expect(
        pickBest(const [
          Candidate('Room', 0.9),
          Candidate('chair', 0.5),
        ], dict)!.label,
        'Room',
        reason: 'chênh nhiều thì giữ nhãn cao nhất',
      );
      expect(pickBest(const [Candidate('Room', 0.9)], dict)!.label, 'Room');
      expect(pickBest(const [], dict), isNull);
    },
  );

  group('Recognizer', () {
    late Directory tmp;
    late PhotoStore photos;
    setUp(() {
      tmp = Directory.systemTemp.createTempSync('lv_rec_');
      photos = PhotoStore(Directory(p.join(tmp.path, 'photos')));
    });
    tearDown(() => tmp.deleteSync(recursive: true));

    File src(String name) =>
        File(p.join(tmp.path, name))..writeAsBytesSync([1, 2, 3]);

    test('CN 1+2: ảnh camera được chép vào thư mục app, xóa bản tạm, kết quả chính đứng đầu', () async {
      final cam = src('cam.jpg');
      final labeler = FakeLabeler([
        const [
          Candidate('Room', 0.8),
          Candidate('chair', 0.7),
          Candidate('Wood', 0.5),
        ],
      ]);
      final r = (await Recognizer(
        labeler: labeler,
        dict: dict,
        photos: photos,
      ).recognize(cam.path, sourceIsTemp: true)).recognition!;
      expect(r.best.label, 'chair');
      expect(r.candidates.map((c) => c.label), ['chair', 'Room', 'Wood']);
      expect(photos.owns(r.imagePath), isTrue);
      expect(File(r.imagePath).existsSync(), isTrue);
      expect(
        cam.existsSync(),
        isFalse,
        reason: 'ảnh tạm của camera đã được dọn',
      );
      expect(labeler.paths, [r.imagePath], reason: 'ML Kit đọc bản đã chép');
    });

    test('CN 3: ảnh thư viện không bị xóa', () async {
      final g = src('gallery.jpg');
      final r = await Recognizer(
        labeler: FakeLabeler(),
        dict: dict,
        photos: photos,
      ).recognize(g.path);
      expect(r.recognition, isNotNull);
      expect(g.existsSync(), isTrue);
    });

    test('không nhận ra gì thì không có kết quả và xóa ảnh vừa chép', () async {
      final r = await Recognizer(
        labeler: FakeLabeler([const []]),
        dict: dict,
        photos: photos,
      ).recognize(src('x.jpg').path);
      expect(r.recognition, isNull);
      expect(r.message, RecognitionOutcome.noResultMessage);
      expect(photos.dir.listSync(), isEmpty);
    });
  });
}
