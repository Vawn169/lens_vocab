// So Gemini (AI trực tuyến) với nhận diện offline trên ảnh mẫu, chạy trên điện thoại thật.
//
// Ảnh mẫu: thư mục files/samples của bản test (xem sample_images_test.dart). Chỉ chạy ảnh
// tên bắt đầu bằng "g" hoặc "3" (đổi bằng --dart-define=SAMPLE_PREFIX=...) để đỡ tốn lượt.
// Chạy: flutter test integration_test/gemini_samples_test.dart -d <mã máy> --no-uninstall
//         --dart-define-from-file=firebase.json
// Mỗi dòng kết quả bắt đầu "[GEM]". Không in khóa hay mã nào.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:lens_vocab/data/dictionary.dart';
import 'package:lens_vocab/services/cloud_vision.dart';
import 'package:lens_vocab/services/device_services.dart';
import 'package:lens_vocab/services/recognition.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

void log(String s) => debugPrint('[GEM] $s');

/// Chỉ chạy ảnh có tên bắt đầu bằng một trong các tiền tố này (--dart-define=SAMPLE_PREFIX=n).
final _prefixes = const String.fromEnvironment(
  'SAMPLE_PREFIX',
  defaultValue: 'g,3',
).split(',');

/// Đáp án đúng theo tên ảnh (đã xem từng ảnh). Ảnh không có ở đây thì không chấm.
const _truth = <String, Set<String>>{
  // Điện thoại cầm trên tay: phải ra điện thoại, không ra bàn tay.
  '00': {'Mobile phone'},
  '01': {'Mobile phone'},
  '02': {'Mobile phone'},
  '03': {'Mobile phone'},
  '04': {'Laptop', 'Mobile phone', 'Desk', 'Cup'}, // bàn làm việc nhìn từ trên
  '05': {'Mobile phone'},
  '06': {'Singer', 'Person', 'Concert', 'Musician', 'Microphone', 'Dance'},
  '08': {'Pill', 'Capsule', 'Medicine', 'Medication', 'Tablet', 'Vitamin'}, // thuốc trên lòng bàn tay
  '09': {'Mobile phone', 'Baby', 'Person'},
  '10': {'Mobile phone'},
  '11': {'Laptop', 'Desk', 'Desk lamp', 'Computer'},
  '12': {'Laptop', 'Computer'},
  '13': {'Laptop', 'Computer'},
  '14': {'Laptop', 'Computer', 'Monitor', 'Desk'},
  '15': {'Laptop', 'Desk', 'Desk lamp', 'Book', 'Computer'},
  '16': {'Notebook', 'Pencil', 'Cup', 'Laptop'},
  '20': {'Mobile phone'},
  '21': {'Mobile phone'},
  // Đồ vật chưa có trong từ điển: Gemini phải tạo từ mới.
  'n1': {'Stethoscope'},
  'n2': {'Die', 'Dice'},
  'n3': {'Globe', 'Armillary sphere'},
  'n4': {'Trophy'},
  // Cảnh vật (không gửi trong danh sách ngắn, nhận qua tên tự do).
  'p2': {'Beach'},
  'p3': {'Beach', 'Sunset'},
  'p4': {'Mountain', 'Field', 'Farm'},
  '30': {'Horse'}, // tranh vẽ con ngựa
  '31': {'Pen'},
  '32': {'Bottle'},
  '34': {'Computer', 'Keyboard', 'Monitor', 'Computer mouse'},
  '36': {'Banana'},
  'g02': {'Lighter'},
  'g03': {'Lighter'},
  'g04': {'Lighter'},
  'g05': {'Lighter', 'Shelf'}, // kệ bày nhiều bật lửa
  'g06': {'Lighter'},
  'g10': {'Scissors'},
  'g11': {'Key', 'Padlock'},
  'g12': {'Toothbrush'},
  'g13': {'Headphones'},
  'g14': {'Stapler'},
  'g16': {'Calculator'},
  'g17': {'Comb'},
  'g18': {'Candle'},
  'g19': {'Cutlery'},
  'g30': {'Umbrella'},
  'g31': {'Watch'},
  'g32': {'Wallet'},
  'g33': {'Backpack'},
  'g34': {'Remote control'},
  'g35': {'Teapot'},
  'g36': {'Sneakers', 'Shoe'},
  'g38': {'Eraser'},
  'g40': {'Computer', 'Keyboard', 'Monitor', 'Computer mouse'},
  'g43': {'Keyboard'},
};

Set<String>? _truthOf(String file) {
  final stem = p.basenameWithoutExtension(file);
  return _truth[stem.split('_').first];
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Gemini vs offline trên ảnh mẫu', (t) async {
    await t.runAsync(() async {
      final dict = await Dictionary.load();
      final cloud = await startCloud();
      expect(cloud, isNotNull, reason: 'thiếu --dart-define-from-file=firebase.json');
      final dir = Directory(
        p.join((await getApplicationSupportDirectory()).path, 'samples'),
      );
      final files =
          dir
              .listSync()
              .whereType<File>()
              .where((f) {
                final n = p.basename(f.path).toLowerCase();
                return n.endsWith('.jpg') &&
                    _prefixes.any((x) => n.startsWith(x));
              })
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));
      log(
        'Anh: ${files.length}, mo_hinh=${CloudConfig.model} danh_sach=${CloudConfig.list} '
        'lam nong=${CloudConfig.warmUp}',
      );
      // Như người dùng mở app rồi mới bấm chụp: chờ vài giây trước ảnh đầu tiên.
      await Future<void>.delayed(const Duration(seconds: 5));
      final labeler = MlKitLabeler(dict: dict);
      var ok = 0, none = 0, graded = 0, correct = 0;
      final times = <int>[];
      for (final f in files) {
        final name = p.basename(f.path);
        final raw = await labeler.label(f.path);
        final off = pickMain(topCandidates(raw, max: raw.length), dict);
        final w = Stopwatch()..start();
        final g = await cloud!.identify(f.path, dict);
        final ms = w.elapsedMilliseconds;
        if (g == null) {
          none++;
        } else {
          ok++;
          times.add(ms);
        }
        final truth = _truthOf(name);
        var mark = '';
        if (truth != null) {
          graded++;
          final right = g != null && truth.contains(g.candidate.label);
          if (right) correct++;
          mark = right ? ' DUNG' : ' SAI';
        }
        // Giới hạn miễn phí tính theo phút: chờ để không bị chặn khi chạy liên tục.
        await Future<void>.delayed(const Duration(seconds: 4));
        log(
          '$name | gemini=${g?.candidate.label ?? '-'} ${g == null ? '' : '${(g.candidate.confidence * 100).round()}%'}'
          '${g?.newWord == null ? '' : ' MOI(vi=${g!.newWord!.vi} ja=${g.newWord!.terms['ja']?.text} zh=${g.newWord!.terms['zh']?.text})'} '
          '${ms}ms$mark | offline=${off?.label ?? '-'} '
          '${off == null ? '' : '${(off.confidence * 100).round()}%'}',
        );
      }
      times.sort();
      final avg = times.isEmpty
          ? 0
          : times.reduce((a, b) => a + b) ~/ times.length;
      final med = times.isEmpty ? 0 : times[times.length ~/ 2];
      log(
        'Tong: co ket qua $ok, khong co / loi $none | dung $correct/$graded | '
        'thoi gian (anh co ket qua): trung binh ${avg}ms, trung vi ${med}ms, '
        'nhanh nhat ${times.firstOrNull}ms, cham nhat ${times.lastOrNull}ms',
      );
      await labeler.close();
    });
  });
}
