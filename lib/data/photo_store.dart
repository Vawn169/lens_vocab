import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Lưu ảnh người dùng chụp vào thư mục riêng của app (không gửi đi đâu).
class PhotoStore {
  PhotoStore(this.dir);

  final Directory dir;

  static Future<PhotoStore> open() async => PhotoStore(
    Directory(
      p.join((await getApplicationDocumentsDirectory()).path, 'photos'),
    ),
  );

  bool owns(String path) => p.isWithin(dir.path, path);

  /// Chép ảnh tạm (từ camera/thư viện) vào thư mục của app, trả về đường dẫn mới.
  Future<String> keep(String sourcePath) async {
    if (owns(sourcePath)) return sourcePath;
    await dir.create(recursive: true);
    final ext = p.extension(sourcePath).isEmpty
        ? '.jpg'
        : p.extension(sourcePath);
    var dst = p.join(dir.path, '${DateTime.now().microsecondsSinceEpoch}$ext');
    for (var i = 1; File(dst).existsSync(); i++) {
      dst = p.join(dir.path, '${DateTime.now().microsecondsSinceEpoch}_$i$ext');
    }
    await File(sourcePath).copy(dst);
    return dst;
  }

  /// Chỉ xóa file nằm trong thư mục ảnh của app.
  Future<void> delete(String path) async {
    if (!owns(path)) return;
    final f = File(path);
    if (await f.exists()) await f.delete();
  }

  Future<void> deleteAll() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  /// Thư mục tạm cạnh thư mục ảnh, dùng khi khôi phục (CN 33).
  Directory get staging => Directory('${dir.path}_restore');

  /// Thay toàn bộ ảnh bằng ảnh trong [staging] (đổi tên thư mục, không chép lại).
  Future<void> replaceWithStaging() async {
    final s = staging;
    if (await dir.exists()) await dir.delete(recursive: true);
    if (await s.exists()) {
      await s.rename(dir.path);
    } else {
      await dir.create(recursive: true);
    }
  }
}
