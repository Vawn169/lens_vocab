import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/photo_store.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/services/image_tools.dart';
import 'package:lens_vocab/services/live_scan.dart';
import 'package:lens_vocab/services/recognition.dart';
import 'package:lens_vocab/services/recognition_tuning.dart';
import 'package:lens_vocab/services/vision.dart';
import 'package:material_ui/material_ui.dart' show debugPrint;
import 'package:path/path.dart' as p;

import 'support/fake_services.dart';
import 'support/mock_data.dart';

/// Ảnh xám ô bàn cờ (rất nét) hoặc một màu (không có cạnh nào).
Uint8List _gray(int w, int h, {bool checker = false, int pad = 0}) {
  final stride = w + pad;
  final b = Uint8List(stride * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      b[y * stride + x] = checker && ((x ~/ 4) + (y ~/ 4)).isEven ? 230 : 30;
    }
  }
  return b;
}

const _sharpLuma = 64;
LumaPlane _luma({required bool sharp}) => LumaPlane(
  _gray(_sharpLuma, 48, checker: sharp),
  _sharpLuma,
  48,
  _sharpLuma,
);

/// Ảnh PNG thật (vẽ bằng dart:ui) để thử [DeviceImageTools].
Future<Uint8List> _png(int w, int h, {required bool checker}) async {
  final rec = ui.PictureRecorder();
  final c = ui.Canvas(rec);
  c.drawRect(
    ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    ui.Paint()..color = const ui.Color(0xFF808080),
  );
  if (checker) {
    final white = ui.Paint()..color = const ui.Color(0xFFFFFFFF);
    for (var y = 0; y < h; y += 8) {
      for (var x = (y ~/ 8).isEven ? 0 : 8; x < w; x += 16) {
        c.drawRect(ui.Rect.fromLTWH(x.toDouble(), y.toDouble(), 8, 8), white);
      }
    }
  }
  final pic = rec.endRecording();
  final img = await pic.toImage(w, h);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  pic.dispose();
  return data!.buffer.asUint8List();
}

