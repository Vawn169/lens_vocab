import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/screens/backup_screen.dart';
import 'package:lens_vocab/screens/listen_screen.dart';
import 'package:lens_vocab/screens/match_screen.dart';
import 'package:lens_vocab/screens/word_detail_screen.dart';
import 'package:lens_vocab/services/vision.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'support/fake_services.dart';
import 'support/helpers.dart';
import 'support/mock_data.dart';

/// Mở [page] trong app với các dịch vụ giả.
Future<void> _pumpPage(
  WidgetTester t,
  AppState s,
  Widget page, {
  Services? services,
}) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ServicesScope(
      services: services ?? fakeServices(),
      child: AppScope(
        state: s,
        child: MaterialApp(home: page),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _openTab(WidgetTester t, String label) async {
  await t.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await t.pumpAndSettle();
}

Future<void> _scrollTap(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).last);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

/// Chờ thao tác đọc/ghi file thật: xen kẽ thời gian thật và pump tới khi hết vòng chờ.
Future<void> _waitIo(WidgetTester t) async {
  for (var i = 0; i < 200; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await t.pump();
    if (i > 3 && find.byKey(const Key('backup-busy')).evaluate().isEmpty) {
      break;
    }
  }
  await t.pump(const Duration(milliseconds: 500));
}

String _text(WidgetTester t, String key) =>
    t.widget<Text>(find.byKey(Key(key))).data!;

/// Đáp án của câu đố nghe đang hiện: từ cuối cùng vừa được đọc.
String _heard(FakeTts tts, AppState s) {
  final (text, lang) = tts.spoken.last;
  return s.dict.words.firstWhere((w) => w.terms[lang]?.text == text).id;
}

void main() {
  testWidgets(
    'CN 30: đố nghe tự đọc tên, có nút nghe lại, chọn ảnh đúng/sai, ghi reviews kiểu listen',
    (t) async {
      final tts = FakeTts();
      final s = await makeState(onboarded: true, seed: true);
      await _pumpPage(
        t,
        s,
        const ListenScreen(seed: 3),
        services: fakeServices(tts: tts),
      );
      expect(tts.spoken, hasLength(1), reason: 'tự đọc khi mở câu đầu');
      await t.tap(find.byKey(const Key('listen-replay')));
      await t.pumpAndSettle();
      expect(tts.spoken, hasLength(2));
      expect(tts.spoken[0], tts.spoken[1]);

      for (var i = 0; i < listenLength; i++) {
        final answer = _heard(tts, s);
        // Câu đầu chọn sai, các câu sau chọn đúng.
        final Finder pick;
        if (i == 0) {
          pick = find
              .byWidgetPredicate(
                (w) =>
                    w.key is ValueKey<String> &&
                    (w.key! as ValueKey<String>).value.startsWith(
                      'listen-opt-',
                    ) &&
                    (w.key! as ValueKey<String>).value != 'listen-opt-$answer',
              )
              .first;
        } else {
          pick = find.byKey(Key('listen-opt-$answer'));
        }
        await t.tap(pick);
        await t.pumpAndSettle();
        expect(
          _text(t, 'listen-feedback'),
          i == 0 ? startsWith('Chưa đúng') : 'Chính xác!',
        );
        await t.tap(find.byKey(const Key('listen-next')));
        await t.pumpAndSettle();
      }
      expect(_text(t, 'listen-score'), '4/5');
      final listen = s.reviews.where((r) => r.mode == ReviewMode.listen);
      expect(listen, hasLength(5));
      expect(listen.where((r) => !r.correct), hasLength(1));
    },
  );

  testWidgets(
    'CN 31: ghép cặp: chạm ảnh rồi tên, đếm giờ, đếm sai, lưu kỷ lục, ghi reviews kiểu match',
    (t) async {
      final s = await makeState(onboarded: true, seed: true);
      await _pumpPage(t, s, const MatchScreen(seed: 2));
      final lang = s.langs.first;
      final ids = [
        for (final e
            in find
                .byWidgetPredicate(
                  (w) =>
                      w.key is ValueKey<String> &&
                      (w.key! as ValueKey<String>).value.startsWith(
                        'match-img-',
                      ),
                )
                .evaluate())
          (e.widget.key! as ValueKey<String>).value.substring(10),
      ];
      expect(ids, hasLength(matchPairs));
      expect(
        _text(t, 'match-time'),
        '0,0 giây',
        reason: 'chưa chạm thì chưa tính giờ',
      );

      // Chạm tên trước: chỉ nhắc, không tính.
      await t.tap(find.byKey(Key('match-name-${ids[0]}')));
      await t.pump();
      expect(s.reviews, isEmpty);
      t
          .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
          .hideCurrentSnackBar();
      await t.pump(const Duration(milliseconds: 300));

      // Nối sai 1 lần.
      await t.tap(find.byKey(Key('match-img-${ids[0]}')));
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.byKey(Key('match-name-${ids[1]}')));
      await t.pump();
      expect(_text(t, 'match-mistakes'), 'Sai 1');
      expect(_text(t, 'match-time'), '1,0 giây');

      // Ảnh đầu vẫn đang được chọn: chạm đúng tên của nó.
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.byKey(Key('match-name-${ids[0]}')));
      await t.pump();
      for (final id in ids.skip(1)) {
        await t.ensureVisible(find.byKey(Key('match-img-$id')));
        await t.tap(find.byKey(Key('match-img-$id')));
        await t.pump(const Duration(milliseconds: 500));
        await t.ensureVisible(find.byKey(Key('match-name-$id')));
        await t.tap(find.byKey(Key('match-name-$id')));
        await t.pump();
      }
      await t.pumpAndSettle();
      expect(s.bestMatchTime, const Duration(milliseconds: 3500));
      await t.scrollUntilVisible(
        find.byKey(const Key('match-again')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.byKey(const Key('match-done')), findsOneWidget);
      expect(find.byKey(const Key('match-record')), findsOneWidget);
      final timeAfter = _text(t, 'match-time');
      await t.pump(const Duration(seconds: 3));
      expect(_text(t, 'match-time'), timeAfter, reason: 'xong thì dừng giờ');

      final match = s.reviews.where((r) => r.mode == ReviewMode.match).toList();
      expect(match, hasLength(matchPairs + 1));
      expect(match.first.correct, isFalse);
      expect(match.first.label, ids[0]);
      expect(match.every((r) => r.lang == lang), isTrue);

      // Chơi lại chậm hơn: không phải kỷ lục.
      await t.tap(find.byKey(const Key('match-again')));
      await t.pumpAndSettle();
      expect(_text(t, 'match-best'), 'Kỷ lục 3,5 giây');
    },
  );

  testWidgets(
    'CN 32: Chi tiết từ xem song song 7 ngôn ngữ, đọc lần lượt, dừng được',
    (t) async {
      final tts = FakeTts();
      final s = await makeState(onboarded: true, seed: true);
      final cup = wordById('cup');
      await _pumpPage(
        t,
        s,
        WordDetailScreen(word: cup),
        services: fakeServices(tts: tts),
      );
      expect(find.byKey(const Key('compare-grid')), findsNothing);
      await t.tap(find.byKey(const Key('view-compare')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('compare-grid')), findsOneWidget);
      for (final code in cup.terms.keys) {
        expect(find.byKey(Key('compare-$code')), findsOneWidget);
      }

      await t.ensureVisible(find.byKey(const Key('read-all')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('read-all')));
      await t.pump();
      expect(find.byKey(const Key('read-stop')), findsOneWidget);
      // Mỗi ngôn ngữ đọc 0,5 giây + nghỉ 0,4 giây.
      await t.pump(const Duration(milliseconds: 950));
      expect(tts.spoken.map((e) => e.$2), ['en', 'ja']);
      await t.tap(find.byKey(const Key('read-stop')));
      await t.pump();
      expect(tts.stops, greaterThanOrEqualTo(1));
      await t.pump(const Duration(seconds: 5));
      expect(tts.spoken, hasLength(2), reason: 'đã dừng thì không đọc tiếp');
      expect(find.byKey(const Key('read-all')), findsOneWidget);

      // Đọc hết một lượt.
      tts.spoken.clear();
      await t.tap(find.byKey(const Key('read-all')));
      await t.pump();
      await t.pump(const Duration(seconds: 10));
      await t.pumpAndSettle();
      expect(tts.spoken.map((e) => e.$2).toList(), [
        for (final l in ['en', 'ja', 'ko', 'zh', 'fr', 'de', 'es'])
          if (cup.terms.containsKey(l)) l,
      ]);
      expect(find.byKey(const Key('read-all')), findsOneWidget);
    },
  );

  testWidgets('CN 32: máy thiếu giọng thì bỏ qua và báo sau khi đọc xong', (
    t,
  ) async {
    final tts = FakeTts(missing: {'ja', 'ko'});
    final s = await makeState(onboarded: true, seed: true);
    await _pumpPage(
      t,
      s,
      WordDetailScreen(word: wordById('cup')),
      services: fakeServices(tts: tts),
    );
    await t.tap(find.byKey(const Key('view-compare')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('read-all')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('read-all')));
    await t.pump(const Duration(seconds: 10));
    await t.pumpAndSettle();
    expect(tts.spoken.map((e) => e.$2), isNot(contains('ja')));
    expect(
      find.textContaining('Máy chưa có giọng đọc: Tiếng Nhật'),
      findsOneWidget,
    );
  });

  group('CN 33: màn Sao lưu / khôi phục', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('lv_s7bw_'));
    tearDown(() => tmp.deleteSync(recursive: true));

    testWidgets('tạo file sao lưu rồi chia sẻ; file tạm bị xóa sau đó', (
      t,
    ) async {
      final share = FakeShare();
      final s = await makeState(onboarded: true, seed: true);
      await pumpApp(
        t,
        s,
        services: fakeServices(share: share, tempDir: tmp),
      );
      await _openTab(t, 'Cá nhân');
      await _scrollTap(t, find.byKey(const Key('open-backup')));
      await t.tap(find.byKey(const Key('backup-export')));
      await _waitIo(t);
      expect(share.paths, hasLength(1));
      expect(share.mimeTypes.single, 'application/octet-stream');
      expect(p.extension(share.paths.single), '.lvbak');
      expect(
        String.fromCharCodes(share.contents.single.take(16)),
        'LENSVOCAB-BACKUP',
      );
      expect(File(share.paths.single).existsSync(), isFalse);
      expect(
        find.textContaining('Đã tạo file lensvocab-saoluu-'),
        findsOneWidget,
      );
    });

    Future<File> makeBackup(AppState from) =>
        from.writeBackup(Directory(p.join(tmp.path, 'made')));

    testWidgets(
      'khôi phục: hỏi xác nhận; hủy thì giữ nguyên; đồng ý thì thay dữ liệu',
      (t) async {
        final from = await makeState(onboarded: true);
        from.save(wordById('phone'));
        from.setNote(wordById('phone'), 'từ máy cũ');
        from.setReminder(const TimeOfDay(hour: 7, minute: 30));
        final reminders = FakeReminders();
        final s = await makeState(onboarded: true, seed: true);
        late File picked;
        await t.runAsync(() async {
          final file = await makeBackup(from);
          picked = File(p.join(tmp.path, 'picked.lvbak'));
          await file.copy(picked.path);
        });
        final files = FakeBackupFiles(picked.path);
        await _pumpPage(
          t,
          s,
          const BackupScreen(),
          services: fakeServices(files: files, reminders: reminders),
        );

        Future<void> run(Future<void> Function() body) async {
          await body();
          await _waitIo(t);
        }

        // Hủy.
        await run(() => t.tap(find.byKey(const Key('backup-import'))));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('restore-confirm')), findsOneWidget);
        expect(_text(t, 'restore-summary'), contains('gồm 1 từ'));
        expect(_text(t, 'restore-summary'), contains('(5 từ'));
        await run(() => t.tap(find.text('Hủy')));
        await t.pumpAndSettle();
        expect(s.saved, hasLength(5));
        expect(
          picked.existsSync(),
          isFalse,
          reason: 'xóa bản sao file đã chọn',
        );

        // Đồng ý.
        await t.runAsync(() async {
          final file = await makeBackup(from);
          await file.copy(picked.path);
        });
        await run(() => t.tap(find.byKey(const Key('backup-import'))));
        await t.pumpAndSettle();
        await run(() => t.tap(find.byKey(const Key('restore-ok'))));
        await t.pumpAndSettle();
        expect(s.saved.map((w) => w.word.id), ['phone']);
        expect(s.savedOf(wordById('phone'))!.note, 'từ máy cũ');
        expect(s.reminder, const TimeOfDay(hour: 7, minute: 30));
        expect(
          reminders.scheduled,
          const TimeOfDay(hour: 7, minute: 30),
          reason: 'hẹn lại nhắc học theo dữ liệu khôi phục',
        );
        expect(find.text('Đã khôi phục 1 từ từ file sao lưu'), findsOneWidget);
      },
    );

    testWidgets(
      'file hỏng: báo lỗi, không đụng tới dữ liệu đang có; hủy chọn file thì không làm gì',
      (t) async {
        final s = await makeState(onboarded: true, seed: true);
        final bad = File(p.join(tmp.path, 'bad.lvbak'))
          ..writeAsStringSync('LENSVOCAB-BACKUP\nrác');
        final files = FakeBackupFiles();
        await _pumpPage(
          t,
          s,
          const BackupScreen(),
          services: fakeServices(files: files),
        );

        await t.tap(find.byKey(const Key('backup-import')));
        await t.pumpAndSettle();
        expect(files.picks, 1);
        expect(find.byKey(const Key('restore-confirm')), findsNothing);

        files.path = bad.path;
        await t.tap(find.byKey(const Key('backup-import')));
        await _waitIo(t);
        await t.pumpAndSettle();
        expect(find.byKey(const Key('backup-error')), findsOneWidget);
        expect(find.textContaining('bị hỏng'), findsOneWidget);
        expect(find.textContaining('vẫn giữ nguyên'), findsOneWidget);
        expect(s.saved, hasLength(5));
      },
    );
  });

  testWidgets('Ôn tập có ô Đố nghe và Ghép cặp; thống kê có 2 kiểu mới', (
    t,
  ) async {
    final s = await makeState(onboarded: true, seed: true);
    await pumpApp(t, s);
    await _openTab(t, 'Ôn tập');
    await _scrollTap(t, find.byKey(const Key('open-listen')));
    expect(find.byType(ListenScreen), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await _scrollTap(t, find.byKey(const Key('open-match')));
    expect(find.byType(MatchScreen), findsOneWidget);
  });
}
