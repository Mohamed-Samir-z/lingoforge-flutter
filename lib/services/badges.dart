import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_progress.dart';

/// شارة إنجاز: ليها شرط بيتحقق من تقدّم المستخدم، وبتتقفل
/// أو تتفتح تلقائيًا من غير تخزين حالة (غير قايمة «اللي اتشاف»).
class Achievement {
  final String id;
  final IconData icon;
  final String titleEn;
  final String titleAr;
  final String descEn;
  final String descAr;
  final bool Function(UserProgress p) unlocked;
  final int Function(UserProgress p) current;
  final int target;

  const Achievement({
    required this.id,
    required this.icon,
    required this.titleEn,
    required this.titleAr,
    required this.descEn,
    required this.descAr,
    required this.unlocked,
    required this.current,
    required this.target,
  });

  String title(bool ar) => ar ? titleAr : titleEn;
  String desc(bool ar) => ar ? descAr : descEn;
}

int _bestAny(UserProgress p) =>
    p.bestScores.values.fold(0, (a, b) => a > b ? a : b);

/// كل الشارات المتاحة، بترتيب صعوبتها تقريبًا.
final List<Achievement> allAchievements = [
  Achievement(
    id: 'xp100',
    icon: Icons.star,
    titleEn: 'First Spark',
    titleAr: 'أول شرارة',
    descEn: 'Earn 100 XP',
    descAr: 'اكسب 100 XP',
    unlocked: (p) => p.xp >= 100,
    current: (p) => p.xp,
    target: 100,
  ),
  Achievement(
    id: 'words10',
    icon: Icons.menu_book,
    titleEn: 'Word Collector',
    titleAr: 'جامع الكلمات',
    descEn: 'Learn 10 words',
    descAr: 'اتعلّم 10 كلمات',
    unlocked: (p) => p.learnedWords.length >= 10,
    current: (p) => p.learnedWords.length,
    target: 10,
  ),
  Achievement(
    id: 'streak3',
    icon: Icons.local_fire_department,
    titleEn: 'Warming Up',
    titleAr: 'بدأنا نسخّن',
    descEn: 'Reach a 3-day streak',
    descAr: 'وصّل سلسلة 3 أيام',
    unlocked: (p) => p.streak >= 3,
    current: (p) => p.streak,
    target: 3,
  ),
  Achievement(
    id: 'gamer',
    icon: Icons.sports_esports,
    titleEn: 'Player',
    titleAr: 'لاعب',
    descEn: 'Score 50+ in any game',
    descAr: 'هات 50+ في أي لعبة',
    unlocked: (p) => _bestAny(p) >= 50,
    current: _bestAny,
    target: 50,
  ),
  Achievement(
    id: 'xp500',
    icon: Icons.bolt,
    titleEn: 'On Fire',
    titleAr: 'ولّعتها',
    descEn: 'Earn 500 XP',
    descAr: 'اكسب 500 XP',
    unlocked: (p) => p.xp >= 500,
    current: (p) => p.xp,
    target: 500,
  ),
  Achievement(
    id: 'words50',
    icon: Icons.library_books,
    titleEn: 'Vocabulary Builder',
    titleAr: 'بنّاء المفردات',
    descEn: 'Learn 50 words',
    descAr: 'اتعلّم 50 كلمة',
    unlocked: (p) => p.learnedWords.length >= 50,
    current: (p) => p.learnedWords.length,
    target: 50,
  ),
  Achievement(
    id: 'challenge1',
    icon: Icons.emoji_events,
    titleEn: 'Challenger',
    titleAr: 'بتاع تحديات',
    descEn: 'Complete a daily challenge',
    descAr: 'خلّص تحدي يومي',
    unlocked: (p) => p.lastChallengeDay != null,
    current: (p) => p.lastChallengeDay != null ? 1 : 0,
    target: 1,
  ),
  Achievement(
    id: 'streak7',
    icon: Icons.calendar_month,
    titleEn: 'One Week Strong',
    titleAr: 'أسبوع كامل',
    descEn: 'Reach a 7-day streak',
    descAr: 'وصّل سلسلة 7 أيام',
    unlocked: (p) => p.streak >= 7,
    current: (p) => p.streak,
    target: 7,
  ),
  Achievement(
    id: 'champion',
    icon: Icons.workspace_premium,
    titleEn: 'Champion',
    titleAr: 'بطل',
    descEn: 'Score 100 in any game',
    descAr: 'هات 100 في أي لعبة',
    unlocked: (p) => _bestAny(p) >= 100,
    current: _bestAny,
    target: 100,
  ),
  Achievement(
    id: 'xp1500',
    icon: Icons.diamond,
    titleEn: 'Shining',
    titleAr: 'بتلمع',
    descEn: 'Earn 1,500 XP',
    descAr: 'اكسب 1,500 XP',
    unlocked: (p) => p.xp >= 1500,
    current: (p) => p.xp,
    target: 1500,
  ),
  Achievement(
    id: 'words150',
    icon: Icons.auto_stories,
    titleEn: 'Bookworm',
    titleAr: 'دودة كتب',
    descEn: 'Learn 150 words',
    descAr: 'اتعلّم 150 كلمة',
    unlocked: (p) => p.learnedWords.length >= 150,
    current: (p) => p.learnedWords.length,
    target: 150,
  ),
  Achievement(
    id: 'streak30',
    icon: Icons.military_tech,
    titleEn: 'Unstoppable',
    titleAr: 'مبيقفش',
    descEn: 'Reach a 30-day streak',
    descAr: 'وصّل سلسلة 30 يوم',
    unlocked: (p) => p.streak >= 30,
    current: (p) => p.streak,
    target: 30,
  ),
  Achievement(
    id: 'xp4000',
    icon: Icons.rocket_launch,
    titleEn: 'Rocket',
    titleAr: 'صاروخ',
    descEn: 'Earn 4,000 XP',
    descAr: 'اكسب 4,000 XP',
    unlocked: (p) => p.xp >= 4000,
    current: (p) => p.xp,
    target: 4000,
  ),
  Achievement(
    id: 'words400',
    icon: Icons.school,
    titleEn: 'Scholar',
    titleAr: 'علّامة',
    descEn: 'Learn 400 words',
    descAr: 'اتعلّم 400 كلمة',
    unlocked: (p) => p.learnedWords.length >= 400,
    current: (p) => p.learnedWords.length,
    target: 400,
  ),
];

