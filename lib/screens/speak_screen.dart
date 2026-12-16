import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/language.dart';
import '../data/repository.dart';
import '../data/word.dart';
import '../services/pronunciation.dart';
import '../services/speech.dart';
import '../services/vision.dart';
import '../state/app_state.dart';
import '../widgets/celebrate.dart';
import '../widgets/common.dart';

enum _Phase {
  idle,
  starting,
  listening,
  result,
  denied,
  unavailable,
  offlineMissing,
  failed,
}

/// Luyện nói (CN 11): nghe mẫu, đọc theo, app nhận giọng nói và báo đúng hay chưa đúng.
/// Mặc định nhận diện trên máy; chỉ dùng nhận diện qua mạng khi người dùng tự bấm cho phép.
class SpeakScreen extends StatefulWidget {
  const SpeakScreen({super.key, required this.word, required this.lang});

  final Word word;
  final String lang;

  @override
  State<SpeakScreen> createState() => _SpeakScreenState();
}

class _SpeakScreenState extends State<SpeakScreen> {
  late Services _services;
  _Phase _phase = _Phase.idle;
  PronunciationResult? _result;
  String? _message;

  /// Người dùng đã đồng ý cho nhận diện qua mạng (chỉ trong lần mở màn này).
  bool _allowOnline = false;

