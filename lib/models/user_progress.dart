import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// تقدّم المستخدم: المستوى، النقاط، أيام الالتزام، والكلمات المتعلمة.
/// بيتحفظ محليًا على الجهاز بـ shared_preferences.
///
/// سلامة التخزين:
/// - كل مفتاح يُقرأ دفاعيًا لوحده؛ فساد مفتاح واحد لا يُسقط الباقي
///   ولا يمنع بدء التطبيق، والقيمة الفاسدة لا تُحذف أثناء التحميل.
/// - [schemaVersion] الحالية تُكتب مع أول حفظ ناجح بعد الترقية
///   (migration خفيفة: البيانات القديمة بلا رقم schema تُقرأ كما هي).
/// - الحفظ يزيل المفاتيح الـ nullable لما تبقى null، عشان ما تفضلش
///   قيمة قديمة (stale) بعد تصفيرها في الذاكرة.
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

  /// رقم schema اللي اتقرأ من التخزين (0 = بيانات قديمة بلا رقم).
  int _storedSchema = 0;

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

  static const int schemaVersion = 1;
  static const Set<String> validLevels = {'A1', 'A2', 'B1', 'B2', 'C1'};

  static const _kSchema = 'lf_progress_schema';
  static const _kLevel = 'lf_level';
  static const _kXp = 'lf_xp';
  static const _kPoints = 'lf_points';
  static const _kStreak = 'lf_streak';
  static const _kLastDay = 'lf_last_day';
  static const _kLearned = 'lf_learned_words';
  static const _kXpLog = 'lf_xp_log';
  static const _kBest = 'lf_best_scores';
  static const _kChallengeDay = 'lf_challenge_day';

  static const int _maxCounter = 1000000000;
  static const int _maxStreak = 36500;
  static const int _maxLearned = 10000;

  /// تاريخ yyyy-MM-dd حقيقي في التقويم (بيرفض 2026-02-30 مثلًا).
  static bool isValidDay(String? value) {
    if (value == null) return false;
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
    if (match == null) return false;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    if (year < 2000 || year > 2100 || month < 1 || month > 12) return false;
    final date = DateTime(year, month, day);
    return date.year == year && date.month == month && date.day == day;
  }

  static String? _validDayOrNull(Object? raw) =>
      raw is String && isValidDay(raw) ? raw : null;

  static int _counter(Object? raw, {int max = _maxCounter}) {
    int? value;
    if (raw is int) {
      value = raw;
    } else if (raw is double && raw.isFinite && raw == raw.roundToDouble()) {
      // قيمة عددية صحيحة اتكتبت كنوع غلط قديمًا؛ ننقذها بدل تصفيرها.
      value = raw.toInt();
    }
    if (value == null || value < 0) return 0;
    return value > max ? max : value;
  }

  static Set<String> _decodeLearned(Object? raw) {
    if (raw is! List) return <String>{};
    final out = <String>{};
    for (final item in raw) {
      if (item is! String) continue;
      final word = item.trim();
      if (word.isEmpty || word.length > 100) continue;
      out.add(word);
      if (out.length >= _maxLearned) break;
    }
    return out;
  }

  /// فك خريطة أعداد JSON مع إصلاح/تخطي كل عنصر فاسد لوحده،
  /// بدل فقدان الخريطة كلها بسبب عنصر واحد.
  static Map<String, int> _decodeIntMap(
    Object? raw, {
    required bool Function(String key) validKey,
    int maxValue = _maxCounter,
    int maxEntries = 10000,
  }) {
    if (raw is! String || raw.isEmpty) return <String, int>{};
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return <String, int>{};
    }
    if (decoded is! Map) return <String, int>{};
    final out = <String, int>{};
    for (final entry in decoded.entries) {
      final key = entry.key;
      if (key is! String || !validKey(key)) continue;
      final value = entry.value;
      if (value is! int || value < 0) continue;
      out[key] = value > maxValue ? maxValue : value;
      if (out.length >= maxEntries) break;
    }
    return out;
  }

  static Future<UserProgress> load() async {
    final prefs = await SharedPreferences.getInstance();
    Object? raw(String key) {
      try {
        return prefs.get(key);
      } catch (_) {
        return null;
      }
    }

    final rawLevel = raw(_kLevel);
    final progress = UserProgress(
      level: rawLevel is String && validLevels.contains(rawLevel)
          ? rawLevel
          : null,
      xp: _counter(raw(_kXp)),
      points: _counter(raw(_kPoints)),
      streak: _counter(raw(_kStreak), max: _maxStreak),
      lastPlayedDay: _validDayOrNull(raw(_kLastDay)),
      learnedWords: _decodeLearned(raw(_kLearned)),
      xpLog: _decodeIntMap(raw(_kXpLog),
          validKey: isValidDay, maxValue: 1000000, maxEntries: 3650),
      bestScores: _decodeIntMap(raw(_kBest),
          validKey: (k) => k.trim().isNotEmpty && k.length <= 50,
          maxEntries: 100),
      lastChallengeDay: _validDayOrNull(raw(_kChallengeDay)),
    );
    final schema = raw(_kSchema);
    progress._storedSchema = schema is int && schema > 0 ? schema : 0;
    return progress;
  }

  void _sanitizeInPlace() {
    if (level != null && !validLevels.contains(level)) level = null;
    xp = _counter(xp);
    points = _counter(points);
    streak = _counter(streak, max: _maxStreak);
    lastPlayedDay = _validDayOrNull(lastPlayedDay);
    lastChallengeDay = _validDayOrNull(lastChallengeDay);
    learnedWords.removeWhere((w) => w.trim().isEmpty || w.length > 100);
    xpLog.removeWhere((k, v) => !isValidDay(k) || v < 0);
    bestScores
        .removeWhere((k, v) => k.trim().isEmpty || k.length > 50 || v < 0);
  }

  /// بيحفظ كل الحقول. بيرجع true لو كل الكتابات نجحت؛
  /// لا يرمي استثناء عشان مستدعين كتير بيحفظوا fire-and-forget.
  Future<bool> save() async {
    _sanitizeInPlace();
    try {
      final prefs = await SharedPreferences.getInstance();
      // لا نخفض رقم schema أعلى من اللي نفهمه (بيانات من إصدار أحدث).
      final schemaToWrite =
          _storedSchema > schemaVersion ? _storedSchema : schemaVersion;
      final writes = <Future<bool> Function()>[
        () => level == null
            ? prefs.remove(_kLevel)
            : prefs.setString(_kLevel, level!),
        () => prefs.setInt(_kXp, xp),
        () => prefs.setInt(_kPoints, points),
        () => prefs.setInt(_kStreak, streak),
        () => lastPlayedDay == null
            ? prefs.remove(_kLastDay)
            : prefs.setString(_kLastDay, lastPlayedDay!),
        () => prefs.setStringList(
            _kLearned, learnedWords.take(_maxLearned).toList()),
        () => prefs.setString(_kXpLog, jsonEncode(xpLog)),
        () => prefs.setString(_kBest, jsonEncode(bestScores)),
        () => lastChallengeDay == null
            ? prefs.remove(_kChallengeDay)
            : prefs.setString(_kChallengeDay, lastChallengeDay!),
        // رقم الـ schema آخر حاجة: وجوده يعني إن الحفظ اكتمل.
        () => prefs.setInt(_kSchema, schemaToWrite),
      ];
      var allOk = true;
      for (final write in writes) {
        var ok = await write();
        if (!ok) ok = await write(); // محاولة تانية واحدة
        allOk = allOk && ok;
      }
      if (allOk) _storedSchema = schemaToWrite;
      return allOk;
    } catch (_) {
      return false;
    }
  }

  Future<void> setLevel(String newLevel) async {
    if (!validLevels.contains(newLevel)) return;
    level = newLevel;
    await save();
  }

  /// يزوّد XP ونقاط ويحدّث سلسلة الأيام (streak) حسب تاريخ النهاردة.
  Future<void> addReward(
      {int xpGain = 0, int pointsGain = 0, DateTime? nowOverride}) async {
    final safeXpGain = xpGain < 0 ? 0 : xpGain;
    final safePointsGain = pointsGain < 0 ? 0 : pointsGain;
    xp += safeXpGain;
    points += safePointsGain;
    final now = nowOverride ?? DateTime.now();
    final today = _dayString(now);
    if (safeXpGain != 0) {
      xpLog[today] = (xpLog[today] ?? 0) + safeXpGain;
    }
    if (lastPlayedDay != today) {
      final yesterday = _dayString(now.subtract(const Duration(days: 1)));
      streak = (lastPlayedDay == yesterday) ? streak + 1 : 1;
      lastPlayedDay = today;
    }
    await save();
  }

  static String _dayString(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// XP المكتسب في الأسبوع الحالي (من الاتنين لحد النهاردة).
  int xpThisWeek({DateTime? nowOverride}) {
    final now = nowOverride ?? DateTime.now();
    final monday = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
    var sum = 0;
    for (var i = 0; i < 7; i++) {
      sum += xpLog[_dayString(monday.add(Duration(days: i)))] ?? 0;
    }
    return sum;
  }

  Future<void> markLearned(String word) async {
    final w = word.trim();
    if (w.isEmpty || w.length > 100) return;
    if (learnedWords.add(w)) {
      await save();
    }
  }

  /// يسجّل نتيجة لعبة ويرجع true لو دي أفضل نتيجة جديدة.
  Future<bool> recordBestScore(String game, int score) async {
    if (game.trim().isEmpty || game.length > 50 || score < 0) return false;
    if (score > (bestScores[game] ?? -1)) {
      bestScores[game] = score;
      await save();
      return true;
    }
    return false;
  }

  static String todayString() => _dayString(DateTime.now());

  bool get challengeDoneToday => lastChallengeDay == todayString();

  Future<void> markChallengeDone() async {
    lastChallengeDay = todayString();
    await save();
  }
}
