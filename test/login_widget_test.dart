import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/app.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/screens/onboarding_screen.dart';
import 'package:lens_vocab/services/auth.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:lens_vocab/state/session.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_auth.dart';
import 'support/fake_services.dart';
import 'support/helpers.dart';
import 'support/mock_data.dart';

Future<void> _tap(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> _type(WidgetTester t, String key, String text) =>
    t.enterText(find.byKey(Key(key)), text);

Future<void> _openProfile(WidgetTester t) async {
  await t.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('Cá nhân'),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _scrollTo(WidgetTester t, String key) async {
  await t.scrollUntilVisible(
    find.byKey(Key(key)),
    300,
    scrollable: find.byType(Scrollable).last,
  );
  await t.pumpAndSettle();
}

Future<Session> _pump(
  WidgetTester t,
  FakeAuth auth,
  MemoryStores stores, {
  bool onboarded = true,
}) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  if (onboarded) stores.of(null).settings[SettingKeys.onboarded] = '1';
  final s = await Session.start(
    dict: mockDictionary(),
    auth: auth,
    open: stores.open,
  );
  await t.pumpWidget(SessionApp(session: s, services: fakeServices()));
  await t.pumpAndSettle();
  return s;
}

void main() {
  testWidgets('mới cài: phải đăng nhập trước, rồi mới tới giới thiệu', (t) async {
    final stores = MemoryStores();
    final s = await _pump(t, FakeAuth(), stores, onboarded: false);
    expect(find.byKey(const Key('login')), findsOneWidget);
    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.byType(BackButton), findsNothing);
    await _tap(t, 'login-privacy');
    expect(find.byKey(const Key('privacy')), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await _tap(t, 'login-google');
    expect(s.account?.uid, 'g1');
    expect(find.byType(OnboardingScreen), findsOneWidget);
  });

  testWidgets('đang đăng nhập: mở app vào thẳng, không hỏi lại', (t) async {
    final stores = MemoryStores();
    stores.of('g1').settings[SettingKeys.onboarded] = '1';
    await _pump(
      t,
      FakeAuth(current: const Account(uid: 'g1', email: 'g@x.vn')),
      stores,
    );
    expect(find.byKey(const Key('login')), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('tạo tài khoản, chuyển từ cũ, đăng xuất, đăng nhập lại', (t) async {
    final auth = FakeAuth(), stores = MemoryStores();
    stores.of(null).words['apple'] = WordRecord(
      label: 'apple',
      createdAt: DateTime(2026),
    );
    final s = await _pump(t, auth, stores);
    await _tap(t, 'login-toggle');
    await _type(t, 'login-email', ' moi@x.vn ');
    await _type(t, 'login-password', 'ngan');
    await _tap(t, 'login-submit');
    expect(find.text('Mật khẩu cần ít nhất 8 ký tự'), findsOneWidget);
    expect(auth.users, isEmpty);

    await _type(t, 'login-password', 'mat-khau-1');
    await t.ensureVisible(find.byKey(const Key('login-submit')));
    await t.tap(find.byKey(const Key('login-submit')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('ask-move')), findsOneWidget);
    await t.tap(find.byKey(const Key('move-yes')));
    await t.pumpAndSettle();
    expect(s.account?.email, 'moi@x.vn');
    expect(s.state.saved.single.word.id, 'apple');
    expect(find.byKey(const Key('login')), findsNothing);

    await _openProfile(t);
    expect(find.text('moi@x.vn'), findsOneWidget);
    await _scrollTo(t, 'sign-out');
    await _tap(t, 'sign-out');
    expect(s.account, isNull);
    expect(s.state.saved, isEmpty);
    expect(find.byKey(const Key('login')), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    await _type(t, 'login-email', 'moi@x.vn');
    await _type(t, 'login-password', 'sai-mat-khau');
    await _tap(t, 'login-submit');
    expect(find.text('Email hoặc mật khẩu chưa đúng.'), findsOneWidget);
    await _type(t, 'login-password', 'mat-khau-1');
    await _tap(t, 'login-submit');
    expect(s.state.saved.single.word.id, 'apple');
  });

  testWidgets('Google: đóng màn chọn thì ở lại, chọn thì vào tài khoản', (t) async {
    final auth = FakeAuth()..google = null;
    final s = await _pump(t, auth, MemoryStores());
    await _tap(t, 'login-google');
    expect(s.account, isNull);
    expect(find.byKey(const Key('login-error')), findsNothing);
    auth.google = const Account(uid: 'g1', email: 'g@x.vn', name: 'Lan');
    await _tap(t, 'login-google');
    expect(s.account?.uid, 'g1');
    await _openProfile(t);
    expect(find.text('Lan'), findsOneWidget);
    expect(find.text('g@x.vn'), findsOneWidget);
  });

  testWidgets('quên mật khẩu: kiểm tra email rồi gửi thư', (t) async {
    final auth = FakeAuth();
    await _pump(t, auth, MemoryStores());
    await _tap(t, 'forgot-password');
    await _type(t, 'reset-email', 'sai');
    await _tap(t, 'reset-send');
    expect(find.text('Email chưa đúng định dạng'), findsOneWidget);
    expect(auth.resets, isEmpty);
    await _type(t, 'reset-email', 'a@x.vn');
    await _tap(t, 'reset-send');
    expect(auth.resets, ['a@x.vn']);
    expect(find.textContaining('thư đặt lại mật khẩu'), findsOneWidget);
  });

  testWidgets('không mở được sổ thì đăng xuất và báo lỗi', (t) async {
    final auth = FakeAuth(), stores = MemoryStores();
    final s = await _pump(t, auth, stores);
    stores.failOpen = true;
    await _tap(t, 'login-google');
    expect(auth.signOuts, 1);
    expect(s.account, isNull);
    expect(find.byKey(const Key('login-error')), findsOneWidget);
  });

  testWidgets('xóa tài khoản: sai mật khẩu báo lỗi, đúng thì về chưa đăng nhập', (t) async {
    final auth = FakeAuth(
      users: {'a@x.vn': 'mat-khau-1'},
      current: FakeAuth.of('a@x.vn'),
    );
    final stores = MemoryStores();
    stores.of('u-a@x.vn').settings[SettingKeys.onboarded] = '1';
    final s = await _pump(t, auth, stores);
    expect(find.byKey(const Key('login')), findsNothing);
    await _openProfile(t);
    await _scrollTo(t, 'delete-account');
    await _tap(t, 'delete-account');
    await _type(t, 'delete-password', 'sai');
    await _tap(t, 'confirm-delete-account');
    expect(find.byKey(const Key('delete-error')), findsOneWidget);
    expect(s.account, isNotNull);
    await _type(t, 'delete-password', 'mat-khau-1');
    await _tap(t, 'confirm-delete-account');
    expect(s.account, isNull);
    expect(stores.destroyed, ['u-a@x.vn']);
    expect(find.byKey(const Key('delete-account-dialog')), findsNothing);
    expect(find.byKey(const Key('login')), findsOneWidget);
  });

  testWidgets('bản không có đăng nhập: màn Cá nhân như cũ', (t) async {
    await pumpApp(t, await makeState(onboarded: true));
    await _openProfile(t);
    expect(find.text('Người học'), findsOneWidget);
  });
}
