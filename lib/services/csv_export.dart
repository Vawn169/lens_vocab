import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../data/dictionary.dart';
import '../data/language.dart';
import '../state/app_state.dart';
import 'vision.dart';

/// Dấu BOM UTF-8: Excel cần có để đọc đúng tiếng Việt và chữ Nhật/Hàn/Trung.
const csvBom = '﻿';

/// Ngôn ngữ có cột phiên âm.
const _withReading = {'en', 'ja', 'ko', 'zh'};

/// Một ô CSV theo RFC 4180: bọc ngoặc kép khi có dấu phẩy, ngoặc kép hoặc xuống dòng.
/// Ô bắt đầu bằng = + - @ được thêm dấu ' để Excel không hiểu nhầm là công thức.
String csvField(Object? value) {
  var s = value?.toString() ?? '';
  if (s.isNotEmpty && '=+-@'.contains(s[0])) s = "'$s";
  if (s.contains(RegExp(r'[",\r\n]'))) return '"${s.replaceAll('"', '""')}"';
  return s;
}

String _two(int n) => n.toString().padLeft(2, '0');

String _date(DateTime d) =>
    '${_two(d.day)}/${_two(d.month)}/${d.year} ${_two(d.hour)}:${_two(d.minute)}';

/// Tên file có ngày giờ, vd. `lensvocab_so_tu_20261211_0930.csv`.
String exportFileName(DateTime now) =>
    'lensvocab_so_tu_${now.year}${_two(now.month)}${_two(now.day)}_${_two(now.hour)}${_two(now.minute)}.csv';

/// Nội dung CSV của sổ từ (đủ 7 ngôn ngữ, phiên âm, chủ đề, câu ví dụ). Dòng kết thúc bằng CRLF.
String buildNotebookCsv(List<SavedWord> words, Dictionary dict) {
  final header = <String>['Nhãn (ML Kit)', 'Tiếng Việt', 'Chủ đề'];
  for (final l in languages) {
    header.add(l.name);
    if (_withReading.contains(l.code)) header.add('Phiên âm ${l.name}');
  }
  header.addAll([
    'Câu ví dụ (EN)',
    'Câu ví dụ (VI)',
    'Đã thuộc',
    'Số lần gặp',
    'Ngày lưu',
    'Có bản dịch',
  ]);

  final rows = <List<Object?>>[header];
  for (final s in words) {
    final w = s.word;
    final row = <Object?>[w.label, w.vi, dict.topicName(s.topic)];
    for (final l in languages) {
      final t = w.terms[l.code];
      row.add(w.translated || l.code == 'en' ? t?.text : null);
      if (_withReading.contains(l.code)) row.add(t?.reading);
    }
    row.addAll([
      w.example,
      w.exampleVi,
      s.learned ? 'Có' : 'Chưa',
      s.seen,
      _date(s.savedAt),
      w.translated ? 'Có' : 'Chưa',
    ]);
    rows.add(row);
  }
  final body = rows.map((r) => r.map(csvField).join(',')).join('\r\n');
  return '$csvBom$body\r\n';
}

class ExportResult {
  const ExportResult(this.outcome, this.fileName, this.count);

  final ShareOutcome outcome;
  final String fileName;
  final int count;
}

/// Ghi CSV vào thư mục tạm, mở bảng chia sẻ, rồi xóa file tạm (kể cả khi lỗi hoặc người dùng hủy).
Future<ExportResult> exportNotebook({
  required List<SavedWord> words,
  required Dictionary dict,
  required ShareService share,
  required Directory tempDir,
  required DateTime now,
}) async {
  final dir = Directory(p.join(tempDir.path, 'export'));
  await dir.create(recursive: true);
  final name = exportFileName(now);
  final file = File(p.join(dir.path, name));
  try {
    await file.writeAsBytes(
      utf8.encode(buildNotebookCsv(words, dict)),
      flush: true,
    );
    final outcome = await share.shareFile(
      file.path,
      mimeType: 'text/csv',
      subject: 'Sổ từ LensVocab (${words.length} từ)',
    );
    return ExportResult(outcome, name, words.length);
  } finally {
    if (await file.exists()) await file.delete();
  }
}
