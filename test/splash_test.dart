import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/screens/splash_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Widget app(Object loaded) =>
      MaterialApp(home: Scaffold(body: Text('APP $loaded', key: const Key('main-app'))));

  testWidgets('mở app: hiện màn chờ có hiệu ứng, báo từng bước, nạp xong thì vào app', (
    t,
  ) async {
    final done = Completer<Object>();
    late void Function(String) report;
    await t.pumpWidget(
      Bootstrap(
        load: (step) {
          report = step;
          return done.future;
        },
        builder: app,
      ),
    );
    expect(find.byKey(const Key('splash')), findsOneWidget);

    // Hiệu ứng mở đầu: lời chào 7 thứ tiếng và tên app hiện ra.
    await t.pump(const Duration(milliseconds: 1700));
    for (final w in ['Hello', 'こんにちは', '안녕하세요', '你好', 'Bonjour', 'Hallo', 'Hola']) {
      expect(find.text(w), findsOneWidget, reason: w);
    }
    expect(find.text('Chụp đồ vật · Học 7 thứ tiếng'), findsOneWidget);

    report('Đang mở từ điển 7 thứ tiếng…');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Đang mở từ điển 7 thứ tiếng…'), findsOneWidget);

    done.complete(42);
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('APP 42'), findsOneWidget);
    expect(find.byKey(const Key('splash')), findsNothing);
  });

  testWidgets('nạp nhanh vẫn giữ màn chờ đủ thời gian cho hiệu ứng chạy trọn', (t) async {
    await t.pumpWidget(
      Bootstrap(
        load: (_) async => 1,
        builder: app,
        minShow: const Duration(milliseconds: 1800),
      ),
    );
    await t.pump(const Duration(milliseconds: 1000));
    expect(find.byKey(const Key('splash')), findsOneWidget);
    expect(find.byKey(const Key('main-app')), findsNothing);
    await t.pump(const Duration(milliseconds: 900));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('main-app')), findsOneWidget);
  });

  testWidgets('nạp lỗi: báo lỗi, bấm Thử lại thì nạp lại', (t) async {
    var calls = 0;
    await t.pumpWidget(
      Bootstrap(
        load: (_) async {
          calls++;
          if (calls == 1) throw StateError('hỏng');
          return 'ok';
        },
        builder: app,
        minShow: Duration.zero,
      ),
    );
    await t.pump(const Duration(milliseconds: 1700));
    expect(find.byKey(const Key('splash-error')), findsOneWidget);
    await t.tap(find.byKey(const Key('splash-retry')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(calls, 2);
    expect(find.text('APP ok'), findsOneWidget);
  });
}
