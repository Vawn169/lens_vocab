import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'repository.dart';

/// CN 33: file sao lưu toàn bộ dữ liệu (không cần thư viện nén).
///
/// Cấu trúc file `.lvbak`:
/// - 17 byte đầu: `LENSVOCAB-BACKUP\n`.
/// - Sau đó là các mục nối tiếp nhau, mỗi mục gồm: độ dài tên (2 byte), tên (UTF-8),
///   độ dài dữ liệu (8 byte), dữ liệu. Số ghi theo kiểu big-endian.
/// - Mục đầu tiên luôn là `data.json` (sổ từ, lịch sử quét, ôn tập, săn đồ vật, cài đặt).
///   Các mục sau là ảnh, tên dạng `photos/<tên file>`.
const backupMagic = 'LENSVOCAB-BACKUP\n';
const backupFormat = 'lensvocab-backup';
const backupVersion = 1;
const backupExtension = '.lvbak';
const _dataEntry = 'data.json';
const _photoPrefix = 'photos/';

/// Giới hạn cho data.json để file hỏng (độ dài ghi sai) không làm app đọc hàng trăm MB.
const _maxDataBytes = 64 * 1024 * 1024;

final _safeName = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]{0,120}$');

/// File không đọc được. [message] hiện thẳng cho người dùng.
class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => 'BackupException: $message';
}

/// Toàn bộ dữ liệu trong một bản sao lưu. Đường dẫn ảnh trong [words] và [scans]
/// chỉ là tên file ảnh trong bản sao lưu (hoặc null).
class BackupData {
  BackupData({
    required this.createdAt,
    required this.settings,
    required this.words,
    required this.scans,
    required this.reviews,
    required this.hunts,
  });

  final DateTime createdAt;
  final Map<String, String> settings;
  final List<WordRecord> words;
  final List<ScanRecord> scans;
  final List<ReviewRecord> reviews;
  final List<HuntRecord> hunts;

  Map<String, Object?> toJson() => {
    'format': backupFormat,
    'version': backupVersion,
    'createdAt': _ms(createdAt),
    'settings': settings,
    'words': [
      for (final w in words)
        {
          'label': w.label,
          'createdAt': _ms(w.createdAt),
          'image': w.imagePath,
          'topic': w.topic,
          'learned': w.learned,
          'seen': w.seen,
          'box': w.box,
          'dueAt': w.dueAt == null ? null : _ms(w.dueAt!),
          'favorite': w.favorite,
          'note': w.note,
        },
    ],
    'scans': [
      for (final s in scans)
        {
          'label': s.label,
          'confidence': s.confidence,
          'createdAt': _ms(s.createdAt),
          'candidates': [for (final c in s.candidates) c.toJson()],
          'image': s.imagePath,
        },
    ],
    'reviews': [
      for (final r in reviews)
        {
          'label': r.label,
          'lang': r.lang,
          'correct': r.correct,
          'mode': r.mode.name,
          'createdAt': _ms(r.createdAt),
        },
    ],
    'hunts': [
      for (final h in hunts)
        {
          'targets': h.targets,
          'found': h.found,
          'score': h.score,
          'createdAt': _ms(h.createdAt),
          'finishedAt': h.finishedAt == null ? null : _ms(h.finishedAt!),
        },
    ],
  };

  /// Đọc và kiểm tra từng trường. Sai kiểu hay thiếu trường thì ném [BackupException].
  static BackupData fromJson(Object? json) {
    try {
      final j = json! as Map<String, Object?>;
      if (j['format'] != backupFormat) {
        throw const BackupException(
          'Đây không phải file sao lưu của LensVocab.',
        );
      }
      final v = j['version']! as int;
      if (v > backupVersion) {
        throw const BackupException(
          'File sao lưu được tạo từ phiên bản app mới hơn. Hãy cập nhật app rồi thử lại.',
        );
      }
      List<Map<String, Object?>> list(String k) => [
        for (final e in (j[k] ?? const []) as List) e! as Map<String, Object?>,
      ];
      String? image(Object? v) {
        if (v == null) return null;
        final s = v as String;
        if (!_safeName.hasMatch(s)) throw const FormatException('tên ảnh');
        return s;
      }

      return BackupData(
        createdAt: _dt(j['createdAt']),
        settings: {
          for (final e in (j['settings']! as Map).entries)
            e.key as String: e.value as String,
        },
        words: [
          for (final w in list('words'))
            WordRecord(
              label: w['label']! as String,
              createdAt: _dt(w['createdAt']),
              imagePath: image(w['image']),
              topic: w['topic'] as String?,
              learned: w['learned']! as bool,
              seen: w['seen']! as int,
              box: (w['box']! as int).clamp(1, 5),
              dueAt: w['dueAt'] == null ? null : _dt(w['dueAt']),
              favorite: (w['favorite'] ?? false) as bool,
              note: w['note'] as String?,
            ),
        ],
        scans: [
          for (final s in list('scans'))
            ScanRecord(
              label: s['label']! as String,
              confidence: (s['confidence']! as num).toDouble(),
              createdAt: _dt(s['createdAt']),
              candidates: [
                for (final c in s['candidates']! as List)
                  Candidate(
                    (c as Map)['label']! as String,
                    (c['conf']! as num).toDouble(),
                  ),
              ],
              imagePath: image(s['image']),
            ),
        ],
        reviews: [
          for (final r in list('reviews'))
            // Kiểu ôn lạ (từ bản app mới hơn) thì bỏ qua, giống khi đọc database.
            if (ReviewMode.values.asNameMap()[r['mode']] case final mode?)
              ReviewRecord(
                label: r['label']! as String,
                lang: r['lang']! as String,
                correct: r['correct']! as bool,
                mode: mode,
                createdAt: _dt(r['createdAt']),
              ),
        ],
        hunts: [
          for (final h in list('hunts'))
            HuntRecord(
              targets: [for (final e in h['targets']! as List) e! as String],
              found: [for (final e in h['found']! as List) e! as String],
              score: h['score']! as int,
              createdAt: _dt(h['createdAt']),
              finishedAt: h['finishedAt'] == null ? null : _dt(h['finishedAt']),
            ),
        ],
      );
    } on BackupException {
      rethrow;
    } on Object {
      throw const BackupException(
        'File sao lưu bị hỏng hoặc thiếu dữ liệu, không khôi phục được.',
      );
    }
  }

