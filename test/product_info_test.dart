import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/screens/product_info_screen.dart';
import 'package:lens_vocab/services/vision.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_services.dart';
import 'support/helpers.dart';

Future<void> _pump(WidgetTester t, FakeSettings settings, String email) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ServicesScope(
      services: fakeServices(settings: settings),
      child: MaterialApp(home: ProductInfoScreen(email: email)),
    ),
  );
}

Future<void> _tap(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> _scrollToReport(WidgetTester t) => t.scrollUntilVisible(
  find.byKey(const Key('report-ai')),
  200,
  scrollable: find.byType(Scrollable).last,
);

void main() {
  testWidgets(
    'Cá nhân → Thông tin sản phẩm: nói rõ ảnh gửi tới Gemini và AI có thể sai',
    (t) async {
      final s = await makeState(onboarded: true);
      await pumpApp(t, s);
      await t.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Cá nhân'),
        ),
      );
      await t.pumpAndSettle();
      // Câu cũ sai: có mạng thì ảnh được gửi tới Gemini.
      expect(find.textContaining('chỉ xử lý trên máy'), findsNothing);
      await t.scrollUntilVisible(
        find.byKey(const Key('open-product-info')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await _tap(t, 'open-product-info');
      expect(
        find.textContaining('được gửi tới AI Gemini của Google'),
        findsOneWidget,
      );
      expect(find.text('AI có thể sai'), findsOneWidget);
      await _scrollToReport(t);
      await t.scrollUntilVisible(
        find.byKey(const Key('age-note')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.textContaining('từ 18 tuổi'), findsOneWidget);
    },
  );

  testWidgets('Báo cáo: phải viết mô tả, rồi mở app email với đúng nội dung', (
    t,
  ) async {
    final settings = FakeSettings();
    await _pump(t, settings, 'ho-tro@example.com');
    await _scrollToReport(t);
    await _tap(t, 'report-ai');
    expect(
      t.widget<FilledButton>(find.byKey(const Key('report-send'))).onPressed,
      isNull,
    );
    await _tap(t, 'report-kind-1');
    await t.enterText(
      find.byKey(const Key('report-detail')),
      ' tasse dịch sai ',
    );
    await t.pumpAndSettle();
    await _tap(t, 'report-send');
    final (to, body) = settings.emails.single;
    expect(to, 'ho-tro@example.com');
    expect(
      body,
      'Loại: ${reportKinds[1]}\nMô tả: tasse dịch sai\n\nLensVocab $appVersion',
    );
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets(
    'Báo cáo: máy không có app email thì chép nội dung và chỉ địa chỉ gửi',
    (t) async {
      String? copied;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (c) async {
          if (c.method == 'Clipboard.setData') {
            copied = (c.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await _pump(t, FakeSettings()..hasEmailApp = false, 'ho-tro@example.com');
      await _scrollToReport(t);
      await _tap(t, 'report-ai');
      await t.enterText(find.byKey(const Key('report-detail')), 'sai');
      await t.pumpAndSettle();
      await _tap(t, 'report-send');
      expect(copied, contains('Mô tả: sai'));
      expect(find.textContaining('ho-tro@example.com'), findsOneWidget);
    },
  );
}
