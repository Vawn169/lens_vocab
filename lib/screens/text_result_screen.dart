import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/word.dart';
import '../services/translation.dart';
import '../services/vision.dart';
import '../state/app_state.dart';
import 'offline_data_screen.dart';

/// CN 7: chữ đọc được trên đồ vật, kèm bản dịch.
///
/// - Từ có trong từ điển offline: luôn tra được, không cần mạng hay gói dịch.
/// - Dịch cả đoạn: dùng ML Kit Translation trên máy, chỉ khi đã tải đủ gói ngôn ngữ.
///   App không gọi dịch khi còn thiếu gói, vì plugin sẽ tự tải gói về.
class TextResultScreen extends StatefulWidget {
  const TextResultScreen({super.key, required this.text});

  final String text;

  @override
  State<TextResultScreen> createState() => _TextResultScreenState();
}

class _TextResultScreenState extends State<TextResultScreen> {
  late final TranslatorService _translator = ServicesScope.of(context)
      .translator;
  /// Chữ Việt thì tự chọn nguồn tiếng Việt, dịch sang tiếng Anh.
  late String _from = looksVietnamese(widget.text) ? 'vi' : 'en';
  late String _to = _from == 'vi' ? 'en' : 'vi';

  /// Gói dịch còn thiếu; null = đang kiểm tra.
  List<String>? _missing;
  String? _translated;
  bool _translating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  Future<void> _check() async {
    if (!mounted) return;
    setState(() {
      _missing = null;
      _translated = null;
    });
    final from = _from, to = _to;
    List<String> m;
    try {
      m = await missingModels(_translator, from, to);
    } on PlatformException catch (e) {
      debugPrint('Không kiểm tra được gói dịch: $e');
      m = requiredModels(from, to);
    }
    if (mounted && from == _from && to == _to) setState(() => _missing = m);
  }

  Future<void> _translate() async {
    setState(() => _translating = true);
    try {
      // Kiểm tra lại ngay trước khi dịch: thiếu gói thì không gọi (tránh plugin tự tải).
      final m = await missingModels(_translator, _from, _to);
      if (m.isNotEmpty) {
        if (mounted) setState(() => _missing = m);
        return;
      }
      final r = await _translator.translate(widget.text, from: _from, to: _to);
      if (mounted) setState(() => _translated = r);
    } on PlatformException catch (e) {
      debugPrint('Dịch lỗi: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không dịch được, thử lại nhé')),
        );
      }
    } finally {
      if (mounted) setState(() => _translating = false);
    }
  }

  void _setLangs({String? from, String? to}) {
    setState(() {
      _from = from ?? _from;
      _to = to ?? _to;
      if (_to == _from) _to = _from == 'vi' ? 'en' : 'vi';
    });
    _check();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final targets = [
      if (_from != 'vi') 'vi',
      ...state.langs.where((c) => c != _from),
    ];
    if (!targets.contains(_to)) _to = targets.first;
    final hits = dictionaryMatches(widget.text, state.dict, _from);

    return Scaffold(
      appBar: AppBar(title: const Text('Chữ trên ảnh')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SelectableText(
                widget.text,
                key: const Key('ocr-text'),
                style: TextStyle(
                  fontSize: 17,
                  height: 1.4,
                  color: context.ink,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              const Text('Chữ trên ảnh là'),
              DropdownButton<String>(
                key: const Key('ocr-from'),
                value: _from,
                items: [
                  for (final c in ocrSourceLangs)
                    DropdownMenuItem(
                      value: c,
                      child: Text(anyLanguageOf(c).name),
                    ),
                ],
                onChanged: (v) => _setLangs(from: v),
              ),
              const Text('dịch sang'),
              DropdownButton<String>(
                key: const Key('ocr-to'),
                value: _to,
                items: [
                  for (final c in targets)
                    DropdownMenuItem(
                      value: c,
                      child: Text(anyLanguageOf(c).name),
                    ),
                ],
                onChanged: (v) => _setLangs(to: v),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const _Section('Từ có trong từ điển (không cần mạng)'),
          Card(
            child: hits.isEmpty
                ? const ListTile(
                    title: Text('Không có từ nào trong từ điển offline.'),
                  )
                : Column(children: [for (final w in hits) _hitTile(state, w)]),
          ),
          const SizedBox(height: 16),
          const _Section('Dịch cả đoạn (trên máy)'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: _machine(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _hitTile(AppState state, Word w) {
    final src = _from == 'vi' ? w.vi : (w.terms[_from]?.text ?? w.id);
    final dst = _to == 'vi' ? w.vi : w.nameIn(_to);
    final reading = _to == 'vi' ? null : w.terms[_to]?.reading;
    final saved = state.isSaved(w);
    return ListTile(
      key: Key('dict-hit-${w.id}'),
      leading: Text(w.emoji, style: const TextStyle(fontSize: 26)),
      title: Text(
        '$src → $dst',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: reading == null ? null : Text(reading),
      trailing: saved
          ? const Icon(Icons.bookmark_rounded, color: Brand.teal)
          : IconButton(
              key: Key('save-${w.id}'),
              tooltip: 'Lưu vào sổ từ',
              icon: const Icon(Icons.bookmark_add_outlined),
              onPressed: () {
                state.save(w);
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(content: Text('Đã lưu "${w.vi}" vào sổ từ')),
                  );
              },
            ),
    );
  }

  Widget _machine() {
    final missing = _missing;
    if (missing == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (missing.isNotEmpty) {
      final names = missing.map((c) => anyLanguageOf(c).name).join(', ');
      return Column(
        key: const Key('mt-missing'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Cần tải gói dịch: $names (khoảng ${missing.length * translateModelMb} MB).',
          ),
          const SizedBox(height: 4),
          Text(
            'App không tự tải. Chưa có gói thì vẫn tra được các từ có trong từ điển ở trên.',
            style: TextStyle(color: context.muted),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('open-offline-data'),
            icon: const Icon(Icons.download_for_offline_rounded),
            label: const Text('Quản lý gói dịch'),
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const OfflineDataScreen()),
              );
              await _check();
            },
          ),
        ],
      );
    }
    final translated = _translated;
    if (translated == null) {
      return FilledButton.icon(
        key: const Key('translate'),
        onPressed: _translating ? null : _translate,
        icon: _translating
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.translate_rounded),
        label: Text('Dịch sang ${anyLanguageOf(_to).name}'),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SelectableText(
          translated,
          key: const Key('mt-result'),
          style: TextStyle(fontSize: 17, height: 1.4, color: context.ink),
        ),
        const SizedBox(height: 8),
        Text(
          'Bản dịch máy của ML Kit, chạy trên máy, có thể chưa chính xác.',
          style: TextStyle(fontSize: 12, color: context.muted),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8, top: 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          letterSpacing: 1,
          fontWeight: FontWeight.w700,
          color: context.faint,
        ),
      ),
    );
  }
}
