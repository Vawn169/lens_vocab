import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/backup.dart';
import 'package:lens_vocab/data/dictionary.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/services/cloud_vision.dart';
import 'package:lens_vocab/services/vision.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:lens_vocab/widgets/cloud_consent.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_services.dart';
import 'support/helpers.dart';
import 'support/memory_repository.dart';
import 'support/mock_data.dart';

/// Gemini giả: đếm số ảnh được gửi ([sent] = có phải vùng chạm không).
class _Cloud implements CloudLabelerService {
  final sent = <bool>[];

  @override
  Future<CloudAnswer?> identify(
    String imagePath,
    Dictionary dict, {
    bool region = false,
  }) async {
    sent.add(region);
    return const CloudAnswer(Candidate('book', 0.9));
  }
}

final _ask = find.byKey(const Key('cloud-consent'));

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

/// Bấm chụp khi app sẽ hỏi: sau màn hỏi nút chụp quay vòng mãi nên không dùng pumpAndSettle.
Future<void> _shootAndAsk(WidgetTester t) async {
  await t.tap(find.byKey(const Key('shutter')));
  await t.pump();
  await t.pump(const Duration(milliseconds: 500));
}

Future<void> _back(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await t.pumpAndSettle();
}

Future<void> _openSwitch(WidgetTester t) async {
  await t.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('Cá nhân'),
    ),
  );
  await t.pumpAndSettle();
  final f = find.byKey(const Key('cloud-ai'));
  await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).last);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
}

bool _on(WidgetTester t) =>
    t.widget<SwitchListTile>(find.byKey(const Key('cloud-ai'))).value;

