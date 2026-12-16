import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_services.dart';
import 'support/helpers.dart';

/// Chụm hai ngón quanh giữa màn hình, khoảng cách hai ngón từ [from] thành [to] (px).
Future<void> _pinch(WidgetTester t, double from, double to) async {
  final c = t.getCenter(find.byKey(const Key('zoom-pinch')));
  final a = await t.startGesture(c - Offset(from / 2, 0), pointer: 1);
  final b = await t.startGesture(c + Offset(from / 2, 0), pointer: 2);
  await t.pump();
  for (var i = 1; i <= 5; i++) {
    final d = from + (to - from) * i / 5;
    await a.moveTo(c - Offset(d / 2, 0));
    await b.moveTo(c + Offset(d / 2, 0));
    await t.pump();
  }
  await a.up();
  await b.up();
  await t.pumpAndSettle();
}

void main() {
  testWidgets('Phóng to: nút 1×/2×/4× và chụm hai ngón, đổi camera thì về 1×',
      (t) async {
    final cam = FakeCamera();
    await pumpScan(
      t,
      await makeState(onboarded: true),
      services: fakeServices(camera: cam),
    );
    expect(find.byKey(const Key('zoom-bar')), findsOneWidget);
    expect(cam.zoom, 1);

    await t.tap(find.byKey(const Key('zoom-2')));
    await t.pumpAndSettle();
    expect(cam.zoom, 2);

    await t.tap(find.byKey(const Key('zoom-4')));
    await t.pumpAndSettle();
    expect(cam.zoom, 4);

    // Chụm vào (hai ngón lại gần) thì thu nhỏ, mức lẻ hiện thêm ô "x.y×".
    await _pinch(t, 300, 200);
    expect(cam.zoom, closeTo(4 * 200 / 300, 0.1));
    expect(find.byKey(const Key('zoom-level')), findsOneWidget);

    // Dang rộng hết cỡ thì dừng ở mức tối đa của camera.
    await _pinch(t, 60, 360);
    expect(cam.zoom, cam.maxZoom);

    await t.tap(find.byKey(const Key('zoom-1')));
    await t.pumpAndSettle();
    expect(cam.zoom, 1);

    await t.tap(find.byKey(const Key('zoom-4')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('switch-camera')));
    await t.pumpAndSettle();
    expect(cam.zoom, 1);
  });

  testWidgets('Camera không phóng được thì không hiện nút phóng to', (t) async {
    final cam = FakeCamera()..maxZoomLevel = 1;
    await pumpScan(
      t,
      await makeState(onboarded: true),
      services: fakeServices(camera: cam),
    );
    expect(find.byKey(const Key('zoom-bar')), findsNothing);
  });

  testWidgets('Camera chỉ phóng tới 3× thì chỉ có nút 1× và 2×', (t) async {
    final cam = FakeCamera()..maxZoomLevel = 3;
    await pumpScan(
      t,
      await makeState(onboarded: true),
      services: fakeServices(camera: cam),
    );
    expect(find.byKey(const Key('zoom-1')), findsOneWidget);
    expect(find.byKey(const Key('zoom-2')), findsOneWidget);
    expect(find.byKey(const Key('zoom-4')), findsNothing);
  });
}
