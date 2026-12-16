import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

/// API level của Android, null nếu không hỏi được (không phải Android, hoặc trong test).
Future<int?> androidSdkInt() async {
  try {
    return await const MethodChannel('lens_vocab/system').invokeMethod<int>('sdkInt');
  } on Object {
    return null;
  }
}

/// Một dòng ghi nguồn ảnh gói sẵn (đọc từ assets/photos/credits.json).
class PhotoCredit {
  const PhotoCredit({
    required this.id,
    required this.author,
    required this.license,
    required this.source,
  });

  final String id;
  final String author;
  final String license;
  final String source;

  static List<PhotoCredit> parse(String json) {
    final map = jsonDecode(json) as Map<String, dynamic>;
    final list = [
      for (final e in map.entries)
        PhotoCredit(
          id: e.key,
          author: (e.value['author'] as String?) ?? '',
          license: (e.value['license'] as String?) ?? '',
          source: (e.value['source'] as String?) ?? '',
        ),
    ]..sort((a, b) => a.id.toLowerCase().compareTo(b.id.toLowerCase()));
    return list;
  }
}

/// Trang "Nguồn ảnh": tác giả, giấy phép và đường dẫn gốc của từng ảnh minh họa.
class PhotoCreditsScreen extends StatefulWidget {
  const PhotoCreditsScreen({super.key, this.load});

  /// Cho phép test đưa nội dung vào; mặc định đọc từ asset.
  final Future<String> Function()? load;

  @override
  State<PhotoCreditsScreen> createState() => _PhotoCreditsScreenState();
}

class _PhotoCreditsScreenState extends State<PhotoCreditsScreen> {
  late final Future<List<PhotoCredit>> _credits = (widget.load ??
          () => rootBundle.loadString('assets/photos/credits.json'))()
      .then(PhotoCredit.parse);

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Nguồn ảnh')),
      body: FutureBuilder<List<PhotoCredit>>(
        future: _credits,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('Không đọc được danh sách nguồn ảnh.'));
          }
          final list = snap.data;
          if (list == null) return const Center(child: CircularProgressIndicator());
          return ListView.builder(
            key: const Key('photo-credits'),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            itemCount: list.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Ảnh minh họa ${list.length} từ lấy từ Wikimedia Commons, '
                    'dùng theo giấy phép tự do ghi bên dưới (CC BY, CC BY-SA, CC0, Free Art License '
                    'hoặc phạm vi công cộng). Ảnh đã được thu nhỏ và cắt vuông. '
                    'Bấm giữ một dòng để chép đường dẫn gốc.',
                    style: TextStyle(color: context.muted),
                  ),
                );
              }
              final c = list[i - 1];
              final w = state.dict.find(c.id);
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  key: Key('credit-${c.id}'),
                  leading: w == null ? null : ObjectThumb(w, size: 48, radius: 10),
                  title: Text(w == null ? c.id : '${w.vi} · ${c.id}'),
                  subtitle: Text('${c.author}\n${c.license}'),
                  isThreeLine: true,
                  onLongPress: () async {
                    await Clipboard.setData(ClipboardData(text: c.source));
                    // Android 13+ tự hiện "Đã sao chép."; báo thêm thì thành hai thông báo chồng
                    // nhau (thử máy 16/12).
                    final sdk = await androidSdkInt();
                    if (sdk != null && sdk >= 33) return;
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Đã chép đường dẫn ảnh gốc')),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