  /// Tên các ảnh mà dữ liệu dùng tới.
  Set<String> get photoNames => {
    for (final w in words) ?w.imagePath,
    for (final s in scans) ?s.imagePath,
  };
}

int _ms(DateTime d) => d.millisecondsSinceEpoch;
DateTime _dt(Object? v) => DateTime.fromMillisecondsSinceEpoch(v! as int);

/// Ghi file sao lưu: [photos] là tên ảnh → đường dẫn file ảnh trên máy.
Future<void> writeBackupFile(
  File out,
  BackupData data,
  Map<String, String> photos,
) async {
  final sink = out.openWrite();
  try {
    sink.add(ascii.encode(backupMagic));
    final json = utf8.encode(jsonEncode(data.toJson()));
    _header(sink, _dataEntry, json.length);
    sink.add(json);
    for (final e in photos.entries) {
      final f = File(e.value);
      _header(sink, '$_photoPrefix${e.key}', await f.length());
      await sink.addStream(f.openRead());
    }
    await sink.flush();
  } finally {
    await sink.close();
  }
}

void _header(IOSink sink, String name, int length) {
  final n = utf8.encode(name);
  final b = ByteData(2 + n.length + 8)..setUint16(0, n.length);
  for (var i = 0; i < n.length; i++) {
    b.setUint8(2 + i, n[i]);
  }
  b.setUint64(2 + n.length, length);
  sink.add(b.buffer.asUint8List());
}

/// Nội dung đã kiểm tra của một file sao lưu: dữ liệu và vị trí từng ảnh trong file.
class BackupContents {
  BackupContents._(this.file, this.data, this._photos);

  final File file;
  final BackupData data;
  final Map<String, (int, int)> _photos;

  /// Tên các ảnh có trong file.
  Iterable<String> get photoNames => _photos.keys;

  /// Chép ảnh [name] ra [dest].
  Future<void> extractPhoto(String name, File dest) async {
    final (offset, length) = _photos[name]!;
    await dest.parent.create(recursive: true);
    final sink = dest.openWrite();
    try {
      await sink.addStream(file.openRead(offset, offset + length));
      await sink.flush();
    } finally {
      await sink.close();
    }
  }
}

/// Đọc và kiểm tra [file]. Chưa thay đổi gì trên máy. File không hợp lệ thì ném [BackupException].
Future<BackupContents> readBackupFile(File file) async {
  const broken = BackupException(
    'File sao lưu bị hỏng hoặc không đầy đủ, không khôi phục được.',
  );
  final RandomAccessFile raf;
  try {
    raf = await file.open();
  } on FileSystemException {
    throw const BackupException('Không mở được file đã chọn.');
  }
  try {
    final size = await raf.length();
    final magic = ascii.encode(backupMagic);
    final head = await raf.read(magic.length);
    if (head.length != magic.length ||
        !List.generate(
          magic.length,
          (i) => head[i] == magic[i],
        ).every((e) => e)) {
      throw const BackupException('Đây không phải file sao lưu của LensVocab.');
    }
    var pos = magic.length;
    BackupData? data;
    final photos = <String, (int, int)>{};
    while (pos < size) {
      final lenBytes = await raf.read(2);
      if (lenBytes.length < 2) throw broken;
      final nameLen = ByteData.sublistView(lenBytes).getUint16(0);
      final nameBytes = await raf.read(nameLen);
      final sizeBytes = await raf.read(8);
      if (nameBytes.length < nameLen || sizeBytes.length < 8) throw broken;
      final String name;
      try {
        name = utf8.decode(nameBytes);
      } on FormatException {
        throw broken;
      }
      final length = ByteData.sublistView(sizeBytes).getUint64(0);
      final start = pos + 2 + nameLen + 8;
      if (length < 0 || start + length > size) throw broken;
      if (data == null) {
        if (name != _dataEntry || length > _maxDataBytes) throw broken;
        final bytes = await raf.read(length);
        if (bytes.length < length) throw broken;
        final Object? json;
        try {
          json = jsonDecode(utf8.decode(bytes));
        } on FormatException {
          throw broken;
        }
        data = BackupData.fromJson(json);
      } else {
        if (!name.startsWith(_photoPrefix)) throw broken;
        final photo = name.substring(_photoPrefix.length);
        if (!_safeName.hasMatch(photo)) throw broken;
        photos[photo] = (start, length);
      }
      pos = start + length;
      await raf.setPosition(pos);
    }
    if (data == null) throw broken;
    return BackupContents._(file, data, photos);
  } finally {
    await raf.close();
  }
}

/// Tên file sao lưu theo thời điểm tạo, ví dụ `lensvocab-saoluu-20261213-2030.lvbak`.
String backupFileName(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return 'lensvocab-saoluu-${t.year}${two(t.month)}${two(t.day)}-${two(t.hour)}${two(t.minute)}$backupExtension';
}
