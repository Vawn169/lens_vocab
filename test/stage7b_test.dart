import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/backup.dart';
import 'package:lens_vocab/data/photo_store.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/data/sqlite_repository.dart';
import 'package:lens_vocab/state/app_state.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/memory_repository.dart';
import 'support/mock_data.dart';

void main() {
  sqfliteFfiInit();
  late Directory tmp;
  final opened = <SqliteRepository>[];
  final now = DateTime(2026, 12, 13, 20, 30);

  setUp(() => tmp = Directory.systemTemp.createTempSync('lv_s7b_'));
  tearDown(() async {
    for (final r in opened) {
      await r.close();
    }
    opened.clear();
    tmp.deleteSync(recursive: true);
  });

  /// Một "máy": database và thư mục ảnh riêng trong [name].
  Future<AppState> device(String name) async {
    final dir = Directory(p.join(tmp.path, name))..createSync();
    final repo = await SqliteRepository.open(
      databaseFactoryFfi,
      p.join(dir.path, SqliteRepository.dbName),
    );
    opened.add(repo);
    return AppState.load(
      repo: repo,
      dict: mockDictionary(),
      photos: PhotoStore(Directory(p.join(dir.path, 'photos'))),
      clock: () => now,
    );
  }

  Future<String> photo(String name, List<int> bytes) async {
    final f = File(p.join(tmp.path, name));
    await f.writeAsBytes(bytes);
    return f.path;
  }

  Future<File> backupOfOldPhone() async {
    final s = await device('old');
    s.toggleLang('fr');
    s.setDailyGoal(20);
    s.save(
      wordById('cup'),
      imagePath: await s.photos!.keep(await photo('cup.jpg', [1, 2, 3, 4])),
    );
    s.save(wordById('apple'));
    s.setFavorite(wordById('cup'), true);
    s.setNote(wordById('cup'), 'Cốc uống trà');
    s.setLearned(wordById('apple'), true);
    s.recordScan(
      'chair',
      0.9,
      candidates: [const Candidate('chair', 0.9), const Candidate('cup', 0.1)],
      imagePath: await s.photos!.keep(
        await photo('chair.png', List.filled(5000, 7)),
      ),
    );
    s.recordReview(
      wordById('cup'),
      lang: 'en',
      correct: true,
      mode: ReviewMode.listen,
    );
    s.recordReview(
      wordById('apple'),
      lang: 'fr',
      correct: false,
      mode: ReviewMode.match,
    );
    s.startHunt(['cup', 'book']);
    s.recordMatchTime(const Duration(seconds: 12));
    return s.writeBackup(Directory(p.join(tmp.path, 'out')));
  }

  group('CN 33: sao lưu / khôi phục', () {
    test('sao lưu ở máy cũ, khôi phục ở máy mới: đủ dữ liệu và ảnh', () async {
      final file = await backupOfOldPhone();
      expect(p.basename(file.path), 'lensvocab-saoluu-20261213-2030.lvbak');

      final s = await device('new');
      s.save(wordById('laptop'));
      await s.restoreBackup(await readBackupFile(file));

      expect(s.saved.map((w) => w.word.id), ['cup', 'apple']);
      final cup = s.savedOf(wordById('cup'))!;
      expect(cup.favorite, isTrue);
      expect(cup.note, 'Cốc uống trà');
      expect(s.savedOf(wordById('apple'))!.learned, isTrue);
      expect(
        s.isSaved(wordById('laptop')),
        isFalse,
        reason: 'dữ liệu cũ của máy mới bị thay',
      );
      expect(s.langs, contains('fr'));
      expect(s.dailyGoal, 20);
      expect(s.bestMatchTime, const Duration(seconds: 12));
      expect(s.reviews.map((r) => r.mode), [
        ReviewMode.listen,
        ReviewMode.match,
      ]);
      expect(s.hunt!.targets, ['cup', 'book']);
      expect(s.scans.single.candidates.map((c) => c.label), ['chair', 'cup']);

      // Ảnh được chép vào thư mục ảnh của máy mới.
      expect(s.photos!.owns(cup.imagePath!), isTrue);
      expect(await File(cup.imagePath!).readAsBytes(), [1, 2, 3, 4]);
      expect(
        (await File(s.scans.single.imagePath!).readAsBytes()).length,
        5000,
      );
      expect(s.photos!.staging.existsSync(), isFalse);

      // Mở lại app: vẫn còn.
      await s.flush();
      final again = await AppState.load(
        repo: opened.last,
        dict: mockDictionary(),
        photos: s.photos,
        clock: () => now,
      );
      expect(again.savedOf(wordById('cup'))!.note, 'Cốc uống trà');
    });

    test(
      'file không phải sao lưu, file bị cắt, file sửa bậy: báo lỗi rõ ràng',
      () async {
        final good = await (await backupOfOldPhone()).readAsBytes();
        Future<String> errorOf(List<int> bytes) async {
          final f = File(p.join(tmp.path, 'x.lvbak'));
          await f.writeAsBytes(bytes);
          try {
            await readBackupFile(f);
            return 'không lỗi';
          } on BackupException catch (e) {
            return e.message;
          }
        }

        expect(
          await errorOf('hello,world'.codeUnits),
          contains('không phải file sao lưu'),
        );
        expect(await errorOf(const []), contains('không phải file sao lưu'));
        expect(
          await errorOf(good.sublist(0, good.length - 100)),
          contains('hỏng'),
        );
        expect(await errorOf(good.sublist(0, 40)), contains('hỏng'));
        // Sửa 1 byte trong phần dữ liệu JSON.
        final bad = Uint8List.fromList(good);
        bad[60] = 0xFF;
        expect(await errorOf(bad), contains('hỏng'));
        expect(
          await errorOf([...good, 1, 2, 3]),
          contains('hỏng'),
          reason: 'thừa byte ở cuối',
        );
        try {
          await readBackupFile(File(p.join(tmp.path, 'khong-co.lvbak')));
          fail('phải lỗi');
        } on BackupException catch (e) {
          expect(e.message, 'Không mở được file đã chọn.');
        }
      },
    );

    test('file từ bản app mới hơn và dữ liệu thiếu trường thì không nhận', () {
      final base = BackupData(
        createdAt: now,
        settings: const {},
        words: const [],
        scans: const [],
        reviews: const [],
        hunts: const [],
      ).toJson();
      expect(BackupData.fromJson(base).words, isEmpty);
      expect(
        () => BackupData.fromJson({...base, 'version': backupVersion + 1}),
        throwsA(
          isA<BackupException>().having(
            (e) => e.message,
            'message',
            contains('mới hơn'),
          ),
        ),
      );
      expect(
        () => BackupData.fromJson({
          ...base,
          'words': [
            {'label': 'cup'},
          ],
        }),
        throwsA(isA<BackupException>()),
      );
      expect(
        () => BackupData.fromJson({
          ...base,
          'words': [
            {
              'label': 'cup',
              'createdAt': 1,
              'learned': false,
              'seen': 1,
              'box': 1,
              'image': '../../evil.jpg',
            },
          ],
        }),
        throwsA(isA<BackupException>()),
        reason: 'tên ảnh không được chứa đường dẫn',
      );
    });

    test(
      'ghi database lỗi giữa chừng thì dữ liệu đang có còn nguyên',
      () async {
        final file = await backupOfOldPhone();
        final repo = MemoryRepository();
        final photos = PhotoStore(Directory(p.join(tmp.path, 'mem_photos')));
        final s = await AppState.load(
          repo: repo,
          dict: mockDictionary(),
          photos: photos,
          clock: () => now,
        );
        final img = await photos.keep(await photo('mine.jpg', [9, 9]));
        s.save(wordById('laptop'), imagePath: img);
        await s.flush();

        repo.failReplace = true;
        await expectLater(
          s.restoreBackup(await readBackupFile(file)),
          throwsStateError,
        );
        expect(s.saved.map((w) => w.word.id), ['laptop']);
        expect(repo.words.keys, ['laptop']);
        expect(await File(img).readAsBytes(), [
          9,
          9,
        ], reason: 'ảnh cũ không bị xóa');
        expect(photos.staging.existsSync(), isFalse, reason: 'dọn thư mục tạm');
      },
    );
  });

  group('CN 30 + 31', () {
    test('kiểu ôn listen và match lưu được vào database', () async {
      final s = await device('a');
      s.recordReview(
        wordById('cup'),
        lang: 'ja',
        correct: true,
        mode: ReviewMode.listen,
      );
      s.recordReview(
        wordById('cup'),
        lang: 'ja',
        correct: false,
        mode: ReviewMode.match,
      );
      await s.flush();
      final reviews = await opened.last.loadReviews();
      expect(reviews.map((r) => r.mode), [ReviewMode.listen, ReviewMode.match]);
    });

    test('từ để luyện: từ đến hạn trước, đủ số từ, đều có bản dịch', () async {
      final s = await AppState.load(
        repo: MemoryRepository(),
        dict: mockDictionary(),
        clock: () => now,
      );
      s.save(wordById('cup'));
      final words = s.practiceWords(5, Random(1));
      expect(words, hasLength(5));
      expect(words.map((w) => w.id), contains('cup'));
      expect(words.map((w) => w.id).toSet(), hasLength(5));
      expect(words.every((w) => w.translated), isTrue);
    });

    test(
      'kỷ lục ghép cặp: chỉ lưu khi nhanh hơn, còn sau khi mở lại',
      () async {
        final repo = MemoryRepository();
        var s = await AppState.load(
          repo: repo,
          dict: mockDictionary(),
          clock: () => now,
        );
        expect(s.bestMatchTime, isNull);
        expect(s.recordMatchTime(const Duration(seconds: 20)), isTrue);
        expect(s.recordMatchTime(const Duration(seconds: 25)), isFalse);
        expect(s.recordMatchTime(const Duration(seconds: 15)), isTrue);
        await s.flush();
        s = await AppState.load(
          repo: repo,
          dict: mockDictionary(),
          clock: () => now,
        );
        expect(s.bestMatchTime, const Duration(seconds: 15));
        await s.clearAll();
        expect(s.bestMatchTime, isNull);
      },
    );
  });

  test(
    'Android: tắt sao lưu tự động, loại trừ toàn bộ dữ liệu cho Android 12+',
    () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(manifest, contains('android:allowBackup="false"'));
      expect(
        manifest,
        contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
      );
      final rules = File(
        'android/app/src/main/res/xml/data_extraction_rules.xml',
      ).readAsStringSync();
      for (final section in ['cloud-backup', 'device-transfer']) {
        final body = rules.split('<$section>')[1].split('</$section>')[0];
        for (final domain in [
          'root',
          'file',
          'database',
          'sharedpref',
          'external',
        ]) {
          expect(
            body,
            contains('<exclude domain="$domain" path="." />'),
            reason: '$section/$domain',
          );
        }
      }
    },
  );
}
