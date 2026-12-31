import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/data/user_store.dart';
import 'package:lens_vocab/data/word.dart';
import 'package:lens_vocab/services/auth.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:lens_vocab/state/session.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_auth.dart';
import 'support/mock_data.dart';

const _a = Account(uid: 'A', email: 'a@x.vn', hasPassword: true);
const _b = Account(uid: 'B', email: 'b@x.vn', hasPassword: true);

List<String> _ids(Session s) => [for (final w in s.state.saved) w.word.id]..sort();

void main() {
  group('trong bộ nhớ', () {
    late MemoryStores stores;
    late FakeAuth auth;
    final switched = <AppState>[];

    Future<Session> start() => Session.start(
      dict: mockDictionary(),
      auth: auth,
      open: stores.open,
      onSwitch: (s) async => switched.add(s),
    );

    setUp(() {
      stores = MemoryStores();
      auth = FakeAuth();
      switched.clear();
    });

    test('hai tài khoản có sổ riêng, đăng nhập lại thấy đúng từ của mình', () async {
      final s = await start();
      await s.enter(_a);
      s.state.save(s.dict.lookup('apple'));
      await s.leave();
      expect(_ids(s), isEmpty);
      await s.enter(_b);
      expect(_ids(s), isEmpty);
      s.state.save(s.dict.lookup('chair'));
      await s.leave();
      await s.enter(_a);
      expect(_ids(s), ['apple']);
      await s.leave();
      await s.enter(_b);
      expect(_ids(s), ['chair']);
      expect(switched, hasLength(7));
    });

    test('mở lại app khi đang đăng nhập: vào thẳng sổ của tài khoản', () async {
      stores.of('A').words['book'] = WordRecord(
        label: 'book',
        createdAt: DateTime(2026),
      );
      auth.current = _a;
      final s = await start();
      expect(s.account?.uid, 'A');
      expect(_ids(s), ['book']);
    });

    test('từ có sẵn: đồng ý chuyển thì sang tài khoản và sổ cũ trống', () async {
      final s = await start();
      s.state.finishOnboarding();
      s.state.setCloudConsent(true);
      s.state.save(s.dict.lookup('apple'));
      s.state.recordScan('apple', 0.9);
      int? asked;
      await s.enter(_a, askMove: (n) async {
        asked = n;
        return true;
      });
      expect(asked, 1);
      expect(_ids(s), ['apple']);
      expect(s.state.scans, hasLength(1));
      expect(s.state.cloudConsent, isTrue);
      await s.leave();
      expect(_ids(s), isEmpty);
      expect(s.state.scans, isEmpty);
      expect(s.state.onboarded, isTrue);
      expect(s.state.cloudConsent, isNull);
    });

    test('không chuyển thì từ cũ còn nguyên ở sổ chưa đăng nhập', () async {
      final s = await start();
      s.state.save(s.dict.lookup('apple'));
      await s.enter(_a, askMove: (_) async => false);
      expect(_ids(s), isEmpty);
      await s.leave();
      expect(_ids(s), ['apple']);
    });

    test('tài khoản đã có từ: từ chối thì không trộn, lần sau hỏi lại', () async {
      stores.of('A').words['book'] = WordRecord(
        label: 'book',
        createdAt: DateTime(2026),
      );
      final s = await start();
      s.state.save(s.dict.lookup('apple'));
      var asked = 0;
      Future<bool> no(int n) async {
        asked++;
        return false;
      }

      await s.enter(_a, askMove: no);
      expect(_ids(s), ['book']);
      await s.leave();
      await s.enter(_a, askMove: no);
      expect(_ids(s), ['book']);
      expect(asked, 2);
      expect(stores.of(null).words.keys, ['apple']);
    });

    test('tài khoản đã có từ: đồng ý thì gộp, giữ cài đặt và bản từ của tài khoản', () async {
      final s = await start();
      await s.enter(_a);
      s.state
        ..setDarkMode(true)
        ..setCloudConsent(false)
        ..save(s.dict.lookup('book'))
        ..save(s.dict.lookup('chair'))
        ..recordScan('book', 0.8);
      s.state.setNote(s.dict.lookup('chair'), 'của tài khoản');
      await s.leave();

      s.state
        ..setDarkMode(false)
        ..setCloudConsent(true)
        ..addAiWord(
          Word.fromJson('zzgadget', mockDictionary().find('apple')!.toJson()),
        )
        ..save(s.dict.lookup('zzgadget'))
        ..save(s.dict.lookup('chair'))
        ..recordScan('chair', 0.9);
      await s.enter(_a, askMove: (_) async => true);
      expect(_ids(s), ['book', 'chair', 'zzgadget']);
      expect(s.dict.find('zzgadget'), isNotNull);
      expect(s.state.scans.map((e) => e.label), unorderedEquals(['book', 'chair']));
      expect(s.state.darkMode, isTrue);
      expect(s.state.cloudConsent, isFalse);
      await s.state.flush();
      expect(stores.of('A').words['chair']!.note, 'của tài khoản');
      expect(stores.of(null).words, isEmpty);
    });

    test('gộp lỗi giữa chừng: sổ cũ và sổ tài khoản đều còn nguyên', () async {
      stores.of('A').words['book'] = WordRecord(
        label: 'book',
        createdAt: DateTime(2026),
      );
      stores.of('A').failReplace = true;
      final s = await start();
      s.state.save(s.dict.lookup('apple'));
      await expectLater(
        s.enter(_a, askMove: (_) async => true),
        throwsStateError,
      );
      expect(s.account, isNull);
      expect(_ids(s), ['apple']);
      expect(stores.of('A').words.keys, ['book']);
    });

    test('tài khoản mới giữ cài đặt máy nhưng phải hỏi lại đồng ý gửi ảnh', () async {
      final s = await start();
      s.state
        ..finishOnboarding()
        ..setDarkMode(true)
        ..setCloudConsent(true);
      await s.enter(_a);
      expect(s.state.onboarded, isTrue);
      expect(s.state.darkMode, isTrue);
      expect(s.state.cloudConsent, isNull);
    });

    test('từ Gemini tạo của người này không lộ sang người khác', () async {
      final s = await start();
      await s.enter(_a);
      s.state.addAiWord(
        Word.fromJson('zzgadget', mockDictionary().find('apple')!.toJson()),
      );
      expect(s.dict.find('zzgadget'), isNotNull);
      await s.leave();
      expect(s.dict.find('zzgadget'), isNull);
      expect(s.dict.find('apple'), isNotNull);
      await s.enter(_a);
      expect(s.dict.find('zzgadget'), isNotNull);
    });

    test('không mở được sổ của tài khoản: sổ đang dùng giữ nguyên', () async {
      final s = await start();
      s.state.save(s.dict.lookup('apple'));
      stores.failOpen = true;
      await expectLater(s.enter(_a), throwsStateError);
      expect(s.account, isNull);
      expect(_ids(s), ['apple']);
    });

    test('xóa tài khoản: xóa dữ liệu của nó, giữ của người khác; sai mật khẩu thì không xóa', () async {
      auth.users['a@x.vn'] = 'dung-mat-khau';
      final s = await start();
      s.state.save(s.dict.lookup('chair'));
      final a = await auth.signInWithEmail('a@x.vn', 'dung-mat-khau');
      await s.enter(a);
      s.state.save(s.dict.lookup('apple'));
      await expectLater(
        s.deleteAccount(password: 'sai'),
        throwsA(isA<AuthFailure>()),
      );
      expect(_ids(s), ['apple']);
      expect(stores.destroyed, isEmpty);
      expect(await s.deleteAccount(password: 'dung-mat-khau'), isTrue);
      expect(stores.destroyed, [a.uid]);
      expect(s.account, isNull);
      expect(_ids(s), ['chair']);
    });
  });

  group('SQLite và ảnh thật', () {
    sqfliteFfiInit();
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('lv_session_'));
    tearDown(() => tmp.deleteSync(recursive: true));

    Future<UserStore> open(String? uid) => openUserStore(
      uid,
      factory: databaseFactoryFfi,
      databaseDir: tmp.path,
      documentsDir: tmp.path,
    );

    test('chưa đăng nhập dùng đúng file của bản cũ', () async {
      final s = await open(null);
      expect(File(p.join(tmp.path, 'lens_vocab.db')).existsSync(), isTrue);
      expect(s.photos!.dir.path, p.join(tmp.path, 'photos'));
      await s.close();
    });

    test('mã tài khoản khác nhau không trùng file', () {
      expect(storeKey('a/b'), isNot(storeKey('a_b')));
      expect(storeKey('a/b'), isNot(contains('/')));
    });

    test('chuyển từ kèm ảnh, rồi xóa tài khoản thì mất cả database và ảnh', () async {
      final auth = FakeAuth(users: {'a@x.vn': 'mat-khau-1'});
      final s = await Session.start(dict: mockDictionary(), auth: auth, open: open);
      final src = File(p.join(tmp.path, 'chup.jpg'))..writeAsBytesSync([1, 2, 3]);
      final kept = await s.state.photos!.keep(src.path);
      s.state.save(s.dict.lookup('apple'), imagePath: kept);
      final a = await auth.signInWithEmail('a@x.vn', 'mat-khau-1');
      await s.enter(a, askMove: (_) async => true);

      final moved = s.state.saved.single.imagePath!;
      expect(moved, isNot(kept));
      expect(File(moved).readAsBytesSync(), [1, 2, 3]);
      expect(File(kept).existsSync(), isFalse);

      final db = File(p.join(tmp.path, 'lens_vocab_${storeKey(a.uid)}.db'));
      expect(db.existsSync(), isTrue);
      expect(await s.deleteAccount(password: 'mat-khau-1'), isTrue);
      expect(db.existsSync(), isFalse);
      expect(File(moved).existsSync(), isFalse);
      expect(s.state.saved, isEmpty);
      await s.state.flush();
      await (s.state.repo as dynamic).close();
    });
  });
}
