import 'package:lens_vocab/data/user_store.dart';
import 'package:lens_vocab/services/auth.dart';

import 'memory_repository.dart';

/// Đăng nhập giả: [users] là email → mật khẩu.
class FakeAuth implements AuthService {
  FakeAuth({Map<String, String>? users, this.current, this.googleAvailable = true})
    : users = users ?? {};

  final Map<String, String> users;
  final resets = <String>[];
  int signOuts = 0;

  /// null = người dùng đóng màn chọn tài khoản Google.
  Account? google = const Account(uid: 'g1', email: 'g@x.vn', name: 'Lan');

  /// Khác null thì mọi thao tác ném lỗi này.
  AuthFailure? failure;

  @override
  Account? current;

  @override
  final bool googleAvailable;

  static Account of(String email) =>
      Account(uid: 'u-$email', email: email, hasPassword: true);

  void _check() {
    if (failure case final f?) throw f;
  }

  @override
  Future<Account?> signInWithGoogle() async {
    _check();
    if (google == null) return null;
    return current = google;
  }

  @override
  Future<Account> signInWithEmail(String email, String password) async {
    _check();
    if (users[email] != password) {
      throw AuthFailure(authMessage('invalid-credential'));
    }
    return current = of(email);
  }

  @override
  Future<Account> register(String email, String password) async {
    _check();
    if (users.containsKey(email)) {
      throw AuthFailure(authMessage('email-already-in-use'));
    }
    users[email] = password;
    return current = of(email);
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    _check();
    resets.add(email);
  }

  @override
  Future<void> signOut() async {
    _check();
    signOuts++;
    current = null;
  }

  @override
  Future<bool> deleteAccount({String? password}) async {
    _check();
    final a = current!;
    if (a.hasPassword && users[a.email] != password) {
      throw AuthFailure(authMessage('wrong-password'));
    }
    users.remove(a.email);
    current = null;
    return true;
  }
}

/// Chỗ lưu trong bộ nhớ cho từng tài khoản (khóa null = chưa đăng nhập).
class MemoryStores {
  final repos = <String?, MemoryRepository>{};
  final destroyed = <String?>[];
  bool failOpen = false;

  MemoryRepository of(String? uid) =>
      repos.putIfAbsent(uid, MemoryRepository.new);

  Future<UserStore> open(String? uid) async {
    if (failOpen) throw StateError('không mở được');
    return UserStore(
      repo: of(uid),
      destroy: () async {
        destroyed.add(uid);
        repos.remove(uid);
      },
    );
  }
}
