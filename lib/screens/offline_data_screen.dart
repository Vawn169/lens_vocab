import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../services/translation.dart';
import '../services/vision.dart';
import '../state/app_state.dart';

enum _Pack { checking, downloaded, missing, downloading, deleting }

/// Dữ liệu ngoại tuyến: tải / xóa gói dịch của ML Kit (CN 7) và mở cài đặt giọng đọc (CN 10).
/// Gói dịch chỉ được tải khi người dùng bấm "Tải" và xác nhận.
class OfflineDataScreen extends StatefulWidget {
  const OfflineDataScreen({super.key});

  @override
  State<OfflineDataScreen> createState() => _OfflineDataScreenState();
}

class _OfflineDataScreenState extends State<OfflineDataScreen> {
  late final Services _services = ServicesScope.of(context);
  final _status = <String, _Pack>{
    for (final c in translateLangs) c: _Pack.checking,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    for (final c in translateLangs) {
      bool ok;
      try {
        ok = await _services.translator.isDownloaded(c);
      } on PlatformException catch (e) {
        debugPrint('Không kiểm tra được gói $c: $e');
        ok = false;
      }
      if (!mounted) return;
      setState(() => _status[c] = ok ? _Pack.downloaded : _Pack.missing);
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _download(String code) async {
    final name = anyLanguageOf(code).name;
    var wifiOnly = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setDialog) => AlertDialog(
          key: const Key('dl-dialog'),
          icon: const Icon(Icons.download_for_offline_rounded),
          title: Text('Tải gói $name?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Dung lượng khoảng $translateModelMb MB (ước tính theo tài liệu của Google). '
                'Nên dùng Wi-Fi để không tốn dung lượng di động. Tải xong thì dịch không cần mạng.',
              ),
              CheckboxListTile(
                key: const Key('wifi-only'),
                contentPadding: EdgeInsets.zero,
                value: wifiOnly,
                onChanged: (v) => setDialog(() => wifiOnly = v ?? true),
                title: const Text('Chỉ tải khi có Wi-Fi'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              key: const Key('dl-confirm'),
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Tải'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _status[code] = _Pack.downloading);
    var done = false;
    try {
      done = await _services.translator.download(code, wifiOnly: wifiOnly);
    } on PlatformException catch (e) {
      debugPrint('Tải gói $code lỗi: $e');
    }
    if (!mounted) return;
    setState(() => _status[code] = done ? _Pack.downloaded : _Pack.missing);
    _snack(
      done
          ? 'Đã tải gói $name'
          : 'Chưa tải được gói $name. Kiểm tra kết nối mạng rồi thử lại.',
    );
  }

  Future<void> _delete(String code) async {
    final name = anyLanguageOf(code).name;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        key: const Key('del-dialog'),
        title: Text('Xóa gói $name?'),
        content: Text(
          'Muốn dịch lại thì phải tải lại (khoảng $translateModelMb MB).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            key: const Key('del-confirm'),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _status[code] = _Pack.deleting);
    var deleted = false;
    try {
      deleted = await _services.translator.delete(code);
    } on PlatformException catch (e) {
      debugPrint('Xóa gói $code lỗi: $e');
    }
    if (!mounted) return;
    bool still;
    try {
      still = await _services.translator.isDownloaded(code);
    } on PlatformException {
      still = !deleted;
    }
    if (!mounted) return;
    setState(() => _status[code] = still ? _Pack.downloaded : _Pack.missing);
    _snack(still ? 'Không xóa được gói $name' : 'Đã xóa gói $name');
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final downloaded = _status.values
        .where((s) => s == _Pack.downloaded)
        .length;
    return Scaffold(
      appBar: AppBar(title: const Text('Dữ liệu ngoại tuyến')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          const Card(
            child: ListTile(
              leading: Icon(Icons.offline_bolt_rounded, color: Brand.teal),
              title: Text('Nhận diện đồ vật và đọc chữ có sẵn trong app'),
              subtitle: Text(
                'Không cần tải thêm. Gói dịch chỉ dùng cho "Dịch cả đoạn" khi đọc chữ. '
                'ML Kit dịch qua tiếng Anh nên cần thêm gói Tiếng Anh.',
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              'GÓI DỊCH · ĐÃ TẢI $downloaded/${translateLangs.length}',
              style: TextStyle(
                fontSize: 12,
                letterSpacing: 1,
                fontWeight: FontWeight.w700,
                color: context.faint,
              ),
            ),
          ),
          Card(
            child: Column(
              children: [
                for (final code in translateLangs) ...[
                  if (code != translateLangs.first)
                    const Divider(height: 1, indent: 16),
                  _packTile(code, learning: state.langs.contains(code)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              key: const Key('open-tts'),
              leading: const Icon(Icons.record_voice_over_rounded),
              title: const Text('Giọng đọc (Text-to-Speech)'),
              subtitle: const Text(
                'Tải giọng đọc cho các ngôn ngữ trong cài đặt của máy (đọc được khi không có mạng)',
              ),
              trailing: const Icon(Icons.open_in_new_rounded),
              onTap: () => _services.settings.openTtsSettings(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _packTile(String code, {required bool learning}) {
    final lang = anyLanguageOf(code);
    final st = _status[code]!;
    final subtitle = switch (st) {
      _Pack.checking => 'Đang kiểm tra…',
      _Pack.downloaded => 'Đã tải · dịch không cần mạng',
      _Pack.missing => 'Chưa tải · khoảng $translateModelMb MB',
      _Pack.downloading => 'Đang tải… (nếu chọn chỉ Wi-Fi thì chờ có Wi-Fi)',
      _Pack.deleting => 'Đang xóa…',
    };
    return ListTile(
      key: Key('pack-$code'),
      leading: CircleAvatar(
        backgroundColor: lang.color.withValues(alpha: 0.15),
        child: Text(
          lang.short,
          style: TextStyle(
            color: lang.color,
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
      ),
      title: Text(
        code == 'vi'
            ? lang.name
            : (learning ? '${lang.name} · đang học' : lang.name),
      ),
      subtitle: Text(subtitle),
      trailing: switch (st) {
        _Pack.downloaded => IconButton(
          key: Key('del-$code'),
          tooltip: 'Xóa gói ${lang.name}',
          icon: const Icon(Icons.delete_outline_rounded),
          onPressed: () => _delete(code),
        ),
        _Pack.missing => TextButton.icon(
          key: Key('dl-$code'),
          onPressed: () => _download(code),
          icon: const Icon(Icons.download_rounded),
          label: const Text('Tải'),
        ),
        _ => const SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      },
    );
  }
}
