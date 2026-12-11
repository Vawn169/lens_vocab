import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/photo_store.dart';
import 'package:path/path.dart' as p;

void main() {
  test('chép ảnh vào thư mục app, chỉ xóa file của chính nó', () async {
    final tmp = Directory.systemTemp.createTempSync('lv_photo_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final store = PhotoStore(Directory(p.join(tmp.path, 'photos')));
    final src = File(p.join(tmp.path, 'camera.jpg'))..writeAsBytesSync([1, 2, 3]);

    final a = await store.keep(src.path);
    final b = await store.keep(src.path);
    expect(a, isNot(b));
    expect(store.owns(a), isTrue);
    expect(File(a).readAsBytesSync(), [1, 2, 3]);
    expect(await store.keep(a), a, reason: 'ảnh đã ở trong thư mục app thì không chép lại');

    await store.delete(src.path); // nằm ngoài thư mục app → bỏ qua
    expect(src.existsSync(), isTrue);
    await store.delete(a);
    expect(File(a).existsSync(), isFalse);
    await store.deleteAll();
    expect(store.dir.existsSync(), isFalse);
  });
}
