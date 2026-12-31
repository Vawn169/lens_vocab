import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../services/auth.dart';
import '../state/session.dart';
import '../widgets/common.dart';
import 'privacy_screen.dart';

/// Độ dài mật khẩu tối thiểu khi tạo tài khoản (Firebase chỉ bắt 6).
const minPasswordLength = 8;

String? checkEmail(String? v) {
  final s = (v ?? '').trim();
  if (s.isEmpty) return 'Nhập email của bạn';
  return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(s)
      ? null
      : 'Email chưa đúng định dạng';
}

/// Đăng nhập / tạo tài khoản: màn đầu tiên khi chưa đăng nhập. Xong thì [Session] đổi sổ và app dựng lại từ màn đầu.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.session});

  final Session session;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  bool _hide = true;
  bool _busy = false;
  String? _error;

  AuthService get _auth => widget.session.auth!;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<Account?> Function() signIn) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final account = await signIn();
      if (account != null) {
        try {
          await widget.session.enter(account, askMove: _askMove);
        } on Object catch (e) {
          debugPrint('Không mở được sổ của tài khoản: $e');
          await _auth.signOut();
          throw const AuthFailure('Không mở được sổ từ của tài khoản này.');
        }
      }
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on Object catch (e) {
      debugPrint('Lỗi đăng nhập: $e');
      if (mounted) setState(() => _error = 'Có lỗi khi đăng nhập. Thử lại nhé.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _askMove(int words) async {
    if (!mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => PopScope(
        canPop: false,
        child: AlertDialog(
          key: const Key('ask-move'),
          title: const Text('Chuyển dữ liệu vào tài khoản?'),
          content: Text(
            'Trên máy đang có $words từ đã lưu khi chưa đăng nhập, kèm ảnh, lịch sử và kết quả '
            'ôn tập.\n\n'
            'Chuyển vào thì các từ này thuộc về tài khoản của bạn. Không chuyển thì chúng '
            'vẫn còn trên máy nhưng chưa xem được, lần đăng nhập sau app sẽ hỏi lại.',
          ),
          actions: [
            TextButton(
              key: const Key('move-no'),
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Không chuyển'),
            ),
            FilledButton(
              key: const Key('move-yes'),
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Chuyển vào'),
            ),
          ],
        ),
      ),
    );
    return ok ?? false;
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final email = _email.text.trim(), password = _password.text;
    _run(
      () => _register
          ? _auth.register(email, password)
          : _auth.signInWithEmail(email, password),
    );
  }

  Future<void> _forgot() async {
    final sent = await showDialog<bool>(
      context: context,
      builder: (_) => _ResetDialog(auth: _auth, email: _email.text.trim()),
    );
    if (sent != true || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        duration: Duration(seconds: 8),
        content: Text(
          'Nếu email này đã có tài khoản, bạn sẽ nhận được thư đặt lại mật khẩu. '
          'Không thấy thì xem trong mục Thư rác.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: Text(_register ? 'Tạo tài khoản' : 'Đăng nhập')),
        body: SafeArea(
          child: Form(
            key: _form,
            child: AutofillGroup(
              child: ListView(
                key: const Key('login'),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  const Center(child: AppLogo(size: 72)),
                  const SizedBox(height: 14),
                  Text(
                    'Đăng nhập để bắt đầu học. Chỉ cần mạng khi đăng nhập, sau đó mở app '
                    'không có mạng vẫn dùng được.\n'
                    'Mỗi tài khoản có sổ từ riêng, lưu trên điện thoại này và chưa tự chuyển '
                    'sang máy khác.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: context.muted, height: 1.4),
                  ),
                  const SizedBox(height: 20),
                  if (_auth.googleAvailable) ...[
                    OutlinedButton.icon(
                      key: const Key('login-google'),
                      onPressed: _busy ? null : () => _run(_auth.signInWithGoogle),
                      icon: const Icon(Icons.account_circle_outlined),
                      label: const Text('Tiếp tục với Google'),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Expanded(child: Divider()),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'hoặc dùng email',
                            style: TextStyle(color: context.muted),
                          ),
                        ),
                        const Expanded(child: Divider()),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextFormField(
                    key: const Key('login-email'),
                    controller: _email,
                    enabled: !_busy,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    validator: checkEmail,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.mail_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('login-password'),
                    controller: _password,
                    enabled: !_busy,
                    obscureText: _hide,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.done,
                    autofillHints: [
                      _register ? AutofillHints.newPassword : AutofillHints.password,
                    ],
                    onFieldSubmitted: (_) => _submit(),
                    validator: (v) {
                      if ((v ?? '').isEmpty) return 'Nhập mật khẩu';
                      if (_register && v!.length < minPasswordLength) {
                        return 'Mật khẩu cần ít nhất $minPasswordLength ký tự';
                      }
                      return null;
                    },
                    decoration: InputDecoration(
                      labelText: 'Mật khẩu',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        tooltip: _hide ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                        icon: Icon(
                          _hide
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () => setState(() => _hide = !_hide),
                      ),
                    ),
                  ),
                  if (!_register)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        key: const Key('forgot-password'),
                        onPressed: _busy ? null : _forgot,
                        child: const Text('Quên mật khẩu?'),
                      ),
                    )
                  else
                    const SizedBox(height: 16),
                  if (_error case final e?)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        e,
                        key: const Key('login-error'),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  FilledButton(
                    key: const Key('login-submit'),
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox.square(
                            dimension: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : Text(_register ? 'Tạo tài khoản' : 'Đăng nhập'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    key: const Key('login-toggle'),
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            _register = !_register;
                            _error = null;
                          }),
                    child: Text(
                      _register
                          ? 'Đã có tài khoản? Đăng nhập'
                          : 'Chưa có tài khoản? Tạo mới',
                    ),
                  ),
                  TextButton(
                    key: const Key('login-privacy'),
                    onPressed: _busy
                        ? null
                        : () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const PrivacyScreen(),
                            ),
                          ),
                    child: const Text('Quyền riêng tư'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Hỏi email rồi gửi thư đặt lại mật khẩu.
class _ResetDialog extends StatefulWidget {
  const _ResetDialog({required this.auth, required this.email});

  final AuthService auth;
  final String email;

  @override
  State<_ResetDialog> createState() => _ResetDialogState();
}

class _ResetDialogState extends State<_ResetDialog> {
  late final _email = TextEditingController(text: widget.email);
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final bad = checkEmail(_email.text);
    if (bad != null) return setState(() => _error = bad);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.sendPasswordReset(_email.text.trim());
      if (mounted) Navigator.pop(context, true);
    } on AuthFailure catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const Key('reset-dialog'),
    title: const Text('Quên mật khẩu'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Nhập email đã đăng ký, bạn sẽ nhận được thư có đường dẫn để đặt mật khẩu mới. '
            'Nếu bạn đăng nhập bằng Google thì không cần bước này.',
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('reset-email'),
            controller: _email,
            enabled: !_busy,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: InputDecoration(labelText: 'Email', errorText: _error),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context),
        child: const Text('Hủy'),
      ),
      FilledButton(
        key: const Key('reset-send'),
        onPressed: _busy ? null : _send,
        child: const Text('Gửi thư'),
      ),
    ],
  );
}

/// Hỏi lại trước khi xóa tài khoản; tài khoản email phải nhập mật khẩu.
Future<void> confirmDeleteAccount(BuildContext context, Session session) =>
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DeleteDialog(session: session),
    );

class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog({required this.session});

  final Session session;

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  late final bool _needPassword = widget.session.account?.hasPassword ?? false;
  final _password = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_needPassword && _password.text.isEmpty) {
      return setState(() => _error = 'Nhập mật khẩu để xác nhận');
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      // Xóa xong thì app dựng lại từ đầu, hộp thoại này tự mất theo.
      await widget.session.deleteAccount(
        password: _needPassword ? _password.text : null,
      );
    } on AuthFailure catch (e) {
      error = e.message;
    } on Object catch (e) {
      debugPrint('Lỗi xóa tài khoản: $e');
      error = 'Chưa xóa được tài khoản. Thử lại nhé.';
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      key: const Key('delete-account-dialog'),
      title: const Text('Xóa tài khoản?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sẽ xóa hẳn tài khoản ${widget.session.account?.email ?? ''} cùng sổ từ, ảnh, '
              'lịch sử và kết quả ôn tập của tài khoản này trên máy. Không thể hoàn tác.',
            ),
            if (_needPassword) ...[
              const SizedBox(height: 14),
              TextField(
                key: const Key('delete-password'),
                controller: _password,
                enabled: !_busy,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Mật khẩu'),
              ),
            ] else
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text('Google sẽ hỏi lại bạn để xác nhận.'),
              ),
            if (_error case final e?)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  e,
                  key: const Key('delete-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(
          key: const Key('confirm-delete-account'),
          style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
          onPressed: _busy ? null : _delete,
          child: const Text('Xóa tài khoản'),
        ),
      ],
    ),
  );
}
