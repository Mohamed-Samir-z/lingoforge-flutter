import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../data/word_bank.dart';
import '../l10n/app_language.dart';
import '../models/user_progress.dart';
import '../services/dictionary_service.dart';
import '../services/srs_store.dart';
import '../services/tts_service.dart';
import '../widgets/app_background.dart';
import '../widgets/mascot.dart';
import '../widgets/motion.dart';
import 'daily_challenge_screen.dart';
import 'lesson_path_screen.dart';
import 'settings_screen.dart';
import 'stats_screen.dart' show displayStreak;
import 'my_words_screen.dart';
import 'word_of_day_screen.dart';

/// الشاشة الرئيسية: بطاقة مستوى بهوية العلامة (تدرّج تركوازي
/// لبنفسجي زي الأيقونة)، كلمة النهاردة، تنبيه المراجعة المستحقة،
/// وأقسام التعلّم والألعاب، وتقدّمي، ومفتاح التذكير اليومي.
class HomeScreen extends StatelessWidget {
  final UserProgress progress;
  final DictionaryService dictService;
  final TtsService ttsService;
  final SrsStore srsStore;
  final VoidCallback onProgressChanged;
  final VoidCallback onRetakePlacement;
  final VoidCallback onImported;

  const HomeScreen({
    super.key,
    required this.progress,
    required this.dictService,
    required this.ttsService,
    required this.srsStore,
    required this.onProgressChanged,
    required this.onRetakePlacement,
    required this.onImported,
  });

