import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/dictionary.dart';
import '../data/language.dart';
import '../data/repository.dart';
import '../data/word.dart';
import '../services/image_tools.dart';
import '../services/objects.dart';
import '../services/recognition.dart';
import '../services/recognition_tuning.dart';
import '../services/vision.dart';
import '../state/app_state.dart';
import '../widgets/cloud_consent.dart';
import '../widgets/common.dart';
import '../widgets/object_boxes.dart';
import 'speak_screen.dart';

/// Ghi chú cho từ Gemini tạo (không có sẵn trong từ điển của app).
const aiWordNote =
    'Từ mới do AI trực tuyến tạo, bản dịch chưa được kiểm chứng';

/// Kết quả nhận diện: tên đồ vật bằng tiếng Việt và các ngôn ngữ đã chọn (kèm phiên âm),
/// câu ví dụ, và chọn lại tên khi máy đoán sai.
class ResultScreen extends StatefulWidget {
  const ResultScreen({
    super.key,
    required this.word,
    this.confidence,
    this.imagePath,
    this.candidates = const [],
    this.scan,
    this.blurry = false,
    this.objects = const [],
    this.imageSize,
    this.cloud = false,
  });

  /// Mở từ một lần quét (màn Quét hoặc Lịch sử).
  factory ResultScreen.fromScan(
    ScanRecord scan,
    Dictionary dict, {
    Key? key,
    bool blurry = false,
    List<FoundObject> objects = const [],
    Size? imageSize,
    bool cloud = false,
  }) => ResultScreen(
    key: key,
    word: dict.lookup(scan.label),
    confidence: scan.confidence,
    imagePath: scan.imagePath,
    candidates: scan.candidates,
    scan: scan,
    blurry: blurry,
    objects: objects,
    imageSize: imageSize,
    cloud: cloud,
  );

  final Word word;

  /// Độ tin cậy của [word]; null = người dùng tự chọn.
  final double? confidence;

  /// Ảnh đã chụp (trong thư mục ảnh của app), lưu kèm từ khi bấm "Lưu vào sổ".
  final String? imagePath;

  /// Các nhãn máy đoán, giảm dần theo độ tin cậy (tối đa 5).
  final List<Candidate> candidates;

  /// Lần quét tương ứng, để ghi lại tên người dùng chọn.
  final ScanRecord? scan;

  /// CN 36: ảnh hơi mờ (vẫn đủ tin cậy) → hiện thêm dòng cảnh báo.
  final bool blurry;

  /// CN 37: các đồ vật tìm được (nổi bật nhất đứng đầu, ứng với [word]); rỗng = ảnh như cũ.
  final List<FoundObject> objects;

  /// Kích thước ảnh, để vẽ viền đồ vật đúng chỗ.
  final Size? imageSize;

