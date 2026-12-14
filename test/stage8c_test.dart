import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/services/image_tools.dart';
import 'package:lens_vocab/services/objects.dart';
import 'package:lens_vocab/services/recognition.dart';
import 'package:lens_vocab/services/recognition_tuning.dart';
import 'package:path/path.dart' as p;

import 'support/fake_services.dart';
import 'support/mock_data.dart';

const _image = ui.Size(400, 300);

/// A: cái cốc ở giữa ảnh, to. B: quả táo ở góc, nhỏ hơn. C: quá nhỏ, bị bỏ.
const _a = ui.Rect.fromLTRB(120, 80, 280, 240);
const _b = ui.Rect.fromLTRB(10, 10, 110, 110);
const _c = ui.Rect.fromLTRB(300, 250, 310, 260);

Future<List<FoundObject>> _find(
  FakeObjectDetector detector,
  FakeLabeler labeler, {
  FakeImageTools? images,
  Duration timeout = Tuning.detectTimeout,
}) => findObjects(
  path: '/fake/photo.jpg',
  image: _image,
  detector: detector,
  images: images ?? FakeImageTools(),
  labeler: labeler,
  dict: mockDictionary(),
  tempDir: () async => Directory.systemTemp,
  timeout: timeout,
);

void main() {
  group('CN 37: chọn đồ vật', () {
    test('độ nổi bật: khung to, gần giữa, tin cậy cao thì cao hơn', () {
      const mid = ui.Rect.fromLTRB(0.3, 0.3, 0.7, 0.7);
      const corner = ui.Rect.fromLTRB(0, 0, 0.4, 0.4);
      const small = ui.Rect.fromLTRB(0.45, 0.45, 0.55, 0.55);
      expect(prominence(mid, 0.8), greaterThan(prominence(corner, 0.8)));
      expect(prominence(mid, 0.8), greaterThan(prominence(small, 0.8)));
      expect(prominence(mid, 0.9), greaterThan(prominence(mid, 0.6)));
    });

    test('đổi khung sang tọa độ 0..1, nới khung, tìm đồ vật chứa điểm bấm (ưu tiên khung nhỏ)', () {
      final n = normalizeBox(const ui.Rect.fromLTRB(-10, 30, 200, 330), _image);
      expect(n, const ui.Rect.fromLTRB(0, 0.1, 0.5, 1));
      final padded = padBox(const ui.Rect.fromLTRB(0.5, 0.5, 0.7, 0.9));
      expect(padded.left, closeTo(0.48, 1e-9));
      expect(padded.bottom, closeTo(0.94, 1e-9));
      expect(
        padBox(const ui.Rect.fromLTRB(0, 0, 1, 1)),
        const ui.Rect.fromLTRB(0, 0, 1, 1),
      );

      const big = FoundObject(
        ui.Rect.fromLTRB(0, 0, 1, 1),
        Candidate('chair', 0.9),
        1,
      );
      const inner = FoundObject(
        ui.Rect.fromLTRB(0.4, 0.4, 0.6, 0.6),
        Candidate('cup', 0.9),
        0.5,
      );
      expect(objectAt([big, inner], const ui.Offset(0.5, 0.5)), 1);
      expect(objectAt([big, inner], const ui.Offset(0.1, 0.1)), 0);
      expect(objectAt([inner], const ui.Offset(0.1, 0.1)), isNull);
    });

    test('vị trí viền trên màn hình khớp với điểm bấm (BoxFit.cover)', () {
      const box = ui.Size(390, 320);
      final r = imageToCover(
        const ui.Rect.fromLTRB(0.3, 0.2, 0.7, 0.8),
        box,
        _image,
      );
      final back = coverToImage(r.center, box, _image)!;
      expect(back.dx / _image.width, closeTo(0.5, 1e-9));
      expect(back.dy / _image.height, closeTo(0.5, 1e-9));
    });

    test('chỉ giữ đồ vật có tên trong từ điển, đủ tin cậy, không quá nhỏ; xếp theo độ nổi bật', () async {
      final images = FakeImageTools();
      final labeler = FakeLabeler([
        const [
          Candidate('apple', 0.8),
        ], // B (đứng trước trong kết quả của thư viện)
        const [
          Candidate('Tableware', 0.95),
          Candidate('cup', 0.9),
        ], // A: nhãn đầu không có trong từ điển
      ]);
      final found = await _find(
        FakeObjectDetector([_b, _a, _c]),
        labeler,
        images: images,
      );
      expect(images.crops, hasLength(2), reason: 'khung C quá nhỏ, không cắt');
      expect(found.map((o) => o.label.label), [
        'cup',
        'apple',
      ], reason: 'cốc to và ở giữa nên đứng đầu');
      expect(found.first.box, normalizeBox(_a, _image));
      expect(
        images.crops.last.left,
        lessThan(found.first.box.left),
        reason: 'vùng cắt được nới ra',
      );
    });

    test('bỏ đồ vật có tên ngoài từ điển hoặc không đủ tin cậy', () async {
      final found = await _find(
        FakeObjectDetector([_a, _b]),
        FakeLabeler([
          const [Candidate('Tableware', 0.9)],
          const [Candidate('apple', 0.4)],
        ]),
      );
      expect(found, isEmpty);
    });

    test('Object Detection lỗi (mô hình chưa tải về) hoặc treo → không lỗi, trả rỗng', () async {
      final err = FakeObjectDetector([_a, _b])
        ..error = Exception('Waiting for the model to be downloaded');
      expect(await _find(err, FakeLabeler()), isEmpty);
      final hang = FakeObjectDetector([_a, _b])..hang = true;
      expect(
        await _find(
          hang,
          FakeLabeler(),
          timeout: const Duration(milliseconds: 20),
        ),
        isEmpty,
      );
      expect(
        await _find(FakeObjectDetector([_a]), FakeLabeler()),
        isEmpty,
        reason: 'chỉ 1 khung thì chạy như cũ',
      );
    });
  });

  group('CN 37: Recognizer', () {
    Future<RecognitionOutcome> run(
      FakeObjectDetector detector,
      List<List<Candidate>> labels,
    ) => Recognizer(
      labeler: FakeLabeler(labels),
      dict: mockDictionary(),
      images: FakeImageTools(),
      detector: detector,
      tempDir: () async => Directory.systemTemp,
    ).recognize('/fake/photo.jpg');

    test('từ 2 đồ vật: kết quả là đồ vật nổi bật nhất, kể cả khi cả ảnh không đủ tin cậy', () async {
      final r = await run(FakeObjectDetector([_b, _a]), [
        const [Candidate('book', 0.5)], // cả ảnh
        const [Candidate('apple', 0.8)], // B
        const [Candidate('cup', 0.9)], // A
      ]);
      final rec = r.recognition!;
      expect(rec.best.label, 'cup');
      expect(rec.objects.map((o) => o.label.label), ['cup', 'apple']);
      expect(rec.candidates.map((c) => c.label), ['cup', 'apple', 'book']);
      expect(rec.imageSize, _image);
    });

    test('cả ảnh chắc chắn một đồ vật (≥70%) có khung mang tên đó → đồ vật đó lên đầu', () async {
      final r = await run(FakeObjectDetector([_b, _a]), [
        const [Candidate('apple', 0.85), Candidate('cup', 0.6)], // cả ảnh
        const [Candidate('apple', 0.8)], // B: nhỏ, ở góc
        const [Candidate('cup', 0.9)], // A: to, ở giữa
      ]);
      final rec = r.recognition!;
      expect(rec.best.label, 'apple');
      expect(rec.objects.map((o) => o.label.label), ['apple', 'cup']);
      expect(rec.candidates.first.label, 'apple');
    });

    test(
      'chỉ giữ được 1 đồ vật hoặc thư viện lỗi → chạy như cũ (gắn nhãn cả ảnh)',
      () async {
        final one = await run(FakeObjectDetector([_b, _a]), [
          const [Candidate('chair', 0.9)],
          const [Candidate('Tableware', 0.8)],
          const [Candidate('cup', 0.9)],
        ]);
        expect(one.recognition!.best.label, 'chair');
        expect(one.recognition!.objects, isEmpty);

        final broken = FakeObjectDetector([_a, _b])
          ..error = StateError('model');
        final r = await run(broken, [
          const [Candidate('chair', 0.9)],
        ]);
        expect(r.recognition!.best.label, 'chair');
        expect(r.recognition!.objects, isEmpty);
        expect(broken.calls, 1);
      },
    );
  });

  test('cropToBmp: đúng kích thước, đúng điểm ảnh, hàng đệm 4 byte', () {
    // Ảnh 3×2: hàng trên đỏ, hàng dưới xanh lá.
    final rgba = Uint8List.fromList([
      255, 0, 0, 255, 255, 0, 0, 255, 255, 0, 0, 255, //
      0, 255, 0, 255, 0, 255, 0, 255, 0, 255, 0, 255,
    ]);
    final bmp = cropToBmp(rgba, 3, 2, const ui.Rect.fromLTRB(0, 0, 1, 1))!;
    final b = ByteData.sublistView(bmp);
    expect(String.fromCharCodes(bmp.sublist(0, 2)), 'BM');
    expect(b.getInt32(18, Endian.little), 3);
    expect(b.getInt32(22, Endian.little), 2);
    // Mỗi hàng 9 byte + 3 byte đệm = 12; hàng dưới (xanh lá) ghi trước, thứ tự B,G,R.
    expect(bmp.length, 54 + 24);
    expect(bmp.sublist(54, 57), [0, 255, 0]);
    expect(bmp.sublist(66, 69), [0, 0, 255]);
    // Cắt 2 cột bên phải của hàng dưới.
    final part = cropToBmp(rgba, 3, 2, const ui.Rect.fromLTRB(1 / 3, 0.5, 1, 1))!;
    expect(ByteData.sublistView(part).getInt32(18, Endian.little), 2);
    expect(ByteData.sublistView(part).getInt32(22, Endian.little), 1);
    expect(cropToBmp(rgba, 3, 2, const ui.Rect.fromLTRB(2, 2, 3, 3)), isNull);
  });

  testWidgets(
    'DeviceImageTools.cropAll (dart:ui thật): giải mã một lần, cắt nhiều vùng',
    (t) async {
      await t.runAsync(() async {
        final dir = Directory.systemTemp.createTempSync('lv_crops_');
        addTearDown(() => dir.deleteSync(recursive: true));
        final rec = ui.PictureRecorder();
        ui.Canvas(rec).drawRect(
          const ui.Rect.fromLTWH(0, 0, 200, 100),
          ui.Paint()..color = const ui.Color(0xFF3366AA),
        );
        final pic = rec.endRecording();
        final img = await pic.toImage(200, 100);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        final src = File(p.join(dir.path, 'src.png'))
          ..writeAsBytesSync(png!.buffer.asUint8List());
        const tools = DeviceImageTools();
        final outs = [
          p.join(dir.path, 'a.png'),
          p.join(dir.path, 'b.png'),
          p.join(dir.path, 'c.png'),
        ];
        final ok = await tools.cropAll(src.path, const [
          ui.Rect.fromLTRB(0, 0, 0.5, 1),
          ui.Rect.fromLTRB(0.5, 0.5, 1, 1),
          ui.Rect.fromLTRB(3, 3, 4, 4),
        ], outs);
        expect(ok, [true, true, false]);
        expect(await tools.size(outs[0]), const ui.Size(100, 100));
        expect(await tools.size(outs[1]), const ui.Size(100, 50));
        // Vùng cắt đúng nội dung (cắt bằng CPU, file BMP): điểm ảnh màu 0xFF3366AA.
        final buf = await ui.ImmutableBuffer.fromFilePath(outs[1]);
        final desc = await ui.ImageDescriptor.encoded(buf);
        final frame = await (await desc.instantiateCodec()).getNextFrame();
        final px = (await frame.image.toByteData())!.buffer.asUint8List();
        expect(px.sublist(0, 4), [0x33, 0x66, 0xAA, 0xFF]);
      });
    },
  );
}
