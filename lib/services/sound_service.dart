import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// مؤثرات صوتية خفيفة لردود الفعل داخل التطبيق (صح/غلط/فوز/خسارة/بوب/
/// احتفال بالمستوى). الملفات WAV صغيرة مولّدة برمجيًا في assets/sounds.
/// أي خطأ في التشغيل بيتم تجاهله بهدوء — الصوت إضافة مش أساس.
class SoundService {
  SoundService._();
  static final SoundService instance = SoundService._();

  static const String _prefKey = 'lf_sound_on';

  final AudioPlayer _player = AudioPlayer();
  bool enabled = true;
  bool _loaded = false;

  Future<void> loadPref() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      enabled = prefs.getBool(_prefKey) ?? true;
    } catch (_) {
      enabled = true;
    }
  }

  Future<void> setEnabled(bool value) async {
    enabled = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, value);
    } catch (_) {}
    if (value) pop();
  }

  Future<void> _play(String name) async {
    if (!enabled) return;
    try {
      await _player.stop();
      await _player.play(AssetSource('sounds/$name.wav'));
    } catch (_) {}
  }

  /// إجابة صحيحة.
  void correct() => _play('correct');

  /// إجابة خاطئة (صوت هادي مش مزعج).
  void wrong() => _play('wrong');

  /// فوز في لعبة.
  void win() => _play('win');

  /// خسارة في لعبة.
  void lose() => _play('lose');

  /// بوب قصير: تعلّم كلمة أو إتمام خطوة.
  void pop() => _play('pop');

  /// احتفال بنتيجة المستوى.
  void levelUp() => _play('levelup');
}