  /// Kết quả ban đầu do AI trực tuyến (Gemini) chọn → hiện nhãn "AI trực tuyến".
  final bool cloud;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen>
    with SingleTickerProviderStateMixin {
  late Word _word = widget.word;
  late double? _confidence = _confOf(widget.word.id) ?? widget.confidence;

  /// Các nhãn máy đoán; chạm vào ảnh (CN 38) thì thêm nhãn của vùng chạm lên đầu.
  late List<Candidate> _candidates = widget.candidates;

  /// CN 38: điểm đang chạm trên ảnh (đang nhận diện vùng quanh đó).
  Offset? _tapAt;

  /// CN 36: cảnh báo ảnh mờ chỉ áp dụng cho kết quả ban đầu của cả ảnh.
  late bool _blurry = widget.blurry;

  /// Các từ do Gemini nhận ra trên màn này (lúc chụp và khi chạm vào ảnh). Nhãn
  /// "AI trực tuyến" chỉ hiện khi đang xem một trong các từ đó. Lấy từ lúc mở màn rồi giữ cố
  /// định: chọn lại tên thì lượt quét đổi nhãn và màn này có thể được dựng lại với
  /// [ResultScreen.word] mới (lỗi 16/12/2026: chạm vào tay ra "Túi xách" mà vẫn gắn nhãn).
  late final Set<String> _cloudIds = {
    if (widget.cloud) widget.word.id.toLowerCase(),
  };

  bool get _cloud => _cloudIds.contains(_word.id.toLowerCase());

  /// CN 37: đồ vật đang chọn (chỉ số trong [ResultScreen.objects]); null = không chọn đồ vật nào.
  late int? _selected = _hasObjects ? 0 : null;

  /// CN 37: chỉ sáng viền của một đồ vật (khi bấm lại vào nó); null = sáng tất cả.
  int? _flash;

  /// CN 37: viền hiện rõ [Tuning.boxShowDuration] rồi mờ dần trong [Tuning.boxFadeDuration].
  late final AnimationController _boxes = AnimationController(
    vsync: this,
    duration: Tuning.boxShowDuration + Tuning.boxFadeDuration,
  );

  bool get _hasObjects => widget.objects.isNotEmpty && widget.imageSize != null;

  double get _boxOpacity {
    final total =
        (Tuning.boxShowDuration + Tuning.boxFadeDuration).inMilliseconds;
    final show = Tuning.boxShowDuration.inMilliseconds / total;
    final t = _boxes.value;
    if (t <= show) return 1;
    return (1 - (t - show) / (1 - show)).clamp(0.0, 1.0);
  }

  /// Từ đã bấm Lưu trong lần mở này: bấm lại không tăng số lần gặp nữa.
  final _savedHere = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _autoSpeak());
    if (_hasObjects) _boxes.forward();
  }

  @override
  void dispose() {
    _boxes.dispose();
    super.dispose();
  }

  /// CN 37: bấm vào vùng một đồ vật → viền đồ vật đó sáng lại, kết quả đổi sang đồ vật đó.
  void _selectObject(int i) {
    final o = widget.objects[i];
    setState(() {
      _selected = i;
      _flash = i;
    });
    _boxes.forward(from: 0);
    _choose(
      AppScope.read(context).dict.lookup(o.label.label),
      confidence: o.label.confidence,
    );
  }

  /// CN 10: "Tự động đọc" — đọc tên theo ngôn ngữ học đầu tiên.
  void _autoSpeak() {
    if (!mounted) return;
    final state = AppScope.read(context);
    final w = _word;
    if (!state.autoSpeak || !w.translated) return;
    final lang = state.langs.first;
    final term = w.terms[lang];
    if (term != null) speakText(context, term.text, lang, quiet: true);
  }

  double? _confOf(String label) {
    for (final c in _candidates) {
      if (c.label.toLowerCase() == label.toLowerCase()) return c.confidence;
    }
    return null;
  }

  void _choose(Word w, {double? confidence}) {
    final state = AppScope.read(context);
    setState(() {
      _word = w;
      _confidence = confidence ?? _confOf(w.id);
    });
    if (widget.scan case final scan?) state.relabelScan(scan, w.id);
    _autoSpeak();
  }

  /// CN 38: cắt vùng quanh điểm chạm trên ảnh rồi nhận diện vùng đó.
  Future<void> _tapImage(Offset tap, Size box) async {
    final path = widget.imagePath;
    if (path == null || _tapAt != null) return;
    // CN 37: bấm trúng vùng một đồ vật (kể cả khi viền đã ẩn) thì chọn đồ vật đó.
    if (_hasObjects) {
      final size = widget.imageSize!;
      final at = coverToImage(tap, box, size);
      final i = at == null
          ? null
          : objectAt(
              widget.objects,
              Offset(at.dx / size.width, at.dy / size.height),
            );
      // Bấm lại đúng khung đang xem (ví dụ khung tay cầm điện thoại) thì nhận diện chỗ bấm,
      // để bấm vào bàn tay ra "Bàn tay", bấm lại ra "Điện thoại".
      if (i != null &&
          widget.objects[i].label.label.toLowerCase() != _word.id.toLowerCase()) {
        _selectObject(i);
        return;
      }
    }
    final services = ServicesScope.of(context);
    final dict = AppScope.read(context).dict;
    final cloud = await cloudWithConsent(context);
    if (!mounted || _tapAt != null) return;
    setState(() => _tapAt = tap);
    Candidate? found;
    List<Candidate> top = const [];
    String? cropPath;
    try {
      final size = await services.images.size(path);
      final rect = size == null ? null : tapCropRect(tap, box, size);
      if (size != null && rect != null) {
        final dir = await services.tempDir();
        cropPath =
            '${dir.path}${Platform.pathSeparator}tap_crop_${DateTime.now().microsecondsSinceEpoch}.bmp';
        final norm = Rect.fromLTRB(
          rect.left / size.width,
          rect.top / size.height,
          rect.right / size.width,
          rect.bottom / size.height,
        );
        final cropped = await services.images.crop(path, norm, cropPath);
        // Có mạng: chỉ hỏi Gemini vùng được chạm (Văn chốt 16/12/2026: có mạng dùng Gemini,
        // mất mạng mới dùng nhận diện offline, không trộn hai bên).
        final answer = cropped && cloud != null
            ? await cloud.identify(cropPath, dict, region: true)
            : null;
        if (answer != null) {
          if (answer.newWord case final w?) {
            if (mounted) AppScope.read(context).addAiWord(w);
          }
          found = answer.candidate;
          top = [answer.candidate];
          _cloudIds.add(answer.candidate.label.toLowerCase());
          tuningLog(() => '[8b-cham] gemini=${answer.candidate.label}');
        } else if (cropped) {
          final raw = await services.labeler.label(cropPath);
          top = topCandidates(raw, max: raw.length);
          final best = pickTap(top, dict, current: _word.id);
          if (best != null && judgePhoto(best, null) == PhotoVerdict.ok) {
            found = best;
          }
          tuningLog(
            () =>
                '[8b-cham] vung=$norm top=${top.map((c) => '${c.label}:${c.confidence.toStringAsFixed(2)}').join(',')}',
          );
        }
      }
    } on Object catch (e) {
      debugPrint('Nhận diện vùng chạm lỗi: $e');
    } finally {
      if (cropPath != null) {
        try {
          await File(cropPath).delete();
        } on FileSystemException {
          // Bỏ qua: file cắt tạm có thể chưa được tạo.
        }
      }
    }
    if (!mounted) return;
    setState(() => _tapAt = null);
    final best = found;
    if (best == null) {
      _snack('Không nhận ra đồ vật ở đây');
      return;
    }
    // Giữ lại kết quả đang xem và kết quả chính lúc chụp ngay sau nhãn vừa chạm,
    // để chạm vào tay rồi vẫn bấm quay lại "Điện thoại" được.
    bool same(Candidate c, String label) =>
        c.label.toLowerCase() == label.toLowerCase();
    final current = _candidates.where((c) => same(c, _word.id)).firstOrNull;
    final original = widget.candidates.firstOrNull;
    final seen = <String>{};
    setState(() {
      _blurry = false;
      _selected = null;
      _candidates = [
        best,
        ?current,
        ?original,
        ...top,
        ..._candidates,
      ].where((c) => seen.add(c.label.toLowerCase())).take(maxCandidates).toList();
    });
    _choose(dict.lookup(best.label));
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  void _save(AppState state) {
    final w = _word;
    if (_savedHere.contains(w.id)) {
      _snack('Từ này đã có trong sổ');
      return;
    }
    _savedHere.add(w.id);
    final added = state.save(w, imagePath: widget.imagePath);
    _snack(
      added
          ? 'Đã lưu "${w.vi}" vào sổ từ'
          : 'Từ này đã có trong sổ · đã gặp ${state.savedOf(w)?.seen ?? 1} lần',
    );
  }

  Future<void> _searchOther(AppState state) async {
    final w = await showModalBottomSheet<Word>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) =>
          _DictionaryPicker(dict: state.dict, lang: state.langs.first),
    );
    if (w != null && mounted) _choose(w);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final word = _word;
    final saved = state.savedOf(word);
    final imagePath = widget.imagePath;

    // Gợi ý chọn lại: các nhãn máy đoán (trừ nhãn đang chọn) rồi tới nhãn gần giống trong từ điển.
    final others = <(Word, double?)>[];
    final seen = {word.id.toLowerCase()};
    for (final c in _candidates) {
      if (seen.add(c.label.toLowerCase())) {
        others.add((state.dict.lookup(c.label), c.confidence));
      }
    }
    for (final a in word.alternatives) {
      if (seen.add(a.toLowerCase())) others.add((state.dict.lookup(a), null));
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF111A23),
        body: Column(
          children: [
            // Ảnh đã chụp (chưa có ảnh thì hiện emoji trên nền)
            Expanded(
              flex: 4,
              child: Stack(
                children: [
                  if (imagePath != null)
                    // CN 38: chạm vào chỗ nào trên ảnh thì nhận diện vùng quanh chỗ đó.
                    Positioned.fill(
                      child: LayoutBuilder(
                        builder: (context, box) => GestureDetector(
                          key: const Key('result-image'),
                          behavior: HitTestBehavior.opaque,
                          onTapUp: (d) =>
                              _tapImage(d.localPosition, box.biggest),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.file(
                                File(imagePath),
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => const SizedBox(),
                              ),
                              if (_hasObjects)
                                AnimatedBuilder(
                                  animation: _boxes,
                                  builder: (context, _) => CustomPaint(
                                    key: const Key('object-boxes'),
                                    painter: ObjectBoxesPainter(
                                      rects: [
                                        for (final (i, o)
                                            in widget.objects.indexed)
                                          if (_flash == null || _flash == i)
                                            imageToCover(
                                              o.box,
                                              box.biggest,
                                              widget.imageSize!,
                                            ),
                                      ],
                                      opacity: _boxOpacity,
                                      selected: _flash == null ? _selected : 0,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFF2E4053), Color(0xFF111A23)],
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Container(
                        width: 170,
                        height: 170,
                        decoration: BoxDecoration(
                          border: Border.all(color: Brand.teal, width: 3),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          word.emoji,
                          style: const TextStyle(fontSize: 100),
                        ),
                      ),
                    ),
                  if (_tapAt case final at?)
                    Positioned(
                      key: const Key('tap-marker'),
                      left: at.dx - 28,
                      top: at.dy - 28,
                      child: IgnorePointer(
                        child: Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Brand.teal, width: 3),
                          ),
                          padding: const EdgeInsets.all(14),
                          child: const CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: Colors.white,
                            ),
                            tooltip: 'Đóng',
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.black26,
                            ),
                          ),
                          // Màn hẹp: thu nhỏ hai nhãn cho vừa thay vì tràn (lỗi 16/12/2026).
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerRight,
                              // Chỉ cao bằng hai nhãn: không giãn xuống che ảnh (chạm vào ảnh).
                              heightFactor: 1,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                          if (_cloud && _confidence != null) ...[
                            Container(
                              key: const Key('result-cloud'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Brand.blue,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.cloud_done_rounded,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'AI trực tuyến',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          // Nhận diện bằng mô hình trên máy (không có mạng hoặc Gemini không trả
                          // lời): ghi rõ để người dùng biết kết quả có thể kém hơn (thử máy 16/12).
                          if (!_cloud && _confidence != null) ...[
                            Container(
                              key: const Key('result-offline'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.smartphone_rounded,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Nhận diện trên máy',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Container(
                            key: const Key('result-confidence'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: _confidence == null
                                  ? Brand.blue
                                  : Brand.teal,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              _confidence == null
                                  ? 'Bạn đã chọn'
                                  : 'Độ chính xác ${(_confidence! * 100).round()}%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Thẻ kết quả
            Expanded(
              flex: 7,
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                ),
                child: ListView(
                  key: const Key('result-list'),
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD0D7E1),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (_word.aiMade) ...[
                      Container(
                        key: const Key('ai-word-note'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Brand.blue.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.auto_awesome_rounded,
                              color: Brand.blue,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                aiWordNote,
                                style: TextStyle(
                                  color: context.ink,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (_blurry) ...[
                      Container(
                        key: const Key('blur-warning'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Brand.orange.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.blur_on_rounded,
                              color: Brand.orange,
                              size: 20,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                RecognitionOutcome.blurryWarning,
                                style: TextStyle(
                                  color: context.ink,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            word.vi,
                            key: const Key('result-vi'),
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              color: context.ink,
                            ),
                          ),
                        ),
                        IconButton.filledTonal(
                          key: const Key('speak-vi'),
                          onPressed: () => speakText(
                            context,
                            word.vi,
                            word.translated ? 'vi' : 'en',
                          ),
                          icon: const Icon(Icons.volume_up_rounded),
                          tooltip: 'Nghe',
                        ),
                      ],
                    ),
                    Text(
                      word.translated
                          ? 'Tiếng Việt · ${state.dict.topicName(word.topic)}'
                          : 'Nhãn tiếng Anh · chưa có bản dịch',
                      key: const Key('result-sub'),
                      style: TextStyle(color: context.muted),
                    ),
                    const SizedBox(height: 14),
                    Card(
                      child: Column(
                        children: [
                          for (final (i, code) in state.langs.indexed) ...[
                            if (i > 0) const Divider(height: 1, indent: 64),
                            _TermRow(
                              word: word,
                              lang: languageOf(code),
                              term: word.terms[code],
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (word.example != null) ...[
                      const SizedBox(height: 14),
                      ExampleCard(word, langs: state.langs),
                    ],
                    const SizedBox(height: 14),
                    Text(
                      'Không đúng? Chọn tên khác',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: context.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final (w, conf) in others)
                          ActionChip(
                            key: Key('alt-${w.id}'),
                            label: Text(
                              conf == null
                                  ? w.vi
                                  : '${w.vi} · ${(conf * 100).round()}%',
                            ),
                            onPressed: () => _choose(w),
                          ),
                        ActionChip(
                          key: const Key('alt-search'),
                          avatar: const Icon(Icons.search_rounded, size: 18),
                          label: const Text('Tìm trong từ điển'),
                          onPressed: () => _searchOther(state),
                        ),
                      ],
                    ),
                    if (saved != null &&
                        imagePath != null &&
                        saved.imagePath != imagePath) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          key: const Key('use-this-photo'),
                          onPressed: () {
                            state.replacePhoto(word, imagePath);
                            _snack('Đã đổi ảnh của "${word.vi}" trong sổ từ');
                          },
                          icon: const Icon(Icons.photo_camera_back_rounded),
                          label: const Text('Dùng ảnh này cho sổ từ'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Container(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Chụp lại'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          key: const Key('save-word'),
                          onPressed: () => _save(state),
                          icon: Icon(
                            saved != null
                                ? Icons.bookmark_added_rounded
                                : Icons.bookmark_add_rounded,
                          ),
                          label: Text(saved != null ? 'Đã lưu' : 'Lưu vào sổ'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TermRow extends StatelessWidget {
  const _TermRow({required this.word, required this.lang, required this.term});

  final Word word;
  final Language lang;
  final Term? term;

  @override
  Widget build(BuildContext context) {
    final term = this.term;
    final avatar = CircleAvatar(
      radius: 18,
      backgroundColor: lang.color.withValues(alpha: 0.12),
      child: Text(
        lang.short,
        style: TextStyle(
          color: lang.color,
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
    );
    if (term == null) {
      return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: avatar,
        title: Text(
          'Chưa có bản dịch',
          style: TextStyle(fontStyle: FontStyle.italic, color: context.faint),
        ),
        subtitle: Text(lang.name),
      );
    }
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: avatar,
      title: Text(
        term.text,
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: context.ink,
        ),
      ),
      subtitle: Text([lang.name, ?term.reading].join(' · ')),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: Key('practice-${lang.code}'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => SpeakScreen(word: word, lang: lang.code),
              ),
            ),
            icon: const Icon(Icons.mic_none_rounded),
            color: Brand.blue,
            tooltip: 'Luyện nói ${lang.name}',
          ),
          IconButton(
            key: Key('speak-${lang.code}'),
            onPressed: () => speakText(context, term.text, lang.code),
            icon: const Icon(Icons.volume_up_rounded),
            color: Brand.teal,
            tooltip: 'Nghe ${lang.name}',
          ),
        ],
      ),
    );
  }
}

/// Bảng tìm một từ bất kỳ trong từ điển (khi cả 5 gợi ý đều sai).
class _DictionaryPicker extends StatefulWidget {
  const _DictionaryPicker({required this.dict, required this.lang});

  final Dictionary dict;
  final String lang;

  @override
  State<_DictionaryPicker> createState() => _DictionaryPickerState();
}

class _DictionaryPickerState extends State<_DictionaryPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    final words =
        widget.dict.words
            .where(
              (w) =>
                  q.isEmpty ||
                  w.vi.toLowerCase().contains(q) ||
                  w.terms.values.any((t) => t.text.toLowerCase().contains(q)),
            )
            .toList()
          ..sort((a, b) => a.vi.compareTo(b.vi));
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.7,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              key: const Key('dict-search'),
              autofocus: true,
              onChanged: (v) => setState(() => _q = v),
              decoration: const InputDecoration(
                hintText: 'Tìm tên đồ vật…',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          Expanded(
            child: words.isEmpty
                ? Center(
                    child: Text(
                      'Không có trong từ điển',
                      style: TextStyle(color: context.muted),
                    ),
                  )
                : ListView.builder(
                    itemCount: words.length,
                    itemBuilder: (_, i) {
                      final w = words[i];
                      return ListTile(
                        key: Key('dict-${w.id}'),
                        leading: Text(
                          w.emoji,
                          style: const TextStyle(fontSize: 26),
                        ),
                        title: Text(w.vi),
                        subtitle: Text(w.nameIn(widget.lang)),
                        onTap: () => Navigator.pop(context, w),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
