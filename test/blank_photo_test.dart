import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/dictionary.dart';
import 'package:lens_vocab/data/photo_store.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/services/cloud_vision.dart';
import 'package:lens_vocab/services/image_tools.dart';
import 'package:lens_vocab/services/recognition.dart';
import 'package:lens_vocab/services/recognition_tuning.dart';
import 'package:path/path.dart' as p;

import 'support/fake_services.dart';

class _Cloud implements CloudLabelerService {
  const _Cloud(this.answer);

  final Candidate answer;

  @override
  Future<CloudAnswer?> identify(
    String imagePath,
    Dictionary dict, {
    bool region = false,
  }) async => CloudAnswer(answer);
}

/// Người thử 28/12/2026: chụp mặt phẳng nâu trơn, app ra "Bầu trời" 60% và 62%.
void main() {
  late Directory tmp;
  late PhotoStore photos;
  final dict = Dictionary.fromJsonString(
    File('assets/data/tu_dien.json').readAsStringSync(),
  );
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('lv_blank_');
    photos = PhotoStore(Directory(p.join(tmp.path, 'photos')));
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  const flat = Tuning.flatPhoto - 1;

  Future<RecognitionOutcome> run(
    Candidate c,
    double? sharp, {
    bool cloud = false,
  }) {
    final src = File(p.join(tmp.path, 'x.jpg'))..writeAsBytesSync([1, 2, 3]);
    return Recognizer(
      labeler: FakeLabeler([
        [c],
      ]),
      dict: dict,
      photos: photos,
      images: FakeImageTools(sharp: sharp),
      cloud: cloud ? _Cloud(c) : null,
    ).recognize(src.path, sourceIsTemp: true);
  }

  for (final cloud in [false, true]) {
    final mode = cloud ? 'trực tuyến' : 'offline';

    test('$mode: ảnh trơn ra "Bầu trời" 62% thì báo không thấy đồ vật, xóa ảnh', () async {
      final r = await run(const Candidate('Sky', 0.62), flat, cloud: cloud);
      expect(r.verdict, PhotoVerdict.blank);
      expect(r.recognition, isNull);
      expect(r.message, RecognitionOutcome.blankMessage);
      expect(photos.dir.listSync(), isEmpty);
    });

    test('$mode: ảnh cảnh vật có chi tiết vẫn nhận', () async {
      final r = await run(
        const Candidate('Sky', 0.62),
        Tuning.flatPhoto,
        cloud: cloud,
      );
      expect(r.recognition?.best.label, 'Sky');
    });

    test('$mode: đồ vật trên ảnh trơn (cái đĩa trắng) vẫn nhận', () async {
      final r = await run(const Candidate('Plate', 0.62), flat, cloud: cloud);
      expect(r.recognition?.best.label, 'Plate');
    });

    test('$mode: không đo được độ nét thì giữ như cũ', () async {
      final r = await run(const Candidate('Sky', 0.62), null, cloud: cloud);
      expect(r.recognition?.best.label, 'Sky');
    });
  }

  test('trực tuyến: trời xanh không mây mà Gemini chắc 95% thì vẫn nhận', () async {
    final r = await run(const Candidate('Sky', 0.95), flat, cloud: true);
    expect(r.recognition?.best.label, 'Sky');
  });
}
