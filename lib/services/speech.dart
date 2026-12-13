/// Kết quả một lần đọc phát âm.
enum TtsOutcome {
  ok,

  /// Máy chưa có giọng đọc cho ngôn ngữ này (thường gặp với ja/ko/zh).
  missingVoice,
  error,
}

/// Đọc chữ thành tiếng (Text-to-Speech) bằng giọng có sẵn trong máy.
abstract interface class TtsService {
  /// [lang]: mã ngôn ngữ của app (en, ja, ko, zh, fr, de, es, vi).
  /// [wait] = true: chỉ trả về khi đọc xong (hoặc bị [stop]); dùng cho "Đọc lần lượt" (CN 32).
  Future<TtsOutcome> speak(String text, String lang, {bool wait = false});

  Future<void> stop();
}

/// Lý do nhận giọng nói không thành.
enum SttFailure {
  /// Người dùng từ chối quyền micro.
  denied,

  /// Máy không có dịch vụ nhận giọng nói.
  unavailable,

  /// Không nhận được trên máy (chưa có gói offline cho ngôn ngữ này).
  offlineUnavailable,

  /// Không nghe thấy gì / không khớp từ nào.
  noMatch,

  /// Nhận qua mạng nhưng mất mạng.
  network,

  /// Dịch vụ đang bận.
  busy,
  error,
}

class SttResult {
  const SttResult(this.heard) : failure = null;
  const SttResult.fail(SttFailure this.failure) : heard = const [];

  /// Các cách máy nghe được, khả năng cao nhất trước.
  final List<String> heard;
  final SttFailure? failure;
}

/// Nhận giọng nói (Speech-to-Text).
abstract interface class SttService {
  /// Chuẩn bị và xin quyền micro. null = sẵn sàng.
  Future<SttFailure?> init();

  /// Nghe một lần. [onDevice] = ưu tiên nhận diện trên máy, âm thanh không rời máy.
  Future<SttResult> listen(String lang, {bool onDevice = true});

  Future<void> stop();
}

/// Mã ngôn ngữ của app → locale cho TTS/STT.
const speechLocales = {
  'en': 'en-US',
  'ja': 'ja-JP',
  'ko': 'ko-KR',
  'zh': 'zh-CN',
  'fr': 'fr-FR',
  'de': 'de-DE',
  'es': 'es-ES',
  'vi': 'vi-VN',
};

String speechLocale(String lang) => speechLocales[lang] ?? 'en-US';
