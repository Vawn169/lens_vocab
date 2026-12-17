// Chạy ML Kit thật trên ảnh mẫu, thử chạm từng vùng như người dùng (CN 38).
//
// Ảnh mẫu đặt ở thư mục riêng của bản test trên máy:
//   adb push <ảnh> /data/local/tmp/ rồi: adb shell "cat /data/local/tmp/<ảnh> | run-as io.github.vawn169.lens_vocab.test sh -c 'cat > files/samples/<ảnh>'"
// Chạy: flutter test integration_test/sample_images_test.dart -d <mã máy> --no-uninstall
// Bản debug là app riêng (…lens_vocab.test), không đụng app thật. Mỗi dòng kết quả bắt đầu "[MAY]".
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:lens_vocab/data/dictionary.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/services/device_services.dart';
import 'package:lens_vocab/services/image_tools.dart';
import 'package:lens_vocab/services/objects.dart';
import 'package:lens_vocab/services/recognition.dart';
import 'package:lens_vocab/services/recognition_tuning.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

void log(String s) => debugPrint('[MAY] $s');

String pct(double v) => '${(v * 100).round()}%';

String fmt(Iterable<Candidate> cs, [int n = 8]) =>
    cs.take(n).map((c) => '${c.label} ${pct(c.confidence)}').join(', ');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Ảnh mẫu: kết quả chính, đồ vật tìm được, chạm từng vùng', (
    t,
  ) async {
    await t.runAsync(() async {
      final dict = await Dictionary.load();
      final ext = await getApplicationSupportDirectory();
      final dir = Directory(p.join(ext.path, 'samples'));
      final files = dir.existsSync()
          ? (dir
                .listSync()
                .whereType<File>()
                .where((f) => f.path.toLowerCase().endsWith('.jpg'))
                .toList()
              ..sort((a, b) => a.path.compareTo(b.path)))
          : <File>[];
      log('Anh mau: ${files.length} (${dir.path})');
      expect(files, isNotEmpty);

      const tools = DeviceImageTools();
      final labeler = MlKitLabeler(dict: dict);
      final baseOnly = MlKitLabeler(dict: dict, objectModel: null);
      final detector = MlKitObjectDetector();
      final tmp = await getTemporaryDirectory();

      for (final f in files) {
        final name = p.basename(f.path);
        final all = await MlKitLabeler(
          dict: dict,
          threshold: 0.1,
        ).label(f.path);
        log('$name | ML Kit: ${fmt(topCandidates(all, max: all.length), 10)}');

        final r = Recognizer(
          labeler: labeler,
          dict: dict,
          images: tools,
          detector: detector,
          tempDir: getTemporaryDirectory,
        );
        // Thời gian khi chỉ có ML Kit gốc (không Lite4), để so sánh.
        final sw0 = Stopwatch()..start();
        await Recognizer(
          labeler: baseOnly,
          dict: dict,
          images: tools,
          detector: detector,
          tempDir: getTemporaryDirectory,
        ).recognize(f.path);
        sw0.stop();
        final sw = Stopwatch()..start();
        final out = await r.recognize(f.path);
        sw.stop();
        final rec = out.recognition;
        log(
          '$name | KET QUA CHINH: ${rec == null ? out.verdict.name : '${rec.best.label} (${dict.lookup(rec.best.label).vi}) ${pct(rec.best.confidence)}'}'
          ' | vien_xanh=${rec?.objects.length ?? 0} | ${sw.elapsedMilliseconds} ms (chi ML Kit goc: ${sw0.elapsedMilliseconds} ms)',
        );

        final size = await tools.size(f.path);
        if (size == null) continue;
        try {
          final boxes = await detector.detect(f.path);
          for (final b in boxes) {
            final norm = ui.Rect.fromLTRB(
              b.left / size.width,
              b.top / size.height,
              b.right / size.width,
              b.bottom / size.height,
            );
            final crop = p.join(tmp.path, 'box_$name.bmp');
            if (await tools.crop(f.path, norm, crop)) {
              final raw = await labeler.label(crop);
              final top = topCandidates(raw, max: raw.length);
              final keep = pickForBox(top, dict);
              log(
                '$name |   khung do vat [${keep == null ? 'bo' : dict.lookup(keep.label).vi}] ${(norm.width * 100).round()}x${(norm.height * 100).round()}% '
                'tai (${(norm.center.dx * 100).round()},${(norm.center.dy * 100).round()}): ${fmt(top, 4)}',
              );
              await File(crop).delete();
            }
          }
          if (boxes.isEmpty) log('$name |   khong tim thay khung do vat');
        } on Object catch (e) {
          log('$name |   tim do vat loi: $e');
        }

        // Chạm 9 điểm (lưới 3×3) như người dùng chạm vào ảnh.
        final taps = <String>[];
        for (final fy in [1 / 6, 1 / 2, 5 / 6]) {
          for (final fx in [1 / 6, 1 / 2, 5 / 6]) {
            final at = Offset(size.width * fx, size.height * fy);
            final rect = tapCropRect(at, size, size)!;
            final norm = ui.Rect.fromLTRB(
              rect.left / size.width,
              rect.top / size.height,
              rect.right / size.width,
              rect.bottom / size.height,
            );
            final objs = rec?.objects ?? const <FoundObject>[];
            final hit = objectAt(objs, Offset(fx, fy));
            // Như app: bấm vào khung đồ vật khác kết quả đang xem thì chọn khung đó.
            if (hit != null &&
                objs[hit].label.label.toLowerCase() !=
                    rec!.best.label.toLowerCase()) {
              taps.add('[khung] ${dict.lookup(objs[hit].label.label).vi}');
              continue;
            }
            final crop = p.join(tmp.path, 'tap_$name.bmp');
            var label = hit == null ? '-' : '[khung dang xem] ';
            if (await tools.crop(f.path, norm, crop)) {
              final raw = await labeler.label(crop);
              final top = topCandidates(raw, max: raw.length);
              // Như app: chạm lần 1 khi đang xem kết quả chính, rồi chạm lại lần 2.
              String show(Candidate? c) => c == null
                  ? 'khong'
                  : c.confidence < Tuning.minConfidence
                  ? 'khong nhan ra'
                  : dict.lookup(c.label).vi;
              final first = pickTap(top, dict, current: rec?.best.label);
              final second = first == null
                  ? null
                  : pickTap(top, dict, current: first.label);
              label += '${show(first)} > ${show(second)}';
              await File(crop).delete();
            }
            taps.add(label);
          }
        }
        for (final o in rec?.objects ?? const <FoundObject>[]) {
          log(
            '$name |   vien xanh: ${dict.lookup(o.label.label).vi} ${pct(o.label.confidence)} '
            'tai (${(o.box.center.dx * 100).round()},${(o.box.center.dy * 100).round()})',
          );
        }
        log('$name |   cham hang tren:  ${taps.sublist(0, 3).join(' | ')}');
        log('$name |   cham hang giua:  ${taps.sublist(3, 6).join(' | ')}');
        log('$name |   cham hang duoi:  ${taps.sublist(6, 9).join(' | ')}');
      }
    });
  });
}
