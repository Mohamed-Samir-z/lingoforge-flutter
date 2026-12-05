import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// نتيجة طلب نطق — بدل ابتلاع الخطأ بصمت، المستدعي يقدر يعرض
/// بديلًا نصيًا أو رسالة «النطق غير متاح» عند الحاجة.
enum TtsResult {
  /// نطق الجهاز بدأ بنجاح.
  spoken,

  /// ملف صوت حقيقي (MP3 من القاموس) بدأ بنجاح.
  audioPlayed,

  /// النص فاضي — مفيش حاجة تتنطق.
  emptyText,

  /// لغة en-US/الصوت غير متاحين على الجهاز.
  unavailable,

  /// فشل أثناء التشغيل.
  failed,

  /// طلب أحدث (أو stop/dispose) لغى الطلب ده قبل ما يبدأ.
  superseded,

  /// الخدمة اتقفلت بـ dispose.
  disposed,
}

/// خدمة النطق:
/// - لو فيه رابط صوت حقيقي من القاموس (MP3) بنشغّله بـ audioplayers.
/// - غير كده بنستخدم نطق الجهاز (flutter_tts) بإنجليزية أمريكية،
///   مع التحقق من توفر اللغة واختيار صوت en-US إن وُجد.
/// كل طلب جديد بيوقف اللي قبله (مفيش تداخل)، و[dispose]/[stop]
/// بيلغوا أي طلب لسه بيجهّز.
class TtsService {
  final FlutterTts _tts = FlutterTts();
  final AudioPlayer _player = AudioPlayer();
  bool _ttsReady = false;
  bool _disposed = false;
  int _generation = 0;
  TtsResult? _lastResult;
  Object? _lastError;

  /// آخر نتيجة/خطأ — للعرض أو التشخيص.
  TtsResult? get lastResult => _lastResult;
  Object? get lastError => _lastError;
  bool get isDisposed => _disposed;

  // ---------- منطق نقي قابل للاختبار ----------

  /// flutter_tts بيرجع 1 عند النجاح و0 عند الفشل (وأحيانًا bool).
  static bool isSuccessReturn(dynamic value) => value == 1 || value == true;

  static TtsResult resultForSpeakReturn(dynamic value) =>
      isSuccessReturn(value) ? TtsResult.spoken : TtsResult.failed;

  /// اختيار أفضل صوت en-US من قائمة getVoices (خرائط name/locale).
  /// بيفضّل en-US صراحة، وبعده أي en. بيرجع null لو مفيش.
  static Map<String, String>? selectVoice(dynamic voices) {
    if (voices is! List) return null;
    Map<String, String>? anyEnglish;
    for (final v in voices) {
      if (v is! Map) continue;
      final name = v['name']?.toString();
      final locale = v['locale']?.toString();
      if (name == null || locale == null) continue;
      final normalized = locale.replaceAll('_', '-').toLowerCase();
      if (normalized == 'en-us') {
        return {'name': name, 'locale': locale};
      }
      if (normalized.startsWith('en') && anyEnglish == null) {
        anyEnglish = {'name': name, 'locale': locale};
      }
    }
    return anyEnglish;
  }

  // ---------- التهيئة ----------

  Future<bool> _ensureTts() async {
    if (_ttsReady) return true;
    try {
      _tts.setErrorHandler((message) {
        _lastError = message;
        _lastResult = TtsResult.failed;
      });
      // تحقق صريح من توفر en-US قبل الاعتماد عليها.
      final available = await _tts.isLanguageAvailable('en-US');
      var language = 'en-US';
      if (available != true) {
        final fallback = await _tts.isLanguageAvailable('en');
        if (fallback != true) {
          _lastResult = TtsResult.unavailable;
          return false;
        }
        language = 'en';
      }
      final setResult = await _tts.setLanguage(language);
      if (!isSuccessReturn(setResult)) {
        _lastResult = TtsResult.unavailable;
        return false;
      }
      // صوت en-US صريح إن وُجد — فشله مش قاتل، لغة الجهاز تكفي.
      try {
        final voice = selectVoice(await _tts.getVoices);
        if (voice != null) await _tts.setVoice(voice);
      } catch (_) {
        // نتجاهل: setLanguage نجحت بالفعل
      }
      await _tts.setSpeechRate(0.45);
      await _tts.setPitch(1.0);
      _ttsReady = true;
      return true;
    } catch (e) {
      _lastError = e;
      _lastResult = TtsResult.unavailable;
      return false;
    }
  }

  Future<void> _stopBoth() async {
    try {
      await _tts.stop();
    } catch (_) {}
    try {
      await _player.stop();
    } catch (_) {}
  }

  TtsResult _record(TtsResult result, [Object? error]) {
    _lastResult = result;
    if (error != null) _lastError = error;
    return result;
  }

  /// نطق كلمة أو جملة بنطق الجهاز. بيرجع النتيجة بدل الصمت.
  Future<TtsResult> speak(String text) async {
    if (_disposed) return _record(TtsResult.disposed);
    final trimmed = text.trim();
    if (trimmed.isEmpty) return _record(TtsResult.emptyText);
    final generation = ++_generation;
    try {
      if (!await _ensureTts()) {
        return _record(_lastResult ?? TtsResult.unavailable);
      }
      if (generation != _generation || _disposed) {
        return TtsResult.superseded;
      }
      await _stopBoth();
      if (generation != _generation || _disposed) {
        return TtsResult.superseded;
      }
      final result = await _tts.speak(trimmed);
      if (generation != _generation) return TtsResult.superseded;
      return _record(resultForSpeakReturn(result));
    } catch (e) {
      return _record(TtsResult.failed, e);
    }
  }

  /// تشغيل نطق صوتي حقيقي من رابط (لو متاح)، وإلا نطق الجهاز.
  /// فشل الرابط بيرجع لنطق الجهاز، والنتيجة النهائية بتتقال بصراحة.
  Future<TtsResult> pronounce(String word, {String? audioUrl}) async {
    if (_disposed) return _record(TtsResult.disposed);
    if (word.trim().isEmpty && (audioUrl == null || audioUrl.isEmpty)) {
      return _record(TtsResult.emptyText);
    }
    if (audioUrl != null && audioUrl.isNotEmpty) {
      final generation = ++_generation;
      try {
        await _stopBoth();
        if (generation != _generation || _disposed) {
          return TtsResult.superseded;
        }
        await _player.play(UrlSource(audioUrl));
        if (generation != _generation) return TtsResult.superseded;
        return _record(TtsResult.audioPlayed);
      } catch (e) {
        _lastError = e;
        if (generation != _generation || _disposed) {
          return TtsResult.superseded;
        }
        // نرجع لنطق الجهاز
      }
    }
    return speak(word);
  }

  /// إيقاف فوري وإلغاء أي طلب لسه بيجهّز.
  Future<void> stop() async {
    _generation++;
    await _stopBoth();
  }

  /// إيقاف TTS والصوت وتحرير الموارد. أي speak بعدها بيرجع
  /// [TtsResult.disposed] بدل ما ينهار.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _generation++;
    unawaited(_tts.stop().then<void>((_) {}, onError: (Object _) {}));
    unawaited(_player.dispose().then<void>((_) {}, onError: (Object _) {}));
  }
}
