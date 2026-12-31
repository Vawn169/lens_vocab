import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../data/dictionary.dart';
import '../data/repository.dart';
import '../data/user_store.dart';
import '../services/auth.dart';
import 'app_state.dart';

/// Ai đang dùng app và sổ từ nào đang mở. Đổi tài khoản = mở [UserStore] khác và dựng lại
/// [AppState] từ đầu, nên dữ liệu hai tài khoản không bao giờ nằm chung.
class Session extends ChangeNotifier {
  Session._(
    this.dict,
    this.auth,
    this._open,
    this._onSwitch,
    this._store,
    this._state,
    this._account,
  );

  /// [onSwitch] chạy sau mỗi lần đổi sổ (hẹn lại hoặc hủy nhắc học theo sổ mới).
  static Future<Session> start({
    required Dictionary dict,
    required OpenUserStore open,
    AuthService? auth,
    Future<void> Function(AppState state)? onSwitch,
  }) async {
    final account = auth?.current;
    final store = await open(account?.uid);
    final state = await AppState.load(
      repo: store.repo,
      dict: dict,
      photos: store.photos,
    );
    return Session._(dict, auth, open, onSwitch, store, state, account);
  }

  final Dictionary dict;

  /// null = bản build không có đăng nhập.
  final AuthService? auth;
  final OpenUserStore _open;
  final Future<void> Function(AppState state)? _onSwitch;

  UserStore _store;
  AppState _state;
  Account? _account;
  int _epoch = 0;

  AppState get state => _state;
  Account? get account => _account;

  /// Tăng mỗi lần đổi sổ; dùng làm khóa để dựng lại toàn bộ màn hình.
  int get epoch => _epoch;

  /// Cài đặt của máy được mang sang sổ mới, để người dùng khỏi xem lại phần giới thiệu.
  /// Đồng ý gửi ảnh cho Gemini KHÔNG mang theo: mỗi người tự chọn.
  static const _deviceKeys = [
    SettingKeys.onboarded,
    SettingKeys.langs,
    SettingKeys.darkMode,
    SettingKeys.autoSpeak,
  ];

  /// Mở sổ của [account] vừa đăng nhập. Nếu sổ chưa đăng nhập đang có dữ liệu, gọi [askMove]
  /// (kèm số từ) để hỏi có chuyển vào tài khoản không. Tài khoản đã có dữ liệu thì gộp thêm.
  /// Không chuyển thì lần đăng nhập sau hỏi lại, vì app bắt đăng nhập nên không còn cách
  /// nào khác để xem các từ đó.
  /// Lỗi giữa chừng thì sổ đang mở giữ nguyên.
  Future<void> enter(
    Account account, {
    Future<bool> Function(int words)? askMove,
  }) async {
    final old = _store;
    final wasGuest = _account == null;
    await _state.flush();
    final target = await _open(account.uid);
    var moved = false;
    final AppState next;
    try {
      final settings = await old.repo.loadSettings();
      if (wasGuest && askMove != null && !await _isEmpty(old.repo)) {
        moved = await askMove(_state.saved.length);
      }
      if (moved) {
        await _copyAll(old, target);
      } else if ((await target.repo.loadSettings()).isEmpty) {
        await _seed(target.repo, settings);
      }
      next = await _load(target);
    } on Object {
      await target.close();
      rethrow;
    }
    _switchTo(target, next, account);
    // Chỉ xóa bản cũ sau khi bản mới đã ghi và đọc lại được.
    if (moved) await _clearMoved(old);
    await _closeQuietly(old);
    await _afterSwitch();
  }

  /// Đăng xuất, quay về sổ chưa đăng nhập. Dữ liệu của tài khoản vẫn còn trên máy.
  Future<void> leave() async {
    await _state.flush();
    await auth!.signOut();
    final old = await _backToGuest();
    await _closeQuietly(old);
    await _afterSwitch();
  }

  /// Xóa hẳn tài khoản và dữ liệu của nó trên máy. false = người dùng đổi ý.
  Future<bool> deleteAccount({String? password}) async {
    await _state.flush();
    if (!await auth!.deleteAccount(password: password)) return false;
    final old = await _backToGuest();
    try {
      await old.destroy();
    } on Object catch (e) {
      debugPrint('Không xóa hết dữ liệu tài khoản: $e');
    }
    await _afterSwitch();
    return true;
  }

  Future<UserStore> _backToGuest() async {
    final old = _store;
    final guest = await _open(null);
    if ((await guest.repo.loadSettings()).isEmpty) {
      await _seed(guest.repo, await old.repo.loadSettings());
    }
    _switchTo(guest, await _load(guest), null);
    return old;
  }

