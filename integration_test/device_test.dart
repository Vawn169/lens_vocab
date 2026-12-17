// Test chạy thẳng trên điện thoại thật (camera, ML Kit, giọng đọc thật).
//
// Chạy (giữ app và dữ liệu trên máy, KHÔNG gỡ app sau khi test):
//   flutter test integration_test/device_test.dart -d <mã máy> --no-uninstall
//
// An toàn dữ liệu: giao diện chạy với dữ liệu tạm trong bộ nhớ (MemoryRepository),
// không đụng vào database thật. Ảnh đã chụp trong máy chỉ được ĐỌC để chạy lại ML Kit.
// Mỗi dòng kết quả bắt đầu bằng "[MAY]" để dễ lọc.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:lens_vocab/app.dart';
import 'package:lens_vocab/data/dictionary.dart';
import 'package:lens_vocab/data/language.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/services/device_services.dart';
import 'package:lens_vocab/services/image_tools.dart';
import 'package:lens_vocab/services/recognition.dart';
import 'package:lens_vocab/services/speech.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../test/support/memory_repository.dart';

void log(String s) => debugPrint('[MAY] $s');

String pct(double v) => '${(v * 100).round()}%';

String fmt(Iterable<Candidate> cs) =>
    cs.map((c) => '${c.label} ${pct(c.confidence)}').join(', ');

/// Nhận diện một ảnh như app thật (chụp xong): ML Kit, độ nét, nhiều đồ vật, ưu tiên đồ vật.
Future<void> describe(String path, Dictionary dict, String name) async {
  final all = await MlKitLabeler(dict: dict, threshold: 0.1).label(path);
  final sorted = topCandidates(all, max: all.length);
  log('$name | ML Kit (>=10%): ${fmt(sorted)}');
  final sharp = await const DeviceImageTools().sharpness(path);
  final r = Recognizer(
    labeler: MlKitLabeler(dict: dict),
    dict: dict,
    images: const DeviceImageTools(),
    detector: MlKitObjectDetector(),
    tempDir: getTemporaryDirectory,
  );
  final sw = Stopwatch()..start();
  final out = await r.recognize(path);
  final rec = out.recognition;
  log(
    '$name | do_net=${sharp?.toStringAsFixed(1)} ket_luan=${out.verdict.name} '
    'ket_qua=${rec == null ? '-' : '${rec.best.label} (${dict.lookup(rec.best.label).vi}) ${pct(rec.best.confidence)}'} '
    'vien_xanh=${rec?.objects.length ?? 0} thoi_gian=${sw.elapsedMilliseconds}ms',
  );
  for (final o in rec?.objects ?? const []) {
    log('$name |   do_vat: ${o.label.label} ${pct(o.label.confidence)} khung=${o.box}');
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late Dictionary dict;

  setUpAll(() async {
    dict = await Dictionary.load();
    log('Tu dien: ${dict.length} tu');
  });

  testWidgets('1. ML Kit thật trên các ảnh đã chụp trong app (chỉ đọc)', (
    t,
  ) async {
    final dir = Directory(
      p.join((await getApplicationDocumentsDirectory()).path, 'photos'),
    );
    final files = !dir.existsSync()
        ? <File>[]
        : (dir.listSync().whereType<File>().toList()
            ..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync())));
    log('Anh da chup trong app: ${files.length}');
    for (final f in files.take(12)) {
      await t.runAsync(() => describe(f.path, dict, p.basename(f.path)));
    }
  });

  testWidgets('2. Giọng đọc: 7 ngôn ngữ học + tiếng Việt', (t) async {
    final tts = DeviceTts();
    final words = {
      'vi': 'cái cốc',
      for (final l in languages) l.code: dict.lookup('Cup').terms[l.code]!.text,
    };
    final missing = <String>[];
    for (final e in words.entries) {
      final res = await t.runAsync(() => tts.speak(e.value, e.key, wait: true));
      log('Giong doc ${e.key} "${e.value}": ${res?.name}');
      if (res != TtsOutcome.ok) missing.add(e.key);
    }
    await tts.stop();
    log('Thieu giong doc: ${missing.isEmpty ? 'khong' : missing.join(', ')}');
  });

  testWidgets('3. Camera thật: mở, phóng to, chụp, nhận diện', (t) async {
    final cam = DeviceCamera();
    await t.runAsync(cam.start);
    expect(cam.isReady, isTrue, reason: 'camera phải mở được');
    log(
      'Camera: phong to ${cam.minZoom}–${cam.maxZoom}, flash=${cam.hasFlash}, '
      'doi camera=${cam.canSwitch}',
    );
    for (final z in [2.0, 4.0, cam.maxZoom, 1.0]) {
      await t.runAsync(() => cam.setZoom(z));
      log('Phong to $z -> ${cam.zoom}');
      expect(cam.zoom, closeTo(z.clamp(cam.minZoom, cam.maxZoom), 0.01));
    }
    final shot = await t.runAsync(cam.takePicture);
    expect(shot, isNotNull);
    await t.runAsync(() => describe(shot!, dict, 'anh_vua_chup'));
    if (cam.canSwitch) {
      await t.runAsync(cam.switchCamera);
      log('Doi camera: truoc=${cam.isFront}, phong to=${cam.zoom}');
      expect(cam.zoom, closeTo(1, 0.01));
      await t.runAsync(cam.switchCamera);
    }
    await t.runAsync(cam.stop);
    await t.runAsync(() => File(shot!).delete());
  });

  testWidgets('4. Giao diện trên máy: các tab, chụp thật ra kết quả', (t) async {
    final repo = MemoryRepository()
      ..settings[SettingKeys.onboarded] = '1'
      ..settings[SettingKeys.darkMode] = '1';
    final state = await t.runAsync(
      () => AppState.load(repo: repo, dict: dict),
    );
    await t.pumpWidget(LensVocabApp(state: state!, services: deviceServices(dict: dict)));
    Future<void> wait(int ms) async {
      await t.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));
      await t.pump();
    }

    await wait(3000);
    expect(find.byKey(const Key('camera-preview')), findsOneWidget);
    log('Man Quet: camera hien len');

    if (find.byKey(const Key('zoom-2')).evaluate().isNotEmpty) {
      await t.tap(find.byKey(const Key('zoom-2')));
      await wait(500);
      log('Man Quet: bam nut 2x');
    }
    await t.tap(find.byKey(const Key('shutter')));
    String? shown;
    for (var i = 0; i < 60 && shown == null; i++) {
      await wait(500);
      if (find.byKey(const Key('result-vi')).evaluate().isNotEmpty) {
        shown = 'ket qua "${t.widget<Text>(find.byKey(const Key('result-vi'))).data}"';
      } else if (find.byType(SnackBar).evaluate().isNotEmpty) {
        final texts = find.descendant(
          of: find.byType(SnackBar),
          matching: find.byType(Text),
        );
        shown = 'bao "${t.widget<Text>(texts.first).data}"';
      }
    }
    log('Chup tren giao dien: ${shown ?? 'khong thay gi sau 30 giay'}');
    expect(shown, isNotNull);
    expect(shown, isNot(contains('bị lỗi')));

    if (find.byKey(const Key('result-vi')).evaluate().isNotEmpty) {
      await t.pageBack();
      await wait(1500);
    }
    for (final tab in ['Sổ từ', 'Ôn tập', 'Cá nhân', 'Quét']) {
      await t.tap(
        find.descendant(of: find.byType(NavigationBar), matching: find.text(tab)),
      );
      await wait(1200);
      log('Tab $tab: mo duoc');
    }
    expect(t.takeException(), isNull);
  });
}
