// Đo nhận diện offline trên ảnh có sẵn trong app (assets/photos, đã biết tên đúng).
//
// Nếu có thư mục files/holdout (ảnh tự chép vào), đo thêm các ảnh đó, khóa là tên file.
//
// Ghi nhãn THÔ của từng mô hình (ML Kit gốc và EfficientNet-Lite4), ra files/offline_benchmark.json để thử cách ghép / ngưỡng mà không phải build lại.
// Không gửi ảnh đi đâu, không đụng dữ liệu app.
//
// Build: flutter build apk --debug --target-platform android-x64 -t tool/offline_benchmark.dart
// Lấy kết quả: adb exec-out run-as io.github.vawn169.lens_vocab.test cat files/offline_benchmark.json
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ColoredBox(color: Colors.teal));
  try {
    await _run();
  } on Object catch (e, s) {
    debugPrint('[DO] LOI $e\n$s');
  }
}

Future<void> _run() async {
  final tmp = await getTemporaryDirectory();
  final out = await getApplicationSupportDirectory();

  final model = await rootBundle.load('assets/ml/efficientnet_lite4.tflite');
  final modelFile = File('${tmp.path}/lite4.tflite');
  await modelFile.writeAsBytes(
    model.buffer.asUint8List(model.offsetInBytes, model.lengthInBytes),
    flush: true,
  );
  final base = ImageLabeler(
    options: ImageLabelerOptions(confidenceThreshold: 0.05),
  );
  final lite = ImageLabeler(
    options: LocalLabelerOptions(
      modelPath: modelFile.path,
      confidenceThreshold: 0.01,
      maxCount: 30,
    ),
  );

  final credits = jsonDecode(
    await rootBundle.loadString('assets/photos/credits.json'),
  ) as Map<String, dynamic>;
  final result = <String, dynamic>{};
  List<List<Object>> raw(List<ImageLabel> ls) => [
    for (final l in ls) [l.label, l.confidence],
  ];
  Future<void> measure(String key, String path) async {
    final input = InputImage.fromFilePath(path);
    result[key] = {
      'base': raw(await base.processImage(input)),
      'lite': raw(await lite.processImage(input)),
    };
    if (result.length % 50 == 0) debugPrint('[DO] ${result.length}');
  }

  for (final e in credits.entries) {
    final data = await rootBundle.load('assets/photos/${e.value['f']}');
    final src = File('${tmp.path}/bench.jpg');
    await src.writeAsBytes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      flush: true,
    );
    await measure(e.key, src.path);
  }
  final holdout = Directory('${out.path}/holdout');
  if (holdout.existsSync()) {
    for (final f in holdout.listSync().whereType<File>()) {
      await measure(f.uri.pathSegments.last, f.path);
    }
  }
  await File('${out.path}/offline_benchmark.json')
      .writeAsString(jsonEncode(result), flush: true);
  debugPrint('[DO] XONG ${result.length}');
}
