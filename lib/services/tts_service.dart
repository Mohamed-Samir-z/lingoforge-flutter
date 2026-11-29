import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// خدمة النطق:
/// - لو فيه رابط صوت حقيقي من القاموس (MP3) بنشغّله بـ audioplayers.
/// - غير كده بنستخدم نطق الجهاز (flutter_tts) بإنجليزية أمريكية.
class TtsService {
  final FlutterTts _tts = FlutterTts();
  final AudioPlayer _player = AudioPlayer();
  bool _ttsReady = false;

  Future<void> _ensureTts() async {
    if (_ttsReady) return;
    await _tts.setLanguage('en-US');
    await _tts.setSpeechRate(0.45);
    await _tts.setPitch(1.0);
    _ttsReady = true;
  }

  /// نطق كلمة أو جملة بنطق الجهاز.
  Future<void> speak(String text) async {
    try {
      await _ensureTts();
      await _player.stop();
      await _tts.stop();
      await _tts.speak(text);
    } catch (_) {
      // النطق ميزة إضافية — الفشل فيها ميكسرش التطبيق
    }
  }

  /// تشغيل نطق صوتي حقيقي من رابط (لو متاح)، وإلا نطق الجهاز.
  Future<void> pronounce(String word, {String? audioUrl}) async {
    if (audioUrl != null && audioUrl.isNotEmpty) {
      try {
        await _tts.stop();
        await _player.stop();
        await _player.play(UrlSource(audioUrl));
        return;
      } catch (_) {
        // نرجع لنطق الجهاز
      }
    }
    await speak(word);
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
      await _player.stop();
    } catch (_) {}
  }

  void dispose() {
    _player.dispose();
  }
}