/// تتبّع الشارات اللي اتشافت.
///
/// القراءة دفاعية: قيمة من نوع غلط لا تكسر البدء ولا تُمسح؛
/// في الحالة دي بنرجّع قائمة فارغة من غير كتابة (لا احتفال
/// رجعي ولا حذف صامت) لحد ما تتصلح القيمة أو تُستورد نسخة سليمة.
///
/// [pendingUnlocked] لا يعلّم الشارات كمتشافة — التعليم بيحصل
/// بـ [markSeen] بعد العرض الفعلي على المستخدم بس.
/// أول تشغيل بيعلّم الكل كمتشاف من غير احتفال رجعي.
class BadgeTracker {
  static const seenKey = 'lf_badges_seen';
  static const int _maxSeen = 100;

  /// null = أول تشغيل (المفتاح غائب)،
  /// قائمة = القيم السليمة، و[_corrupt] = قيمة موجودة لكن فاسدة النوع.
  static const Object _corrupt = Object();

  static Future<Object?> _readSeen(SharedPreferences prefs) async {
    final raw = prefs.get(seenKey);
    if (raw == null) return null;
    if (raw is! List) return _corrupt;
    final seen = <String>[];
    for (final item in raw) {
      if (item is! String) continue;
      final id = item.trim();
      if (id.isEmpty || id.length > 50 || seen.contains(id)) continue;
      seen.add(id);
      if (seen.length >= _maxSeen) break;
    }
    return seen;
  }

  /// الشارات المفتوحة ولسه ما اتشافتش، من غير تعليمها كمتشافة.
  static Future<List<Achievement>> pendingUnlocked(UserProgress p) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final seen = await _readSeen(prefs);
      final unlockedNow = allAchievements.where((b) => b.unlocked(p)).toList();
      if (seen == null) {
        await prefs.setStringList(
            seenKey, unlockedNow.map((b) => b.id).toList());
        return [];
      }
      if (identical(seen, _corrupt)) return [];
      final seenIds = seen as List<String>;
      return unlockedNow.where((b) => !seenIds.contains(b.id)).toList();
    } catch (_) {
      return [];
    }
  }

  /// تعليم شارات كمتشافة بعد عرضها فعليًا على المستخدم.
  static Future<void> markSeen(Iterable<String> ids) async {
    final clean = ids
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty && id.length <= 50)
        .toSet();
    if (clean.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final seen = await _readSeen(prefs);
      if (identical(seen, _corrupt)) return; // لا نمسح قيمة فاسدة صامتًا
      final merged = <String>[...(seen as List<String>? ?? const [])];
      for (final id in clean) {
        if (!merged.contains(id)) merged.add(id);
      }
      await prefs.setStringList(seenKey, merged.take(_maxSeen).toList());
    } catch (_) {
      // فشل التعليم يعني الاحتفال هيتكرر مرة، مش كسر للتطبيق.
    }
  }

  /// توافق مع الاستدعاءات القديمة: بيجيب الجديد ويعلّمه فورًا.
  static Future<List<Achievement>> newlyUnlocked(UserProgress p) async {
    final fresh = await pendingUnlocked(p);
    if (fresh.isNotEmpty) {
      await markSeen(fresh.map((b) => b.id));
    }
    return fresh;
  }
}