  Term get _term => widget.word.terms[widget.lang]!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Lấy sẵn ở đây: dispose() không được tra cứu cây widget nữa.
    _services = ServicesScope.of(context);
  }

  @override
  void dispose() {
    _services.stt.stop();
    super.dispose();
  }

  Future<void> _listen() async {
    if (_phase == _Phase.starting || _phase == _Phase.listening) return;
    setState(() {
      _phase = _Phase.starting;
      _result = null;
    });
    await _services.tts.stop();
    final initFail = await _services.stt.init();
    if (!mounted) return;
    if (initFail != null) {
      _fail(initFail);
      return;
    }
    setState(() => _phase = _Phase.listening);
    final r = await _services.stt.listen(widget.lang, onDevice: !_allowOnline);
    if (!mounted) return;
    if (r.failure != null) {
      _fail(r.failure!);
      return;
    }
    final result = judgePronunciation(_term.text, widget.lang, r.heard);
    hapticAnswer(result.verdict == Verdict.correct);
    setState(() {
      _result = result;
      _phase = _Phase.result;
    });
    // Ghi vào nhật ký ôn tập (tính chuỗi ngày học); luyện nói không đổi hộp Leitner.
    AppScope.read(context).recordReview(
      widget.word,
      lang: widget.lang,
      correct: result.verdict == Verdict.correct,
      mode: ReviewMode.speak,
      schedule: false,
    );
  }

  void _fail(SttFailure f) {
    setState(() {
      _message = null;
      _phase = switch (f) {
        SttFailure.denied => _Phase.denied,
        SttFailure.unavailable => _Phase.unavailable,
        SttFailure.offlineUnavailable => _Phase.offlineMissing,
        SttFailure.noMatch => _Phase.failed,
        SttFailure.network ||
        SttFailure.busy ||
        SttFailure.error => _Phase.failed,
      };
      _message = switch (f) {
        SttFailure.noMatch =>
          'Chưa nghe rõ. Bấm micro rồi đọc to, rõ ràng nhé.',
        SttFailure.network => 'Mất kết nối mạng. Thử lại khi có mạng.',
        SttFailure.busy =>
          'Dịch vụ nhận giọng nói đang bận, thử lại sau giây lát.',
        _ => 'Không nhận được giọng nói, thử lại nhé.',
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = languageOf(widget.lang);
    final term = _term;
    final listening = _phase == _Phase.listening || _phase == _Phase.starting;
    return Scaffold(
      appBar: AppBar(title: const Text('Luyện nói')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      LangChip(lang),
                      const SizedBox(width: 8),
                      Text(
                        widget.word.vi,
                        style: TextStyle(color: context.muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    term.text,
                    key: const Key('speak-target'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      color: context.ink,
                    ),
                  ),
                  if (term.reading != null)
                    Text(
                      term.reading!,
                      style: TextStyle(
                        fontSize: 16,
                        color: context.muted,
                      ),
                    ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const Key('listen-sample'),
                    onPressed: () => speakText(context, term.text, widget.lang),
                    icon: const Icon(Icons.volume_up_rounded),
                    label: const Text('Nghe mẫu'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 28),
          Center(
            child: GestureDetector(
              key: const Key('mic'),
              onTap: _listen,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: listening ? 112 : 96,
                height: listening ? 112 : 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: listening ? null : Brand.gradient,
                  color: listening ? Brand.orange : null,
                  boxShadow: [
                    BoxShadow(
                      color: Brand.blue.withValues(alpha: 0.25),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Icon(
                  listening ? Icons.graphic_eq_rounded : Icons.mic_rounded,
                  color: Colors.white,
                  size: 44,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            switch (_phase) {
              _Phase.starting => 'Đang chuẩn bị micro…',
              _Phase.listening => 'Đang nghe… hãy đọc "${term.text}"',
              _ => 'Bấm micro rồi đọc theo',
            },
            key: const Key('speak-status'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: context.ink,
            ),
          ),
          if (!_allowOnline)
            Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                'Nhận diện trên máy · giọng nói không gửi đi',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: context.faint),
              ),
            ),
          const SizedBox(height: 20),
          ..._feedback(),
        ],
      ),
    );
  }

  List<Widget> _feedback() {
    switch (_phase) {
      case _Phase.result:
        final r = _result!;
        final (color, icon, title) = switch (r.verdict) {
          Verdict.correct => (
            Brand.teal,
            Icons.check_circle_rounded,
            'Chính xác!',
          ),
          Verdict.close => (
            Brand.orange,
            Icons.trending_up_rounded,
            'Gần đúng rồi, thử lại nhé',
          ),
          Verdict.wrong => (
            Colors.red.shade600,
            Icons.cancel_rounded,
            'Chưa đúng',
          ),
        };
        return [
          _Panel(
            key: Key('verdict-${r.verdict.name}'),
            color: color,
            icon: icon,
            title: title,
            body: r.heard.isEmpty
                ? 'Máy chưa nghe được gì.'
                : 'Máy nghe được: "${r.heard}"${r.verdict == Verdict.correct ? '' : ' · giống ${(r.similarity * 100).round()}%'}',
          ),
        ];
      case _Phase.failed:
        return [
          _Panel(
            key: const Key('speak-failed'),
            color: Brand.orange,
            icon: Icons.hearing_disabled_rounded,
            title: 'Thử lại nhé',
            body: _message ?? '',
          ),
        ];
      case _Phase.denied:
        return [
          _Panel(
            key: const Key('mic-denied'),
            color: Colors.red.shade600,
            icon: Icons.mic_off_rounded,
            title: 'Chưa có quyền dùng micro',
            body:
                'LensVocab cần micro để nghe bạn đọc. Giọng nói được nhận diện trên máy.\n\n'
                'Nếu bạn đã chọn "Không cho phép" hai lần, hãy mở Cài đặt → Quyền → Micrô → Cho phép.',
            actions: [
              OutlinedButton(
                key: const Key('mic-retry'),
                onPressed: _listen,
                child: const Text('Thử lại'),
              ),
              FilledButton(
                key: const Key('mic-open-settings'),
                onPressed: () => _services.settings.openAppSettings(),
                child: const Text('Mở Cài đặt'),
              ),
            ],
          ),
        ];
      case _Phase.unavailable:
        return [
          _Panel(
            key: Key('stt-unavailable'),
            color: context.muted,
            icon: Icons.voice_over_off_rounded,
            title: 'Máy không hỗ trợ nhận giọng nói',
            body: 'Cần có ứng dụng Google (hoặc dịch vụ nhận giọng nói của hãng) để luyện nói.',
          ),
        ];
      case _Phase.offlineMissing:
        return [
          _Panel(
            key: const Key('stt-offline-missing'),
            color: Brand.blue,
            icon: Icons.cloud_off_rounded,
            title:
                'Chưa nhận diện ${languageOf(widget.lang).name} trên máy được',
            body:
                'Máy chưa có gói nhận giọng nói ngoại tuyến cho ngôn ngữ này. Bạn có thể tải trong '
                'Cài đặt → Google → Giọng nói → Nhận dạng giọng nói ngoại tuyến (tên mục có thể khác tùy máy).\n\n'
                'Hoặc thử nhận diện qua mạng: giọng nói sẽ được gửi tới dịch vụ nhận giọng nói của Google.',
            actions: [
              FilledButton(
                key: const Key('stt-online'),
                onPressed: () {
                  setState(() => _allowOnline = true);
                  _listen();
                },
                child: const Text('Thử qua mạng'),
              ),
            ],
          ),
        ];
      case _Phase.idle:
      case _Phase.starting:
      case _Phase.listening:
        return const [];
    }
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    super.key,
    required this.color,
    required this.icon,
    required this.title,
    required this.body,
    this.actions = const [],
  });

  final Color color;
  final IconData icon;
  final String title;
  final String body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(body, style: TextStyle(color: context.ink, height: 1.4)),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 12, runSpacing: 8, children: actions),
          ],
        ],
      ),
    );
  }
}
