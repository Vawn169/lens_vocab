import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Người đang đăng nhập (Văn duyệt firebase_auth, google_sign_in 30/12/2026).
class Account {
  const Account({
    required this.uid,
    this.email,
    this.name,
    this.hasPassword = false,
  });

  final String uid;
  final String? email;
  final String? name;

  /// Đăng nhập bằng email + mật khẩu (khác với Google): xóa tài khoản phải nhập lại mật khẩu.
  final bool hasPassword;

  String get label {
    if (name case final n? when n.trim().isNotEmpty) return n.trim();
    return email ?? 'Người học';
  }
}

/// Lỗi đăng nhập, [message] là câu tiếng Việt hiện thẳng cho người dùng.
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => 'AuthFailure: $message';
}

/// Đăng nhập. Bản thật: [FirebaseAccounts]; test dùng bản giả.
abstract interface class AuthService {
  /// Người đang đăng nhập, null = chưa. Có ngay khi mở app, kể cả lúc mất mạng.
  Account? get current;

  /// Bản build có cấu hình đăng nhập Google hay không.
  bool get googleAvailable;

  /// null = người dùng tự đóng màn chọn tài khoản.
  Future<Account?> signInWithGoogle();
  Future<Account> signInWithEmail(String email, String password);
  Future<Account> register(String email, String password);
  Future<void> sendPasswordReset(String email);
  Future<void> signOut();

  /// Xác nhận lại đúng chủ tài khoản rồi xóa hẳn. [password] cần khi [Account.hasPassword].
  /// false = người dùng đóng màn xác nhận của Google, chưa xóa gì.
  Future<bool> deleteAccount({String? password});
}

/// Mở dịch vụ đăng nhập sau khi Firebase đã khởi động (xem `startCloud`).
/// null = bản build không có cấu hình Firebase: app chạy như trước, không có tài khoản.
AuthService? startAccounts() {
  if (Firebase.apps.isEmpty) return null;
  return FirebaseAccounts();
}

class FirebaseAccounts implements AuthService {
  /// Mã "Web client ID" của Firebase (Authentication → Google), nằm trong firebase.json.
  static const googleClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

  FirebaseAuth get _auth => FirebaseAuth.instance;
  Future<void>? _googleReady;

  static Account? _account(User? u) => u == null
      ? null
      : Account(
          uid: u.uid,
          email: u.email,
          name: u.displayName,
          hasPassword: u.providerData.any((p) => p.providerId == 'password'),
        );

  @override
  Account? get current => _account(_auth.currentUser);

  @override
  bool get googleAvailable => googleClientId.isNotEmpty;

  Future<AuthCredential?> _googleCredential() async {
    try {
      await (_googleReady ??= GoogleSignIn.instance.initialize(
        serverClientId: googleClientId,
      ));
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null) {
        throw const AuthFailure('Google không trả về thông tin đăng nhập.');
      }
      return GoogleAuthProvider.credential(idToken: token);
    } on GoogleSignInException catch (e) {
      // Android báo "canceled" cả khi thiếu SHA-1 trong Firebase, nên luôn ghi log để dò.
      debugPrint('[dang-nhap] google ${e.code.name}: ${e.description}');
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      throw const AuthFailure('Không đăng nhập được bằng Google, thử lại nhé.');
    }
  }

  @override
  Future<Account?> signInWithGoogle() => _guard(() async {
    final c = await _googleCredential();
    if (c == null) return null;
    return _account((await _auth.signInWithCredential(c)).user);
  });

  @override
  Future<Account> signInWithEmail(String email, String password) =>
      _guard(() async {
        final r = await _auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
        return _account(r.user)!;
      });

  @override
  Future<Account> register(String email, String password) => _guard(() async {
    final r = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    return _account(r.user)!;
  });

  @override
  Future<void> sendPasswordReset(String email) => _guard(() async {
    await _auth.setLanguageCode('vi');
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      // Không cho người lạ dò email nào đã đăng ký: màn hình luôn báo cùng một câu.
      if (e.code != 'user-not-found') rethrow;
    }
  });

  @override
  Future<void> signOut() => _guard(() async {
    await _auth.signOut();
    if (!googleAvailable) return;
    try {
      // Để lần sau Google hỏi lại chọn tài khoản nào.
      await (_googleReady ??= GoogleSignIn.instance.initialize(
        serverClientId: googleClientId,
      ));
      await GoogleSignIn.instance.signOut();
    } on Object catch (e) {
      debugPrint('[dang-nhap] google signOut: $e');
    }
  });

  @override
  Future<bool> deleteAccount({String? password}) => _guard(() async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthFailure('Bạn chưa đăng nhập.');
    final account = _account(user)!;
    final AuthCredential? c = account.hasPassword
        ? EmailAuthProvider.credential(
            email: account.email!,
            password: password ?? '',
          )
        : await _googleCredential();
    if (c == null) return false;
    await user.reauthenticateWithCredential(c);
    await user.delete();
    return true;
  });

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on FirebaseAuthException catch (e) {
      debugPrint('[dang-nhap] firebase ${e.code}');
      throw AuthFailure(authMessage(e.code));
    }
  }
}

/// Câu báo lỗi theo mã lỗi của Firebase Authentication.
String authMessage(String code) => switch (code) {
  'email-already-in-use' =>
    'Email này đã có tài khoản. Hãy đăng nhập, hoặc bấm "Quên mật khẩu".',
  'invalid-email' => 'Email chưa đúng định dạng.',
  'weak-password' => 'Mật khẩu quá dễ đoán, hãy đặt dài hơn.',
  'invalid-credential' ||
  'wrong-password' ||
  'user-not-found' => 'Email hoặc mật khẩu chưa đúng.',
  'user-mismatch' => 'Bạn vừa chọn một tài khoản khác với tài khoản đang dùng.',
  'user-disabled' => 'Tài khoản này đã bị khóa.',
  'too-many-requests' => 'Thử quá nhiều lần. Đợi vài phút rồi thử lại nhé.',
  'network-request-failed' => 'Không có mạng. Kiểm tra kết nối rồi thử lại.',
  'operation-not-allowed' => 'Cách đăng nhập này chưa được bật.',
  'account-exists-with-different-credential' =>
    'Email này đã đăng ký bằng cách khác. Hãy đăng nhập bằng cách cũ.',
  _ => 'Có lỗi khi đăng nhập ($code). Thử lại nhé.',
};
