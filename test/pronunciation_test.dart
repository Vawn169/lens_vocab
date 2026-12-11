import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vocab/services/device_services.dart';
import 'package:lens_vocab/services/pronunciation.dart';
import 'package:lens_vocab/services/speech.dart';

void main() {
  test('chuẩn hóa: bỏ mạo từ, dấu câu, dấu phụ; Katakana = Hiragana; bỏ khoảng trắng CJK', () {
    expect(normalizeSpeech('The cup.', 'en'), 'cup');
    expect(normalizeSpeech('la tasse', 'fr'), 'tasse');
    expect(normalizeSpeech("l'évier", 'fr'), 'evier');
    expect(normalizeSpeech('die Tasse', 'de'), 'tasse');
    expect(normalizeSpeech('der Schreibtisch', 'de'), 'schreibtisch');
    expect(normalizeSpeech('el teléfono móvil', 'es'), 'telefono movil');
    expect(normalizeSpeech('la', 'fr'), 'la', reason: 'không xóa hết khi chỉ có một từ');
    expect(normalizeSpeech('リンゴ', 'ja'), normalizeSpeech('りんご', 'ja'));
    expect(normalizeSpeech('笔记本 电脑', 'zh'), '笔记本电脑');
  });

  test('CN 11: chấm đúng / gần đúng / chưa đúng', () {
    expect(judgePronunciation('cup', 'en', ['cup']).verdict, Verdict.correct);
    expect(judgePronunciation('cup', 'en', ["it's a cup"]).verdict, Verdict.correct, reason: 'câu có chứa từ cần đọc');
    expect(judgePronunciation('la tasse', 'fr', ['tasse']).verdict, Verdict.correct, reason: 'thiếu mạo từ vẫn tính đúng');
    expect(judgePronunciation('el teléfono', 'es', ['el telefono']).verdict, Verdict.correct, reason: 'thiếu dấu vẫn đúng');
    expect(judgePronunciation('カップ', 'ja', ['かっぷ']).verdict, Verdict.correct);
    expect(judgePronunciation('杯子', 'zh', ['这是杯子']).verdict, Verdict.correct);

    final close = judgePronunciation('cup', 'en', ['cap']);
    expect(close.verdict, Verdict.close);
    expect(close.heard, 'cap');
    expect(close.similarity, closeTo(2 / 3, 1e-9));
    expect(judgePronunciation('chair', 'en', ['share']).verdict, Verdict.wrong, reason: 'chỉ giống 40%');

    expect(judgePronunciation('cup', 'en', ['banana']).verdict, Verdict.wrong);
    expect(judgePronunciation('cup', 'en', []).verdict, Verdict.wrong);
    expect(judgePronunciation('cup', 'en', ['']).verdict, Verdict.wrong);
  });

  test('lấy cách nghe gần nhất trong các phương án máy trả về', () {
    final r = judgePronunciation('bicycle', 'en', ['by cycle', 'bicycle']);
    expect(r.verdict, Verdict.correct);
    expect(r.heard, 'bicycle');
    final best = judgePronunciation('television', 'en', ['tele', 'televisio']);
    expect(best.heard, 'televisio');
  });

  test('mã lỗi nhận giọng nói của Android → lý do hiển thị cho người dùng', () {
    expect(sttFailureOf('error_permission', onDevice: true), SttFailure.denied);
    expect(sttFailureOf('error_no_match', onDevice: true), SttFailure.noMatch);
    expect(sttFailureOf('error_speech_timeout', onDevice: false), SttFailure.noMatch);
    expect(sttFailureOf('error_language_unavailable', onDevice: true), SttFailure.offlineUnavailable);
    expect(sttFailureOf('error_network', onDevice: true), SttFailure.offlineUnavailable, reason: 'chế độ trên máy mà đòi mạng = chưa có gói offline');
    expect(sttFailureOf('error_network', onDevice: false), SttFailure.network);
    expect(sttFailureOf('error_busy', onDevice: true), SttFailure.busy);
    expect(sttFailureOf('xyz', onDevice: true), SttFailure.error);
  });

  test('mã locale cho đủ 7 ngôn ngữ học và tiếng Việt', () {
    for (final c in ['en', 'ja', 'ko', 'zh', 'fr', 'de', 'es', 'vi']) {
      expect(speechLocales[c], isNotNull, reason: c);
    }
    expect(speechLocale('ja'), 'ja-JP');
  });
}