  /// Từ do Gemini tạo nằm trong sổ của từng người, nên bỏ từ của sổ trước ra khỏi từ điển.
  Future<AppState> _load(UserStore s) {
    dict.resetAdded();
    return AppState.load(repo: s.repo, dict: dict, photos: s.photos);
  }

  void _switchTo(UserStore store, AppState state, Account? account) {
    _store = store;
    _state = state;
    _account = account;
    _epoch++;
    notifyListeners();
  }

  Future<void> _afterSwitch() async {
    try {
      await _onSwitch?.call(_state);
    } on Object catch (e) {
      debugPrint('Không đặt lại được nhắc học: $e');
    }
  }

  static Future<void> _closeQuietly(UserStore s) async {
    try {
      await s.close();
    } on Object catch (e) {
      debugPrint('Không đóng được sổ cũ: $e');
    }
  }

  static Future<bool> _isEmpty(Repository r) async =>
      (await r.loadWords()).isEmpty &&
      (await r.loadScans()).isEmpty &&
      (await r.loadReviews()).isEmpty &&
      (await r.loadHunts()).isEmpty;

  static Future<void> _seed(Repository to, Map<String, String> from) async {
    for (final k in _deviceKeys) {
      if (from[k] case final v?) await to.setSetting(k, v);
    }
  }

  /// Chép mọi dữ liệu của [from] vào [to], giữ nguyên những gì [to] đang có. Trùng từ thì
  /// giữ bản của [to].
  static Future<void> _copyAll(UserStore from, UserStore to) async {
    Future<String?> photo(String? path) async {
      final a = from.photos, b = to.photos;
      if (path == null || a == null || b == null || !a.owns(path)) return null;
      final src = File(path);
      if (!await src.exists()) return null;
      final dst = File(p.join(b.dir.path, p.basename(path)));
      if (!await dst.exists()) {
        await b.dir.create(recursive: true);
        await src.copy(dst.path);
      }
      return dst.path;
    }

    ScanRecord scan(ScanRecord s, String? image) => ScanRecord(
      label: s.label,
      confidence: s.confidence,
      createdAt: s.createdAt,
      candidates: s.candidates,
      imagePath: image,
    );

    final fresh = await _isEmpty(to.repo);
    final ownWords = await to.repo.loadWords();
    final labels = {for (final w in ownWords) w.label};
    // Lần quét, lượt ôn, lượt săn: cũ nhất trước để thứ tự id khớp thời gian.
    final scans = [
      for (final s in await to.repo.loadScans()) scan(s, s.imagePath),
      for (final s in await from.repo.loadScans())
        scan(s, await photo(s.imagePath)),
    ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final reviews = [
      ...await to.repo.loadReviews(),
      ...await from.repo.loadReviews(),
    ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final hunts = [
      for (final h in await to.repo.loadHunts()) h.copy()..id = null,
      for (final h in await from.repo.loadHunts()) h.copy()..id = null,
    ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    await to.repo.replaceAll(
      settings: _mergeSettings(
        await from.repo.loadSettings(),
        await to.repo.loadSettings(),
        fresh: fresh,
      ),
      words: [
        ...ownWords,
        for (final w in await from.repo.loadWords())
          if (!labels.contains(w.label))
            w.copy()..imagePath = await photo(w.imagePath),
      ],
      scans: scans,
      reviews: reviews,
      hunts: hunts,
    );
  }

  /// Tài khoản trống ([fresh]) nhận hết cài đặt cũ. Tài khoản đã có dữ liệu giữ cài đặt của
  /// nó, chỉ nhận thêm nghĩa của các từ do Gemini tạo (thiếu thì từ chuyển sang mất nghĩa).
  static Map<String, String> _mergeSettings(
    Map<String, String> from,
    Map<String, String> to, {
    required bool fresh,
  }) {
    if (fresh) return from;
    return {
      for (final e in from.entries)
        if (e.key.startsWith(SettingKeys.aiWordPrefix)) e.key: e.value,
      ...to,
      // Tính lại các huy hiệu đã đạt sau khi gộp, để không báo dồn một loạt.
    }..remove(SettingKeys.badgesSeen);
  }

  static Future<void> _clearMoved(UserStore s) async {
    try {
      final settings = await s.repo.loadSettings();
      await s.repo.clearAll();
      await _seed(s.repo, settings);
      await s.photos?.deleteAll();
    } on Object catch (e) {
      debugPrint('Không dọn được sổ cũ sau khi chuyển: $e');
    }
  }
}

/// Đưa [Session] xuống cây widget. Không có (trong test, bản không cấu hình Firebase) thì
/// màn Cá nhân ẩn phần tài khoản.
class SessionScope extends InheritedNotifier<Session> {
  const SessionScope({super.key, required Session session, required super.child})
    : super(notifier: session);

  static Session? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SessionScope>()?.notifier;
}
