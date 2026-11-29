import 'dart:convert';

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
  final Map<String, int> xpLog; // yyyy-MM-dd -> XP المكتسب في اليوم
  final Map<String, int> bestScores; // اسم اللعبة -> أفضل نتيجة
  String? lastChallengeDay; // آخر يوم اتعمل فيه التحدي اليومي

  UserProgress({
    this.level,
    this.xp = 0,
    this.points = 0,
    this.streak = 0,
    this.lastPlayedDay,
    Set<String>? learnedWords,
    Map<String, int>? xpLog,
    Map<String, int>? bestScores,
    this.lastChallengeDay,
  })  : learnedWords = learnedWords ?? <String>{},
        xpLog = xpLog ?? <String, int>{},
        bestScores = bestScores ?? <String, int>{};

  static const _kLevel = 'lf_level';
  static const _kXp = 'lf_xp';
  static const _kPoints = 'lf_points';
  static const _kStreak = 'lf_streak';
  static const _kLastDay = 'lf_last_day';
  static const _kLearned = 'lf_learned_words';
  static const _kXpLog = 'lf_xp_log';
  static const _kBest = 'lf_best_scores';
  static const _kChallengeDay = 'lf_challenge_day';

  static Map<String, int> _decodeIntMap(String? raw) {
    if (raw == null || raw.isEmpty) return <String, int>{};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
    } catch (_) {
      return <String, int>{};
    }
  }

  static Future<UserProgress> load() async {
    final prefs = await SharedPreferences.getInstance();
    return UserProgress(
      level: prefs.getString(_kLevel),
      xp: prefs.getInt(_kXp) ?? 0,
      points: prefs.getInt(_kPoints) ?? 0,
      streak: prefs.getInt(_kStreak) ?? 0,
      lastPlayedDay: prefs.getString(_kLastDay),
      learnedWords: (prefs.getStringList(_kLearned) ?? []).toSet(),
      xpLog: _decodeIntMap(prefs.getString(_kXpLog)),
      bestScores: _decodeIntMap(prefs.getString(_kBest)),
      lastChallengeDay: prefs.getString(_kChallengeDay),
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
    await prefs.setString(_kXpLog, jsonEncode(xpLog));
    await prefs.setString(_kBest, jsonEncode(bestScores));
    if (lastChallengeDay != null) {
      await prefs.setString(_kChallengeDay, lastChallengeDay!);
    }
  }

  Future<void> setLevel(String newLevel) async {
    level = newLevel;
    await save();
  }

  /// يزوّد XP ونقاط ويحدّث سلسلة الأيام (streak) حسب تاريخ النهاردة.
  Future<void> addReward({int xpGain = 0, int pointsGain = 0, DateTime? nowOverride}) async {
    xp += xpGain;
    points += pointsGain;
    final now = nowOverride ?? DateTime.now();
    final today =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    if (xpGain != 0) {
      xpLog[today] = (xpLog[today] ?? 0) + xpGain;
    }
    if (lastPlayedDay != today) {
      final yesterdayDate = now.subtract(const Duration(days: 1));
      final yesterday =
          '${yesterdayDate.year.toString().padLeft(4, '0')}-${yesterdayDate.month.toString().padLeft(2, '0')}-${yesterdayDate.day.toString().padLeft(2, '0')}';
      streak = (lastPlayedDay == yesterday) ? streak + 1 : 1;
      lastPlayedDay = today;
    }
    await save();
  }

/// XP المكتسب في الأسبوع الحالي (من الاتنين لحد النهاردة).
  int xpThisWeek({DateTime? nowOverride}) {
    final now = nowOverride ?? DateTime.now();
    final monday = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
    var sum = 0;
    for (var i = 0; i < 7; i++) {
      final d = monday.add(Duration(days: i));
      final key =
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      sum += xpLog[key] ?? 0;
    }
    return sum;
  }

  Future<void> markLearned(String word) async {
    if (learnedWords.add(word)) {
      await save();
    }
  }

  /// يسجّل نتيجة لعبة ويرجع true لو دي أفضل نتيجة جديدة.
  Future<bool> recordBestScore(String game, int score) async {
    if (score > (bestScores[game] ?? -1)) {
      bestScores[game] = score;
      await save();
      return true;
    }
    return false;
  }

  static String todayString() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  bool get challengeDoneToday => lastChallengeDay == todayString();

  Future<void> markChallengeDone() async {
    lastChallengeDay = todayString();
    await save();
  }
}
