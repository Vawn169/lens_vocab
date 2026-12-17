import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_services.dart';
import 'support/helpers.dart';

/// Trình chọn ảnh chờ test trả lời, để xem camera có bị bật trong lúc chọn không.
class _SlowGallery extends FakeGallery {
  final pending = Completer<String?>();

  @override
  Future<String?> pickImage() {
    opens++;
    return pending.future;
  }
}

/// Thử máy ảo 17/12/2026: bấm "Chọn ảnh" ở Trang chủ thì app xin quyền camera trước.
void main() {
  testWidgets('"Chọn ảnh" ở Trang chủ: không bật camera khi đang chọn ảnh', (t) async {
    final s = await makeState(onboarded: true);
    final cam = FakeCamera();
    final gallery = _SlowGallery();
    await pumpApp(t, s, services: fakeServices(camera: cam, gallery: gallery));

    await t.tap(find.byKey(const Key('home-gallery')));
    // Đang chọn ảnh có vòng xoay chạy mãi, nên chờ theo thời gian thay vì pumpAndSettle.
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(seconds: 1));
    expect(gallery.opens, 1);
    expect(cam.starts, 0, reason: 'đang chọn ảnh thì chưa được bật camera (xin quyền)');

    // Hủy chọn ảnh: lúc đó mới bật camera như màn chụp bình thường.
    gallery.pending.complete(null);
    await t.pumpAndSettle();
    expect(cam.starts, 1);
  });

  testWidgets('mở màn chụp bình thường thì vẫn bật camera ngay', (t) async {
    final s = await makeState(onboarded: true);
    final cam = FakeCamera();
    await pumpScan(t, s, services: fakeServices(camera: cam));
    expect(cam.starts, 1);
  });
}