void main() {
  group('CN 36: độ nét và kết luận', () {
    test('phương sai Laplacian: ảnh một màu = 0, ảnh nhiều cạnh sắc thì lớn; có tính bước nhảy và lề dòng', () {
      expect(laplacianVariance(_gray(40, 30), 40, 30), 0);
      final sharp = laplacianVariance(_gray(40, 30, checker: true), 40, 30);
      expect(sharp, greaterThan(Tuning.sharpPhoto));
      final padded = laplacianVariance(
        _gray(40, 30, checker: true, pad: 8),
        40,
        30,
        rowStride: 48,
      );
      expect(
        padded,
        closeTo(sharp, 1e-6),
        reason: 'bỏ qua phần lề cuối mỗi dòng',
      );
      expect(laplacianVariance(_gray(2, 2), 2, 2), 0, reason: 'ảnh quá nhỏ');
      expect(frameSharpness(_luma(sharp: false)), lessThan(Tuning.sharpFrame));
      expect(
        frameSharpness(_luma(sharp: true)),
        greaterThan(Tuning.sharpFrame),
      );
    });

    test('độ tin cậy là chính, độ nét là phụ', () {
      const hi = Candidate('cup', Tuning.minConfidence + 0.1);
      const lo = Candidate('cup', Tuning.minConfidence - 0.1);
      const sharp = Tuning.sharpPhoto + 1;
      const blurry = Tuning.sharpPhoto - 1;
      expect(judgePhoto(hi, sharp), PhotoVerdict.ok);
      expect(judgePhoto(hi, blurry), PhotoVerdict.okBlurry);
      expect(judgePhoto(lo, blurry), PhotoVerdict.tooBlurry);
      expect(judgePhoto(lo, sharp), PhotoVerdict.noResult);
      expect(judgePhoto(null, sharp), PhotoVerdict.noResult);
      expect(judgePhoto(null, blurry), PhotoVerdict.tooBlurry);
      expect(
        judgePhoto(hi, null),
        PhotoVerdict.ok,
        reason: 'không đo được độ nét thì coi như nét',
      );
      expect(PhotoVerdict.okBlurry.hasResult, isTrue);
      expect(PhotoVerdict.tooBlurry.hasResult, isFalse);
    });

    group('Recognizer', () {
      late Directory tmp;
      late PhotoStore photos;
      setUp(() {
        tmp = Directory.systemTemp.createTempSync('lv_8b_');
        photos = PhotoStore(Directory(p.join(tmp.path, 'photos')));
      });
      tearDown(() => tmp.deleteSync(recursive: true));

      Future<RecognitionOutcome> run(double confidence, double? sharp) {
        final src = File(p.join(tmp.path, 'x.jpg'))
          ..writeAsBytesSync([1, 2, 3]);
        return Recognizer(
          labeler: FakeLabeler([
            [Candidate('cup', confidence)],
          ]),
          dict: mockDictionary(),
          photos: photos,
          images: FakeImageTools(sharp: sharp),
        ).recognize(src.path, sourceIsTemp: true);
      }

      test('tin cậy mà mờ: vẫn có kết quả, đánh dấu mờ', () async {
        final r = await run(0.9, 10);
        expect(r.verdict, PhotoVerdict.okBlurry);
        expect(r.recognition!.blurry, isTrue);
        expect(r.message, isNull);
        expect(File(r.recognition!.imagePath).existsSync(), isTrue);
      });

      test('mờ và không tin cậy: báo ảnh quá mờ, xóa ảnh', () async {
        final r = await run(0.4, 10);
        expect(r.recognition, isNull);
        expect(
          r.message,
          'Ảnh quá mờ, không nhận diện được. Hãy giữ máy yên rồi chụp lại',
        );
        expect(photos.dir.listSync(), isEmpty);
      });

      test('nét mà không tin cậy: không tìm được kết quả', () async {
        final r = await run(0.4, 500);
        expect(r.recognition, isNull);
        expect(r.message, 'Không tìm được kết quả');
      });

      test('nét và tin cậy: kết quả bình thường; bản debug in số liệu để chỉnh ngưỡng', () async {
        final logs = <String?>[];
        final old = debugPrint;
        debugPrint = (m, {wrapWidth}) => logs.add(m);
        addTearDown(() => debugPrint = old);
        final r = await run(0.9, 500);
        expect(
          logs.single,
          startsWith('[8b-anh] nhan=cup tin_cay=0.90 do_net=500.0 ket_luan=ok'),
        );
        expect(r.verdict, PhotoVerdict.ok);
        expect(r.recognition!.blurry, isFalse);
      });
    });
  });

  group('CN 35: gộp nhiều khung hình', () {
    late FakeCamera cam;
    late FakeLabeler labeler;
    late DateTime now;
    late List<String?> results;
    late List<double?> confs;
    late LiveScanner live;

    setUp(() async {
      cam = FakeCamera();
      labeler = FakeLabeler();
      now = DateTime(2026, 12, 13, 9);
      results = [];
      confs = [];
      live = LiveScanner(
        camera: cam,
        labeler: labeler,
        dict: mockDictionary(),
        clock: () => now,
        onResult: (best, _) {
          results.add(best?.label);
          confs.add(best?.confidence);
        },
      );
      await live.start();
    });

    Future<void> frame({LumaPlane? luma}) async {
      now = now.add(Tuning.liveFrameInterval);
      await live.handle(CameraFrame('f', luma: luma));
    }

    test(
      'lấy nhãn xuất hiện nhiều nhất trong cửa sổ, độ tin cậy là trung bình',
      () async {
        labeler.frameResults = [
          [const Candidate('cup', 0.9)],
          [const Candidate('apple', 0.95)],
          [const Candidate('cup', 0.7)],
          [const Candidate('apple', 0.95)],
        ];
        await frame();
        await frame();
        expect(results, isEmpty, reason: 'mỗi nhãn mới 1 phiếu: chưa đổi gì');
        await frame();
        expect(results, ['cup']);
        expect(confs.last, closeTo(0.8, 1e-9));
        await frame();
        expect(results, [
          'cup',
          'apple',
        ], reason: 'bằng phiếu thì nhãn có tổng độ tin cậy cao hơn');
      },
    );

    test(
      'khung mờ mà không tin cậy bị bỏ; khung mờ nhưng tin cậy vẫn tính',
      () async {
        labeler.frameResults = [
          [],
          [const Candidate('cup', 0.3)],
          [],
          [const Candidate('cup', 0.9)],
          [const Candidate('cup', 0.9)],
        ];
        final blurry = _luma(sharp: false);
        await frame(luma: blurry);
        await frame(luma: blurry);
        await frame(luma: blurry);
        expect(
          results,
          isEmpty,
          reason: 'không ẩn/không đổi nhãn vì các khung mờ',
        );
        await frame(luma: blurry);
        await frame(luma: blurry);
        expect(results, ['cup']);
      },
    );

    test('khung nét không đủ tin cậy tính là "không thấy gì"', () async {
      labeler.frameResults = [
        [const Candidate('cup', 0.9)],
        [const Candidate('cup', 0.9)],
        [const Candidate('cup', Tuning.minConfidence - 0.1)],
      ];
      final sharp = _luma(sharp: true);
      await frame(luma: sharp);
      await frame(luma: sharp);
      expect(results, ['cup']);
      now = now.add(Tuning.liveWindow * 2);
      await frame(luma: sharp);
      await frame(luma: sharp);
      expect(results, ['cup', null]);
    });
  });

  group('CN 38: vùng cắt quanh điểm chạm', () {
    test(
      'đổi điểm chạm theo cách hiện ảnh BoxFit.cover, vùng luôn nằm trong ảnh',
      () {
        const box = ui.Size(400, 800);
        const image = ui.Size(4000, 3000);
        // scale = 800/3000; ảnh hiện rộng 1066.7, lệch trái 333.3.
        final mid = tapCropRect(const ui.Offset(200, 400), box, image)!;
        expect(mid.center.dx, closeTo(2000, 0.01));
        expect(mid.center.dy, closeTo(1500, 0.01));
        expect(mid.width, closeTo(3000 * Tuning.tapCropFraction, 0.01));
        expect(mid.height, closeTo(mid.width, 1e-6));

        final corner = tapCropRect(ui.Offset.zero, box, image)!;
        expect(corner.top, 0, reason: 'đẩy vào trong ảnh');
        expect(corner.center.dx, closeTo(1250, 0.01));

        final small = tapCropRect(
          const ui.Offset(10, 10),
          const ui.Size(300, 200),
          const ui.Size(300, 200),
        )!;
        expect(
          small.width,
          Tuning.tapCropMinPx,
          reason: 'không nhỏ hơn cỡ tối thiểu',
        );
        expect(small.topLeft, ui.Offset.zero);

        final tiny = tapCropRect(
          const ui.Offset(5, 5),
          const ui.Size(100, 100),
          const ui.Size(100, 100),
        )!;
        expect(
          tiny.width,
          100,
          reason: 'ảnh nhỏ hơn cỡ tối thiểu thì lấy cả ảnh',
        );

        expect(tapCropRect(const ui.Offset(5, 5), ui.Size.zero, image), isNull);
      },
    );
  });

  testWidgets(
    'DeviceImageTools (dart:ui thật): đo độ nét, đọc kích thước, cắt ảnh ra PNG',
    (t) async {
      await t.runAsync(() async {
        final dir = Directory.systemTemp.createTempSync('lv_tools_');
        addTearDown(() => dir.deleteSync(recursive: true));
        final sharpFile = File(p.join(dir.path, 'sharp.png'))
          ..writeAsBytesSync(await _png(200, 100, checker: true));
        final flatFile = File(p.join(dir.path, 'flat.png'))
          ..writeAsBytesSync(await _png(200, 100, checker: false));
        const tools = DeviceImageTools();

        final sharp = await tools.sharpness(sharpFile.path);
        final flat = await tools.sharpness(flatFile.path);
        expect(sharp, greaterThan(Tuning.sharpPhoto));
        expect(flat, lessThan(1));
        expect(await tools.size(sharpFile.path), const ui.Size(200, 100));
        expect(await tools.sharpness(p.join(dir.path, 'missing.jpg')), isNull);

        final out = p.join(dir.path, 'crop.png');
        expect(
          await tools.crop(
            sharpFile.path,
            const ui.Rect.fromLTRB(0.5, 0, 1, 1),
            out,
          ),
          isTrue,
        );
        expect(await tools.size(out), const ui.Size(100, 100));
        expect(
          await tools.crop(
            sharpFile.path,
            const ui.Rect.fromLTRB(2, 2, 3, 3),
            out,
          ),
          isFalse,
          reason: 'vùng ngoài ảnh',
        );
      });
    },
  );
}