  @override
  Widget build(BuildContext context) {
    final lang = LanguageScope.of(context);
    final s = lang.strings;
    final level = progress.level ?? 'A1';
    final dueCount = srsStore.dueWords(progress.learnedWords).length;
    return Scaffold(
      appBar: AppBar(
        title: Text('${s.appName} 🔥'),
        actions: [
          IconButton(
            icon: Icon(ThemeScope.of(context).icon),
            tooltip: s.themeToggleTooltip,
            onPressed: () => ThemeScope.of(context).cycle(),
          ),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => lang.toggle(),
            child: Text(
              lang.isArabic ? 'EN' : 'عربي',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: progress.level == null
                ? (lang.isArabic
                    ? 'اختبار تحديد المستوى (اختياري)'
                    : 'Optional placement test')
                : s.retakeTestTooltip,
            onPressed: onRetakePlacement,
          ),
        ],
      ),
      body: AppBackground(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FilledButton.icon(
              icon: const Icon(Icons.chat_bubble_outline),
              onPressed: () =>
                  _open(context, LessonPathScreen(ttsService: ttsService)),
              label: Text(LanguageScope.of(context).isArabic
                  ? 'ابدأ ٥ دقايق'
                  : 'Start a 5-minute lesson'),
            ),
            const SizedBox(height: 12),
            EntranceFade(child: _levelCard(context, level)),
            const SizedBox(height: 16),
            EntranceFade(
                delay: const Duration(milliseconds: 90),
                child: _todayWordCard(context, level)),
            if (dueCount > 0) ...[
              const SizedBox(height: 12),
              EntranceFade(
                  delay: const Duration(milliseconds: 140),
                  child: _reviewBanner(context, dueCount)),
            ],
            const SizedBox(height: 20),
            _sectionTitle(context, s.learnSection),
            _featureButton(
              context,
              icon: Icons.bolt,
              title: s.dailyChallengeTitle,
              subtitle: progress.challengeDoneToday
                  ? s.challengeDoneToday
                  : s.dailyChallengeSubtitle,
              onTap: () => _open(
                context,
                DailyChallengeScreen(
                  progress: progress,
                  ttsService: ttsService,
                  onProgressChanged: onProgressChanged,
                ),
              ),
            ),
            const SizedBox(height: 20),
            _sectionTitle(context, s.appSection),
            _featureButton(
              context,
              icon: Icons.settings,
              title: s.settingsTitle,
              subtitle: s.settingsSubtitle,
              onTap: () => _open(
                context,
                SettingsScreen(onImported: onImported),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              s.learnedCount(progress.learnedWords.length),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context, Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    // رجوع من أي شاشة ممكن يغيّر الحالة (مراجعة/تحدي) — نحدّث
    onProgressChanged();
  }

  /// بطاقة المستوى بهوية العلامة: تدرّج تركوازي → بنفسجي زي
  /// الأيقونة، نص أبيض، وتقدّم إتقان كلمات المستوى الحالي.
  Widget _levelCard(BuildContext context, String level) {
    final lang = LanguageScope.of(context);
    final s = lang.strings;
    final theme = Theme.of(context);
    final atLevel = wordsForLevel(level);
    final learnedHere =
        atLevel.where((e) => progress.learnedWords.contains(e.word)).length;
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          // ألوان أعمق من الهوية الأصلية عشان النص الأبيض الصغير
          // يعدّي تباين 4.5:1 على الطرفين (كان ~2.6-3.7:1)
          colors: [Color(0xFF0B7A6E), Color(0xFF6C4CF1)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6C4CF1).withOpacity(0.35),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const FloatingMascot(
                    child: LingoMascot(mood: MascotMood.sleepy, size: 62)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        progress.level == null
                            ? (lang.isArabic
                                ? 'ابدأ من الأساسيات'
                                : 'Start with the basics')
                            : s.levelLabel(level),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        lang.isArabic
                            ? levelDescriptionAr(level)
                            : levelDescriptionEn(level),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _stat(context, Icons.star, s.xpLabel, '${progress.xp}'),
                _stat(context, Icons.monetization_on, s.pointsLabel,
                    '${progress.points}'),
                _stat(context, Icons.local_fire_department, s.streakLabel,
                    '${displayStreak(progress)}'),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              s.xpPointsNote,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
            const SizedBox(height: 14),
            Text(
              lang.isArabic
                  ? 'كلمات اتدرّبت عليها: $learnedHere من ${atLevel.length}'
                  : 'Words practised: $learnedHere of ${atLevel.length}',
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
            const SizedBox(height: 6),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(
                  end: atLevel.isEmpty ? 0 : learnedHere / atLevel.length),
              duration: const Duration(milliseconds: 500),
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                borderRadius: BorderRadius.circular(8),
                minHeight: 8,
                backgroundColor: Colors.white24,
                valueColor: const AlwaysStoppedAnimation(Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stat(
      BuildContext context, IconData icon, String label, String value) {
    return Column(
      children: [
        Icon(icon, size: 22, color: Colors.white),
        const SizedBox(height: 4),
        Text(value,
            style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: Colors.white)),
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
      ],
    );
  }

  /// كلمة النهاردة: اختيار حتمي حسب التاريخ من كلمات المستوى
  /// (الأولوية للي لسه متعلمش)، والدوسة تفتح شاشة الكلمة.
  Widget _todayWordCard(BuildContext context, String level) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    final entry = todaysWord(level, progress.learnedWords);
    if (entry == null) return const SizedBox.shrink();
    // البطاقة كلها قابلة للضغط، مش الزر الطرفي بس
    return Card(
      child: ListTile(
        minTileHeight: 64,
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.secondaryContainer,
          child: Icon(Icons.today, color: theme.colorScheme.secondary),
        ),
        title: Text(s.todaysWord,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            '${entry.word} — ${entry.meaningAr}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        trailing: Icon(
          LanguageScope.of(context).isArabic
              ? Icons.arrow_back_ios
              : Icons.arrow_forward_ios,
          size: 18,
        ),
        onTap: () => _open(
          context,
          WordOfDayScreen(
            progress: progress,
            dictService: dictService,
            ttsService: ttsService,
            onProgressChanged: onProgressChanged,
            initialEntry: entry,
          ),
        ),
      ),
    );
  }

  Widget _reviewBanner(BuildContext context, int dueCount) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    // البانر كله قابل للضغط، مش الزر الطرفي بس
    return Card(
      color: theme.colorScheme.tertiaryContainer,
      child: ListTile(
        minTileHeight: 64,
        leading: Icon(Icons.alarm, color: theme.colorScheme.tertiary),
        title: Text(
          s.reviewDueCount(dueCount),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(s.startReview),
        trailing: Icon(
          LanguageScope.of(context).isArabic
              ? Icons.arrow_back_ios
              : Icons.arrow_forward_ios,
          size: 18,
        ),
        onTap: () => _open(
          context,
          MyWordsScreen(
            progress: progress,
            srs: srsStore,
            ttsService: ttsService,
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: Theme.of(context)
            .textTheme
            .titleMedium
            ?.copyWith(fontWeight: FontWeight.w900),
      ),
    );
  }

  Widget _featureButton(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      child: ListTile(
        minTileHeight: 64,
        leading:
            Icon(icon, size: 32, color: Theme.of(context).colorScheme.primary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
        trailing: Icon(
          LanguageScope.of(context).isArabic
              ? Icons.arrow_back_ios
              : Icons.arrow_forward_ios,
          size: 16,
        ),
        onTap: onTap,
      ),
    );
  }
}
