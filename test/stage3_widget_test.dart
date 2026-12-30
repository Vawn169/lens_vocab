import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/services/speech.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_services.dart';
import 'support/helpers.dart';
import 'support/mock_data.dart';

Future<void> _openResult(WidgetTester t) async {
  if (find.byKey(const Key('shutter')).evaluate().isEmpty) {
    await t.tap(find.byKey(const Key('nav-capture')));
    await t.pumpAndSettle();
  }
  await t.tap(find.byKey(const Key('shutter')));
  await t.pumpAndSettle();
}

Future<void> _openPractice(
  WidgetTester t, {
  FakeStt? stt,
  FakeSettings? settings,
  FakeTts? tts,
}) async {
  final s = await makeState(onboarded: true);
  s.setAutoSpeak(false);
  await pumpApp(
    t,
    s,
    services: fakeServices(
      stt: stt,
      settings: settings,
      tts: tts,
      labeler: FakeLabeler([
        const [Candidate('cup', 0.9)],
      ]),
    ),
  );
  await _openResult(t);
  await t.tap(find.byKey(const Key('practice-en')));
  await t.pumpAndSettle();
  expect(find.text('Luyện nói'), findsOneWidget);
}

void main() {
  testWidgets('CN 10: bấm loa đọc đúng giọng từng ngôn ngữ và tiếng Việt', (
    t,
  ) async {
    final tts = FakeTts();
    final s = await makeState(onboarded: true);
    s.setAutoSpeak(false);
    await pumpApp(t, s, services: fakeServices(tts: tts));
    await _openResult(t);
    expect(tts.spoken, isEmpty, reason: 'tắt tự đọc thì không đọc');
    await t.tap(find.byKey(const Key('speak-ja')));
    await t.tap(find.byKey(const Key('speak-ko')));
    await t.tap(find.byKey(const Key('speak-vi')));
    await t.pumpAndSettle();
    expect(tts.spoken, [('カップ', 'ja'), ('컵', 'ko'), ('Cái cốc', 'vi')]);
  });

  testWidgets(
    'CN 10: "Tự động đọc" đọc tên theo ngôn ngữ học đầu tiên, chọn lại tên thì đọc lại',
    (t) async {
      final tts = FakeTts();
      final s = await makeState(onboarded: true);
      s.toggleLang('en'); // ngôn ngữ đầu tiên giờ là ja
      await pumpApp(t, s, services: fakeServices(tts: tts));
      await _openResult(t);
      expect(tts.spoken, [('カップ', 'ja')]);
      final list = find
          .descendant(
            of: find.byKey(const Key('result-list')),
            matching: find.byType(Scrollable),
          )
          .first;
      await t.scrollUntilVisible(
        find.byKey(const Key('alt-book')),
        200,
        scrollable: list,
      );
      await t.ensureVisible(find.byKey(const Key('alt-book')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('alt-book')));
      await t.pumpAndSettle();
      expect(tts.spoken.last, ('本', 'ja'));
    },
  );

  testWidgets(
    'CN 10: máy thiếu giọng đọc thì báo rõ, có hướng dẫn và nút mở cài đặt giọng đọc',
    (t) async {
      final tts = FakeTts(missing: {'ja'});
      final settings = FakeSettings();
      final s = await makeState(onboarded: true);
      s.setAutoSpeak(false);
      await pumpApp(
        t,
        s,
        services: fakeServices(tts: tts, settings: settings),
      );
      await _openResult(t);
      await t.tap(find.byKey(const Key('speak-ja')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('missing-voice')), findsOneWidget);
      expect(find.text('Máy chưa có giọng đọc Tiếng Nhật'), findsOneWidget);
      await t.tap(find.byKey(const Key('open-tts-settings')));
      await t.pumpAndSettle();
      expect(settings.ttsOpens, 1);
      expect(find.byKey(const Key('missing-voice')), findsNothing);
    },
  );

  testWidgets(
    'CN 10: tự đọc mà thiếu giọng thì hiện thông báo nhỏ có nút "Cách cài"',
    (t) async {
      final tts = FakeTts(missing: {'en'});
      await pumpApp(
        t,
        await makeState(onboarded: true),
        services: fakeServices(tts: tts),
      );
      await _openResult(t);
      expect(find.text('Máy chưa có giọng đọc Tiếng Anh'), findsOneWidget);
      await t.tap(find.text('Cách cài'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('missing-voice')), findsOneWidget);
    },
  );

  testWidgets('CN 11: đọc đúng → "Chính xác!", ưu tiên nhận diện trên máy', (
    t,
  ) async {
    final stt = FakeStt();
    await _openPractice(t, stt: stt);
    expect(
      find.text('Nhận diện trên máy · giọng nói không gửi đi'),
      findsOneWidget,
    );
    await t.tap(find.byKey(const Key('mic')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('verdict-correct')), findsOneWidget);
    expect(find.text('Chính xác!'), findsOneWidget);
    expect(stt.calls, [('en', true)]);
  });

  testWidgets('CN 11: gần đúng rồi chưa đúng, hiện câu máy nghe được', (
    t,
  ) async {
    final stt = FakeStt(
      results: [
        const SttResult(['cap']),
        const SttResult(['banana']),
      ],
    );
    await _openPractice(t, stt: stt);
    await t.tap(find.byKey(const Key('mic')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('verdict-close')), findsOneWidget);
    expect(find.textContaining('Máy nghe được: "cap"'), findsOneWidget);
    await t.tap(find.byKey(const Key('mic')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('verdict-wrong')), findsOneWidget);
    expect(find.text('Chưa đúng'), findsOneWidget);
  });

  testWidgets('CN 11: không nghe rõ thì nhắc đọc lại', (t) async {
    await _openPractice(
      t,
      stt: FakeStt(results: [const SttResult.fail(SttFailure.noMatch)]),
    );
    await t.tap(find.byKey(const Key('mic')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('speak-failed')), findsOneWidget);
    expect(
      find.text('Chưa nghe rõ. Bấm micro rồi đọc to, rõ ràng nhé.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'CN 11: từ chối quyền micro → hướng dẫn, mở Cài đặt, cấp quyền xong thử lại được',
    (t) async {
      final stt = FakeStt(initFailure: SttFailure.denied);
      final settings = FakeSettings();
      await _openPractice(t, stt: stt, settings: settings);
      await t.tap(find.byKey(const Key('mic')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('mic-denied')), findsOneWidget);
      expect(find.text('Chưa có quyền dùng micro'), findsOneWidget);
      expect(stt.calls, isEmpty);
      await t.tap(find.byKey(const Key('mic-open-settings')));
      await t.pumpAndSettle();
      expect(settings.opens, 1);
      stt.initFailure = null;
      await t.tap(find.byKey(const Key('mic-retry')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('verdict-correct')), findsOneWidget);
    },
  );

  testWidgets(
    'CN 11: chưa có gói offline → giải thích, chỉ dùng mạng khi người dùng bấm',
    (t) async {
      final stt = FakeStt(
        results: [
          const SttResult.fail(SttFailure.offlineUnavailable),
          const SttResult(['cup']),
        ],
      );
      await _openPractice(t, stt: stt);
      await t.tap(find.byKey(const Key('mic')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('stt-offline-missing')), findsOneWidget);
      expect(stt.calls, [('en', true)]);
      await t.ensureVisible(find.byKey(const Key('stt-online')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('stt-online')));
      await t.pumpAndSettle();
      expect(stt.calls.last, ('en', false));
      expect(find.byKey(const Key('verdict-correct')), findsOneWidget);
      expect(
        find.text('Nhận diện trên máy · giọng nói không gửi đi'),
        findsNothing,
      );
    },
  );

  testWidgets('CN 11: nút "Nghe mẫu" ở màn luyện nói', (t) async {
    final tts = FakeTts();
    await _openPractice(t, tts: tts);
    await t.tap(find.byKey(const Key('listen-sample')));
    await t.pumpAndSettle();
    expect(tts.spoken, [('cup', 'en')]);
  });

  testWidgets(
    'Chi tiết từ trong sổ: có nút nghe và luyện nói cho mọi ngôn ngữ',
    (t) async {
      final tts = FakeTts();
      await pumpApp(
        t,
        await makeState(onboarded: true, seed: true),
        services: fakeServices(tts: tts),
      );
      await t.tap(find.text('Sổ từ'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('word-chair')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('speak-fr')));
      await t.pumpAndSettle();
      expect(tts.spoken, [('la chaise', 'fr')]);
      await t.tap(find.byKey(const Key('practice-de')));
      await t.pumpAndSettle();
      expect(find.text('der Stuhl'), findsOneWidget);
      expect(wordById('chair').terms['de']!.text, 'der Stuhl');
    },
  );

  testWidgets('Cá nhân: "Dữ liệu ngoại tuyến" mở cài đặt giọng đọc', (t) async {
    final settings = FakeSettings();
    await pumpApp(
      t,
      await makeState(onboarded: true),
      services: fakeServices(settings: settings),
    );
    await t.tap(find.text('Cá nhân'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('Dữ liệu ngoại tuyến'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await t.ensureVisible(find.text('Dữ liệu ngoại tuyến'));
    await t.pumpAndSettle();
    await t.tap(find.text('Dữ liệu ngoại tuyến'));
    await t.pumpAndSettle();
    // Từ Giai đoạn 6, mục này mở màn quản lý gói dịch; giọng đọc là một dòng trong đó.
    await t.scrollUntilVisible(
      find.byKey(const Key('open-tts')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await t.ensureVisible(find.byKey(const Key('open-tts')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-tts')));
    await t.pumpAndSettle();
    expect(settings.ttsOpens, 1);
  });
}
