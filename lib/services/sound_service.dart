import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// مؤثرات صوتية خفيفة لردود الفعل داخل التطبيق (صح/غلط/فوز/خسارة/بوب/
/// احتفال بالمستوى). الملفات WAV صغيرة مولّدة برمجيًا في assets/sounds.
/// الخطأ في التشغيل مبيكسرش التطبيق لكنه بيتسجل في [lastError]
/// بدل الابتلاع الصامت الكامل.
class SoundService {
  SoundService._();
  static final SoundService instance = SoundService._();

  static const String _prefKey = 'lf_sound_on';

  AudioPlayer? _player;
  bool enabled = true;
  bool _loaded = false;
  int _generation = 0;
  Object? _lastError;

  /// آخر خطأ تشغيل/حفظ — للتشخيص، مش للعرض الخام.
  Object? get lastError => _lastError;

  AudioPlayer get _ensurePlayer => _player ??= AudioPlayer();

  Future<void> loadPref() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      enabled = prefs.getBool(_prefKey) ?? true;
      _loaded = true; // بس بعد نجاح القراءة، عشان الفشل يتعاد
    } catch (e) {
      _lastError = e;
      enabled = true;
    }
  }

  Future<void> setEnabled(bool value) async {
    enabled = value;
    if (!value) {
      // إلغاء أي صوت شغال/بيجهّز فورًا عند الإيقاف.
      _generation++;
      try {
        await _player?.stop();
      } catch (e) {
        _lastError = e;
      }
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, value);
      _loaded = true;
    } catch (e) {
      _lastError = e;
    }
    if (value) pop();
  }

  Future<bool> _play(String name) async {
    if (!enabled) return false;
    final generation = ++_generation;
    try {
      final player = _ensurePlayer;
      await player.stop();
      // طلب أحدث أو إيقاف حصل أثناء التجهيز: منشغّلش القديم.
      if (generation != _generation || !enabled) return false;
      await player.play(AssetSource('sounds/$name.wav'));
      return generation == _generation;
    } catch (e) {
      _lastError = e;
      return false;
    }
  }

  /// تحرير موارد المشغّل. الخدمة singleton، فأي تشغيل بعدها
  /// بينشئ مشغّلًا جديدًا بدل استخدام واحد مقفول.
  Future<void> dispose() async {
    _generation++;
    final player = _player;
    _player = null;
    if (player == null) return;
    try {
      await player.stop();
    } catch (e) {
      _lastError = e;
    }
    try {
      await player.dispose();
    } catch (e) {
      _lastError = e;
    }
  }

  /// إجابة صحيحة.
  void correct() => unawaited(_play('correct'));

  /// إجابة خاطئة (صوت هادي مش مزعج).
  void wrong() => unawaited(_play('wrong'));

  /// فوز في لعبة.
  void win() => unawaited(_play('win'));

  /// خسارة في لعبة.
  void lose() => unawaited(_play('lose'));

  /// بوب قصير: تعلّم كلمة أو إتمام خطوة.
  void pop() => unawaited(_play('pop'));

  /// احتفال بنتيجة المستوى.
  void levelUp() => unawaited(_play('levelup'));
}
