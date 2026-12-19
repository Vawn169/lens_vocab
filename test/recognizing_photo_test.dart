import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/dictionary.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/services/cloud_vision.dart';
import 'package:lens_vocab/screens/scan_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_services.dart';
import 'support/helpers.dart';

/// Nhận diện chờ tới khi [gate] xong, để xem màn chờ.
class _SlowLabeler extends FakeLabeler {
  final gate = Completer<void>();

  @override
  Future<List<Candidate>> label(String imagePath) async {
    await gate.future;
    return super.label(imagePath);
  }
}

/// Gemini giả luôn trả [answer].
class _Cloud implements CloudLabelerService {
  _Cloud(this.answer, [this.regionAnswer]);

  final CloudAnswer answer;

  /// Câu trả lời cho vùng chạm (null = như [answer]).
  final CloudAnswer? regionAnswer;
  final regions = <bool>[];

  @override
  Future<CloudAnswer?> identify(
    String imagePath,
    Dictionary dict, {
    bool region = false,
  }) async {
    regions.add(region);
    return region ? regionAnswer ?? answer : answer;
  }
}

void main() {
  testWidgets('chụp xong: hiện màn chờ "Đang nhận diện…" thay camera, xong thì mở kết quả', (
    t,
  ) async {
    final labeler = _SlowLabeler();
    final s = await makeState(onboarded: true);
    await pumpScan(t, s, services: fakeServices(labeler: labeler));
    expect(find.byKey(const Key('recognizing-photo')), findsNothing);

    await t.tap(find.byKey(const Key('shutter')));
    // Vạch quét chạy lặp nên không dùng pumpAndSettle khi đang chờ.
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('recognizing-photo')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('recognizing-photo')),
        matching: find.text('Đang nhận diện…'),
      ),
      findsOneWidget,
    );

    labeler.gate.complete();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('recognizing-photo')), findsNothing);
    expect(find.text('Cái cốc'), findsOneWidget);
  });

  testWidgets('chọn lại tên khác thì bỏ nhãn "AI trực tuyến" (kể cả khi màn được dựng lại)', (
    t,
  ) async {
    final s = await makeState(onboarded: true);
    s.setCloudConsent(true);
    await pumpScan(
      t,
      s,
      services: fakeServices(cloud: _Cloud(CloudAnswer(Candidate(s.dict.find('cup')!.id, 0.95)))),
    );
    await t.tap(find.byKey(const Key('shutter')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('result-cloud')), findsOneWidget);

    await t.scrollUntilVisible(find.byKey(const Key('alt-book')), 200);
    await t.tap(find.byKey(const Key('alt-book')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('result-cloud')), findsNothing);
  });

  testWidgets('có mạng: chạm vào ảnh thì hỏi Gemini vùng chạm, không dùng nhận diện offline', (
    t,
  ) async {
    final s = await makeState(onboarded: true);
    s.setCloudConsent(true);
    s.setAutoSpeak(false);
    final labeler = FakeLabeler();
    final cloud = _Cloud(
      CloudAnswer(Candidate(s.dict.find('cup')!.id, 0.95)),
      CloudAnswer(Candidate(s.dict.find('book')!.id, 0.9)),
    );
    await pumpScan(
      t,
      s,
      services: fakeServices(
        labeler: labeler,
        cloud: cloud,
        images: FakeImageTools(sharp: 1000),
      ),
    );
    await t.tap(find.byKey(const Key('shutter')));
    await t.pumpAndSettle();
    expect(find.text('Cái cốc'), findsOneWidget);

    await t.tap(find.byKey(const Key('result-image')));
    // Cắt ảnh có đọc / ghi file thật: chờ ngoài đồng hồ giả tới khi hết dấu chạm.
    for (var i = 0; i < 200; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await t.pump();
      if (i > 3 && find.byKey(const Key('tap-marker')).evaluate().isEmpty) break;
    }
    await t.pumpAndSettle();
    expect(cloud.regions, [false, true]);
    expect(labeler.paths, isEmpty, reason: 'có Gemini thì không gọi ML Kit / Lite4');
    expect(find.text(s.dict.find('book')!.vi), findsWidgets);
    expect(find.byKey(const Key('result-cloud')), findsOneWidget);
  });

  testWidgets('màn chờ không có ảnh (đọc ảnh lỗi) vẫn hiện được', (t) async {
    await t.pumpWidget(
      const MaterialApp(home: Scaffold(body: RecognizingPhoto())),
    );
    await t.pump(const Duration(milliseconds: 800));
    expect(find.text('Đang nhận diện…'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
