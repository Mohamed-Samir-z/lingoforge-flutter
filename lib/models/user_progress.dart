import 'package:shared_preferences/shared_preferences.dart';

/// تقدّم المستخدم: المستوى، النقاط، أيام الالتزام، والكلمات المتعلمة.
/// بيتحفظ محليًا على الجهاز بـ shared_preferences.
class UserProgress {
  String? level; // null يعني لسه معملش اختبار تحديد المستوى
  int xp;
  int points;
  int streak;
  String? lastPlayedDay; // yyyy-MM-dd
  final Set<String> learnedWords;

  UserProgress({
    this.level,
    this.xp = 0,
    this.points = 0,
    this.streak = 0,
    this.lastPlayedDay,
    Set<String>? learnedWords,
  }) : learnedWords = learnedWords ?? <String>{};

  static const _kLevel = 'lf_level';
  static const _kXp = 'lf_xp';
  static const _kPoints = 'lf_points';
  static const _kStreak = 'lf_streak';
  static const _kLastDay = 'lf_last_day';
  static const _kLearned = 'lf_learned_words';

  static Future<UserProgress> load() async {
    final prefs = await SharedPreferences.getInstance();
    return UserProgress(
      level: prefs.getString(_kLevel),
      xp: prefs.getInt(_kXp) ?? 0,
      points: prefs.getInt(_kPoints) ?? 0,
      streak: prefs.getInt(_kStreak) ?? 0,
      lastPlayedDay: prefs.getString(_kLastDay),
      learnedWords: (prefs.getStringList(_kLearned) ?? []).toSet(),
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    if (level == null) {
      await prefs.remove(_kLevel);
    } else {
      await prefs.setString(_kLevel, level!);
    }
    await prefs.setInt(_kXp, xp);
    await prefs.setInt(_kPoints, points);
    await prefs.setInt(_kStreak, streak);
    if (lastPlayedDay != null) {
      await prefs.setString(_kLastDay, lastPlayedDay!);
    }
    await prefs.setStringList(_kLearned, learnedWords.toList());
  }

  Future<void> setLevel(String newLevel) async {
    level = newLevel;
    await save();
  }

  /// يزوّد XP ونقاط ويحدّث سلسلة الأيام (streak) حسب تاريخ النهاردة.
  Future<void> addReward({int xpGain = 0, int pointsGain = 0}) async {
    xp += xpGain;
    points += pointsGain;
    final now = DateTime.now();
    final today =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    if (lastPlayedDay != today) {
      final yesterdayDate = now.subtract(const Duration(days: 1));
      final yesterday =
          '${yesterdayDate.year.toString().padLeft(4, '0')}-${yesterdayDate.month.toString().padLeft(2, '0')}-${yesterdayDate.day.toString().padLeft(2, '0')}';
      streak = (lastPlayedDay == yesterday) ? streak + 1 : 1;
      lastPlayedDay = today;
    }
    await save();
  }

  Future<void> markLearned(String word) async {
    if (learnedWords.add(word)) {
      await save();
    }
  }
}
