import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/challenge.dart';
import 'package:lens_vocab/data/daily.dart';
import 'package:lens_vocab/data/dictionary.dart';
import 'package:lens_vocab/data/photos.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:lens_vocab/widgets/celebrate.dart';
import 'package:lens_vocab/widgets/common.dart';
import 'package:material_ui/material_ui.dart';

import 'support/helpers.dart';
import 'support/memory_repository.dart';

void main() {
  final now = DateTime(2026, 12, 16, 15);
  final yesterday = now.subtract(const Duration(days: 1));

  group('Ảnh thật gói sẵn', () {
    final dict = Dictionary.fromJsonString(
      File('assets/data/tu_dien.json').readAsStringSync(),
    );
    final credits =
        jsonDecode(File('assets/photos/credits.json').readAsStringSync()) as Map<String, dynamic>;

    test('mỗi từ trong từ điển có đúng một ảnh, tệp có thật và là JPEG', () {
      expect(bundledPhotoIds, {for (final w in dict.words) w.id});
      for (final id in bundledPhotoIds) {
        final f = File(bundledPhoto(id)!);
        expect(f.existsSync(), isTrue, reason: id);
        final head = f.openSync()..setPositionSync(0);
        final b = head.readSync(2);
        head.closeSync();
        expect(b, [0xFF, 0xD8], reason: '$id không phải JPEG');
      }
      expect(bundledPhoto('Không có từ này'), isNull);
      expect(photoSlug('Electric fan'), 'electric_fan');
    });

    test('mỗi ảnh có ghi tác giả, giấy phép tự do (không GFDL) và nguồn Commons', () {
      expect(credits.keys.toSet(), bundledPhotoIds);
      final free = RegExp(
        r'^(CC0|Public domain|CC BY(-SA)? [0-9.]+( [a-z]{2})?|FAL|Attribution|Copyrighted free use)$',
      );
      for (final e in credits.entries) {
        final c = e.value as Map<String, dynamic>;
        expect(c['f'], '${photoSlug(e.key)}.jpg', reason: e.key);
        expect((c['author'] as String).trim(), isNotEmpty, reason: e.key);
        expect(free.hasMatch(c['license'] as String), isTrue, reason: '${e.key}: ${c['license']}');
        expect(c['source'] as String, startsWith('https://commons.wikimedia.org/wiki/File:'));
      }
    });

    test('tổng dung lượng ảnh dưới 9 MB', () {
      var total = 0;
      for (final id in bundledPhotoIds) {
        total += File(bundledPhoto(id)!).lengthSync();
      }
      expect(total, lessThan(9 * 1024 * 1024));
    });

    testWidgets('ô hình đồ vật dùng ảnh thật khi chưa có ảnh chụp, từ lạ thì dùng emoji', (t) async {
      final cup = dict.find('Cup')!;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                ObjectThumb(cup, size: 64),
                ObjectThumb(
                  dict.lookup('Một thứ lạ'),
                  key: const Key('unknown-thumb'),
                  size: 64,
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.byKey(const Key('photo-Cup')), findsOneWidget);
      final img = t.widget<Image>(find.byKey(const Key('photo-Cup')));
      expect((img.image as ResizeImage).imageProvider, isA<AssetImage>());
      expect(
        find.descendant(of: find.byKey(const Key('unknown-thumb')), matching: find.byType(Image)),
        findsNothing,
      );
    });
  });

  group('Thử thách hằng ngày', () {
    test('mỗi ngày 3 nhiệm vụ, luôn có chụp đồ vật, không trùng, cố định trong ngày', () {
      final seen = <ChallengeKind>{};
      for (var d = 0; d < 30; d++) {
        final day = DateTime(2026, 12, 1 + d, 8);
        final kinds = challengeKindsFor(day);
        expect(kinds, hasLength(3));
        expect(kinds.first, ChallengeKind.scan);
        expect(kinds.toSet(), hasLength(3));
        expect(challengeKindsFor(day.add(const Duration(hours: 12))), kinds);
        seen.addAll(kinds);
      }
      // Qua một tháng thì mọi loại nhiệm vụ đều xuất hiện.
      expect(seen, ChallengeKind.values.toSet());
    });

    test('chỉ đếm việc làm hôm nay, đúng loại', () {
      ReviewRecord r(ReviewMode m, {bool ok = true, DateTime? at}) => ReviewRecord(
        label: 'apple',
        lang: 'en',
        correct: ok,
        mode: m,
        createdAt: at ?? now,
      );
      final reviews = [
        r(ReviewMode.sentence),
        r(ReviewMode.sentence, ok: false),
        r(ReviewMode.speak),
        r(ReviewMode.hunt),
        r(ReviewMode.quiz, at: yesterday),
      ];
      final scans = [
        ScanRecord(label: 'apple', confidence: 1, createdAt: now),
        ScanRecord(label: 'book', confidence: 1, createdAt: yesterday),
      ];
      final tasks = challengeTasks(
        now: now,
        scans: scans,
        reviews: reviews,
        savedAt: [now, yesterday],
      );
      final byKind = {for (final t in tasks) t.kind: t.done};
      expect(byKind[ChallengeKind.scan], 1);
      // Kiểm tra cả 6 loại bằng cách đếm trực tiếp từng loại.
      int count(ChallengeKind k) => challengeTasks(
        now: now,
        scans: scans,
        reviews: reviews,
        savedAt: [now, yesterday],
      ).firstWhere((t) => t.kind == k, orElse: () => ChallengeTask(k, -1)).done;
      for (final k in challengeKindsFor(now)) {
        final want = switch (k) {
          ChallengeKind.scan => 1,
          ChallengeKind.review => 4,
          ChallengeKind.correct => 2, // câu sai và săn đồ vật không tính
          ChallengeKind.sentence => 2,
          ChallengeKind.speak => 1,
          ChallengeKind.save => 1,
        };
        expect(count(k), want, reason: k.name);
      }
      expect(const ChallengeTask(ChallengeKind.scan, 5).progress, 1);
      expect(const ChallengeTask(ChallengeKind.scan, 5).complete, isTrue);
      expect(ChallengeKind.review.title, 'Ôn tập 10 lượt');
    });

    Future<MemoryRepository> fullDay() async {
      final repo = MemoryRepository();
      for (var i = 0; i < 3; i++) {
        repo.scans.add(ScanRecord(label: 'apple', confidence: 1, createdAt: now));
      }
      repo.words['apple'] = WordRecord(label: 'apple', createdAt: now);
      repo.words['book'] = WordRecord(label: 'book', createdAt: now);
      ReviewRecord r(ReviewMode m) =>
          ReviewRecord(label: 'apple', lang: 'en', correct: true, mode: m, createdAt: now);
      repo.reviews
        ..addAll(List.generate(5, (_) => r(ReviewMode.sentence)))
        ..addAll(List.generate(3, (_) => r(ReviewMode.speak)))
        ..addAll(List.generate(2, (_) => r(ReviewMode.quiz)));
      return repo;
    }

    test('chúc mừng hoàn thành thử thách và mục tiêu ôn, mỗi thứ một lần mỗi ngày', () async {
      final repo = await fullDay();
      final s = await makeState(onboarded: true, repo: repo, now: now);
      expect(s.challengeToday().every((t) => t.complete), isTrue);
      expect(s.reviewsToday(), greaterThanOrEqualTo(defaultDailyGoal));
      expect(s.takeCelebration(), contains('thử thách'));
      expect(s.takeCelebration(), contains('mục tiêu'));
      expect(s.takeCelebration(), isNull);
      await Future<void>.delayed(Duration.zero);
      expect(repo.settings[SettingKeys.challengeDone], dayKey(now));
      expect(repo.settings[SettingKeys.goalDone], dayKey(now));

      // Mở lại app trong ngày: không chúc lại.
      final again = await makeState(onboarded: true, repo: repo, now: now);
      expect(again.takeCelebration(), isNull);
      // Sang ngày mới: chưa làm gì thì không có gì để chúc.
      final next = await makeState(
        onboarded: true,
        repo: repo,
        now: now.add(const Duration(days: 1)),
      );
      expect(next.takeCelebration(), isNull);
    });

    testWidgets('Trang chủ hiện thẻ thử thách 3 nhiệm vụ', (t) async {
      final s = await makeState(onboarded: true, now: now);
      await pumpApp(t, s);
      expect(find.byKey(const Key('challenge-card')), findsOneWidget);
      for (final k in challengeKindsFor(now)) {
        expect(find.byKey(Key('challenge-${k.name}')), findsOneWidget, reason: k.name);
        expect(find.text(k.title), findsOneWidget);
      }
    });

    testWidgets('đạt mục tiêu ôn trong app thì bắn pháo giấy kèm lời chúc', (t) async {
      final s = await makeState(onboarded: true, now: now);
      await pumpApp(t, s);
      final w = s.dict.words.first;
      for (var i = 0; i < defaultDailyGoal; i++) {
        s.recordReview(w, lang: 'en', correct: true, mode: ReviewMode.quiz);
      }
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('celebration')), findsOneWidget);
      expect(find.text('Đạt mục tiêu ôn tập hôm nay! 🔥'), findsOneWidget);
      expect(find.byType(Confetti), findsOneWidget);
      // Pháo giấy tự biến mất, không chặn thao tác.
      await t.pump(const Duration(seconds: 3));
      await t.pump();
      expect(find.byType(Confetti), findsNothing);
    });
  });

  testWidgets('tắt hiệu ứng (giảm chuyển động) thì chỉ hiện lời chúc, không có pháo giấy', (
    t,
  ) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => celebrate(context, 'Giỏi quá'),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('go'));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('Giỏi quá'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(Confetti), matching: find.byType(CustomPaint)),
      findsNothing,
    );
    await t.pump(const Duration(seconds: 3));
    await t.pump();
    expect(find.text('Giỏi quá'), findsNothing);
  });

  testWidgets('trang Nguồn ảnh mở từ Cá nhân và liệt kê từng ảnh', (t) async {
    final s = await makeState(onboarded: true);
    await pumpApp(t, s);
    await t.tap(
      find.descendant(of: find.byType(NavigationBar), matching: find.text('Cá nhân')),
    );
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.byKey(const Key('open-photo-credits')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-photo-credits')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('photo-credits')), findsOneWidget);
    expect(find.textContaining('Wikimedia Commons'), findsOneWidget);
    expect(find.byKey(const Key('credit-Airplane')), findsOneWidget);
  });
}
