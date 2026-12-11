import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/data/repository.dart';
import 'package:lens_vocab/data/review.dart';
import 'package:lens_vocab/services/reminders.dart';
import 'package:material_ui/material_ui.dart';

import 'support/mock_data.dart';

void main() {
  group('CN 20: hộp Leitner', () {
    final now = DateTime(2026, 12, 11, 20, 15);

    test(
      'đúng thì lên hộp, hạn ôn là 0 giờ của ngày theo khoảng cách hộp mới',
      () {
        expect(Leitner.next(1, true, now), (2, DateTime(2026, 12, 12)));
        expect(Leitner.next(2, true, now), (3, DateTime(2026, 12, 14)));
        expect(Leitner.next(3, true, now), (4, DateTime(2026, 12, 18)));
        expect(Leitner.next(4, true, now), (5, DateTime(2026, 12, 25)));
        expect(Leitner.next(5, true, now), (
          5,
          DateTime(2026, 12, 25),
        ), reason: 'hộp 5 là cao nhất');
      },
    );

    test('sai thì về hộp 1 và đến hạn ngay', () {
      final (box, due) = Leitner.next(4, false, now);
      expect(box, 1);
      expect(due, now);
      expect(
        Leitner.isDue(
          WordRecord(label: 'cup', createdAt: now, box: 1, dueAt: due),
          now,
        ),
        isTrue,
      );
    });

    test('từ chưa ôn lần nào là đến hạn; hạn ở tương lai thì chưa', () {
      expect(
        Leitner.isDue(WordRecord(label: 'cup', createdAt: now), now),
        isTrue,
      );
      expect(
        Leitner.isDue(
          WordRecord(
            label: 'cup',
            createdAt: now,
            dueAt: DateTime(2026, 12, 12),
          ),
          now,
        ),
        isFalse,
      );
      expect(
        Leitner.isDue(
          WordRecord(
            label: 'cup',
            createdAt: now,
            dueAt: DateTime(2026, 12, 12),
          ),
          DateTime(2026, 12, 12),
        ),
        isTrue,
      );
    });
  });

  group('CN 22: săn đồ vật', () {
    test('chọn 5 đồ vật khác nhau, ưu tiên đồ trong nhà', () {
      for (var seed = 0; seed < 20; seed++) {
        final targets = pickHuntTargets(mockDictionary(), Random(seed));
        expect(targets.length, huntSize);
        expect(targets.toSet().length, huntSize);
        expect(
          targets,
          isNot(contains('plant')),
          reason: 'cây cảnh thuộc chủ đề "Khác", còn đủ đồ trong nhà',
        );
      }
    });

    test('đối chiếu nhãn không phân biệt hoa thường, bỏ qua đồ đã tìm', () {
      const cands = [
        Candidate('Cup', 0.9),
        Candidate('Chair', 0.5),
        Candidate('Table', 0.4),
      ];
      expect(huntMatches(['cup', 'chair', 'book'], [], cands), [
        'cup',
        'chair',
      ]);
      expect(huntMatches(['cup', 'chair', 'book'], ['Chair'], cands), ['cup']);
      expect(huntMatches(['book'], [], cands), isEmpty);
    });
  });

  group('CN 21: giờ nhắc học', () {
    test('chưa tới giờ thì nhắc hôm nay, đã qua thì nhắc ngày mai', () {
      const t = TimeOfDay(hour: 20, minute: 0);
      expect(
        nextReminder(t, DateTime(2026, 12, 11, 7, 30)),
        DateTime(2026, 12, 11, 20).toUtc(),
      );
      expect(
        nextReminder(t, DateTime(2026, 12, 11, 20, 0)),
        DateTime(2026, 12, 12, 20).toUtc(),
      );
      expect(
        nextReminder(t, DateTime(2026, 12, 31, 21)),
        DateTime(2027, 1, 1, 20).toUtc(),
      );
      expect(nextReminder(t, DateTime(2026, 12, 11, 7)).isUtc, isTrue);
    });
  });
}
