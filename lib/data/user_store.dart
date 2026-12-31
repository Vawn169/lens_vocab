import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'photo_store.dart';
import 'repository.dart';
import 'sqlite_repository.dart';

/// Chỗ lưu riêng của một người dùng trên máy: một database và một thư mục ảnh.
class UserStore {
  UserStore({
    required this.repo,
    this.photos,
    this._close,
    this._destroy,
  });

  final Repository repo;
  final PhotoStore? photos;
  final Future<void> Function()? _close;
  final Future<void> Function()? _destroy;

  Future<void> close() async => _close?.call();

  /// Đóng rồi xóa hẳn database và ảnh (khi xóa tài khoản).
  Future<void> destroy() async => _destroy?.call();
}

/// Mở chỗ lưu của tài khoản [uid]; null = chưa đăng nhập.
typedef OpenUserStore = Future<UserStore> Function(String? uid);

/// Chưa đăng nhập dùng đúng file cũ (`lens_vocab.db`, thư mục `photos`) nên người đang dùng
/// app cập nhật lên vẫn thấy đủ dữ liệu. Mỗi tài khoản có file riêng, gắn mã tài khoản.
Future<UserStore> openUserStore(
  String? uid, {
  required DatabaseFactory factory,
  required String databaseDir,
  required String documentsDir,
}) async {
  final suffix = uid == null ? '' : '_${storeKey(uid)}';
  final path = p.join(databaseDir, 'lens_vocab$suffix.db');
  final repo = await SqliteRepository.open(factory, path);
  final photos = PhotoStore(Directory(p.join(documentsDir, 'photos$suffix')));
  return UserStore(
    repo: repo,
    photos: photos,
    close: repo.close,
    destroy: () async {
      await repo.close();
      await factory.deleteDatabase(path);
      await photos.deleteAll();
    },
  );
}

/// Mã tài khoản dùng được trong tên file. Ký tự lạ đổi thành mã số để hai tài khoản
/// khác nhau không bao giờ trùng file.
String storeKey(String uid) => uid.replaceAllMapped(
  RegExp('[^A-Za-z0-9]'),
  (m) => '-${m[0]!.codeUnitAt(0)}-',
);