void main() {
  testWidgets(
    'lần đầu chụp: báo rõ và chưa gửi ảnh; đồng ý rồi mới gửi, không hỏi lại',
    (t) async {
      final cloud = _Cloud();
      final s = await makeState(onboarded: true);
      await pumpScan(t, s, services: fakeServices(cloud: cloud));
      await _shootAndAsk(t);
      expect(_ask, findsOneWidget);
      expect(cloud.sent, isEmpty);
      for (final text in [
        'vùng ảnh quanh',
        'Google Gemini',
        'cải thiện sản phẩm',
        'người của Google có thể đọc',
        'mặt người hoặc giấy tờ cá nhân',
      ]) {
        expect(find.textContaining(text), findsOneWidget, reason: text);
      }
      // Chạm ra ngoài không được coi là đồng ý.
      await t.tapAt(const Offset(5, 5));
      await t.pump(const Duration(milliseconds: 500));
      expect(_ask, findsOneWidget);
      expect(cloud.sent, isEmpty);

      await _tap(t, 'consent-agree');
      expect(cloud.sent, [false]);
      expect(find.byKey(const Key('result-cloud')), findsOneWidget);

      await _back(t);
      await _tap(t, 'shutter');
      expect(_ask, findsNothing);
      expect(cloud.sent, hasLength(2));
    },
  );

  testWidgets(
    'từ chối: nhận diện trên máy, chụp / chọn ảnh / chạm ảnh đều không gửi',
    (t) async {
      final cloud = _Cloud();
      final labeler = FakeLabeler();
      final s = await makeState(onboarded: true);
      await pumpScan(
        t,
        s,
        services: fakeServices(cloud: cloud, labeler: labeler),
      );
      await _shootAndAsk(t);
      await _tap(t, 'consent-decline');
      expect(s.cloudConsent, isFalse);
      expect(labeler.paths, hasLength(1));
      expect(find.byKey(const Key('result-cloud')), findsNothing);
      await t.tap(find.byKey(const Key('result-image')));
      // Xóa file cắt tạm là việc thật trên đĩa: chờ ngoài đồng hồ giả tới khi hết dấu chạm.
      for (var i = 0; i < 200; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await t.pump();
        if (i > 3 && find.byKey(const Key('tap-marker')).evaluate().isEmpty) {
          break;
        }
      }
      await t.pumpAndSettle();
      expect(labeler.paths, hasLength(2));
      await _back(t);
      await _tap(t, 'pick-gallery');
      expect(_ask, findsNothing);
      expect(labeler.paths, hasLength(3));
      expect(cloud.sent, isEmpty);
    },
  );

  testWidgets('đóng màn hỏi mà chưa chọn: không gửi, lần sau hỏi lại', (
    t,
  ) async {
    final cloud = _Cloud();
    final s = await makeState(onboarded: true);
    await pumpScan(t, s, services: fakeServices(cloud: cloud));
    await _shootAndAsk(t);
    await _back(t);
    expect(_ask, findsNothing);
    expect(s.cloudConsent, isNull);
    expect(cloud.sent, isEmpty);
    await _back(t);
    await _shootAndAsk(t);
    expect(_ask, findsOneWidget);
    expect(cloud.sent, isEmpty);
  });

  testWidgets('không có AI trực tuyến thì không hỏi', (t) async {
    final s = await makeState(onboarded: true);
    await pumpScan(t, s);
    await _tap(t, 'shutter');
    expect(_ask, findsNothing);
  });

  testWidgets(
    'đổi trong Cá nhân có hiệu lực: tắt thì không gửi, bật lại phải đồng ý',
    (t) async {
      final cloud = _Cloud();
      final s = await makeState(onboarded: true);
      s.setCloudConsent(true);
      await pumpApp(t, s, services: fakeServices(cloud: cloud));
      await _openSwitch(t);
      expect(_on(t), isTrue);
      await _tap(t, 'cloud-ai');
      expect(_on(t), isFalse);
      await _tap(t, 'nav-capture');
      await _tap(t, 'shutter');
      expect(cloud.sent, isEmpty);
      await _back(t);
      await _back(t);

      await _openSwitch(t);
      await _tap(t, 'cloud-ai');
      expect(_ask, findsOneWidget);
      expect(_on(t), isFalse);
      await _tap(t, 'consent-agree');
      expect(_on(t), isTrue);
      await _tap(t, 'nav-capture');
      await _tap(t, 'shutter');
      expect(cloud.sent, [false]);
    },
  );

  testWidgets('màn hỏi không vỡ trên máy nhỏ, chữ to; 2 nút luôn bấm được', (
    t,
  ) async {
    t.view.physicalSize = const Size(720, 1280);
    t.view.devicePixelRatio = 2;
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final s = await makeState(onboarded: true);
    await t.pumpWidget(
      ServicesScope(
        services: fakeServices(cloud: _Cloud()),
        child: AppScope(
          state: s,
          child: MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => askCloudConsent(context),
                child: const Text('hỏi'),
              ),
            ),
          ),
        ),
      ),
    );
    for (final (key, want) in [
      ('consent-decline', false),
      ('consent-agree', true),
    ]) {
      await t.tap(find.text('hỏi'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await _tap(t, key);
      expect(s.cloudConsent, want);
    }
  });

  group('lưu lựa chọn', () {
    Future<AppState> open(MemoryRepository r) =>
        AppState.load(repo: r, dict: mockDictionary());

    test('còn sau khi mở lại; xóa toàn bộ dữ liệu thì hỏi lại', () async {
      final repo = MemoryRepository();
      for (final v in [true, false]) {
        (await open(repo)).setCloudConsent(v);
        await Future<void>.delayed(Duration.zero);
        expect((await open(repo)).cloudConsent, v);
      }
      final s = await open(repo);
      await s.clearAll();
      expect(s.cloudConsent, isNull);
      expect((await open(repo)).cloudConsent, isNull);
    });

    test(
      'không nằm trong bản sao lưu; khôi phục giữ lựa chọn của máy',
      () async {
        final dir = await Directory.systemTemp.createTemp('consent');
        addTearDown(() => dir.delete(recursive: true));
        final from = await open(MemoryRepository());
        from
          ..setDarkMode(true)
          ..setCloudConsent(true);
        final file = await from.writeBackup(dir);
        final backup = await readBackupFile(file);
        expect(backup.data.settings, isNot(contains(SettingKeys.cloudConsent)));
        // Kể cả file bị sửa tay có ghi "đồng ý" cũng không được dùng.
        backup.data.settings[SettingKeys.cloudConsent] = '1';
        for (final mine in [null, false, true]) {
          final repo = MemoryRepository();
          final to = await open(repo);
          if (mine != null) to.setCloudConsent(mine);
          await to.restoreBackup(backup);
          expect(to.darkMode, isTrue);
          expect(to.cloudConsent, mine);
          expect((await open(repo)).cloudConsent, mine);
        }
      },
    );
  });
}
