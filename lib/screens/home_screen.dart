import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../data/word_bank.dart';
import '../l10n/app_language.dart';
import '../models/user_progress.dart';
import '../services/dictionary_service.dart';
import '../services/tts_service.dart';
import '../widgets/app_background.dart';
import '../widgets/mascot.dart';
import 'dictionary_screen.dart';
import 'guess_game_screen.dart';
import 'hangman_screen.dart';
import 'meaning_match_screen.dart';
import 'scramble_game_screen.dart';
import 'word_of_day_screen.dart';

/// الشاشة الرئيسية: مستوى المستخدم ونقاطه وأيام التزامه،
/// وأزرار لكل مميزات التطبيق، وزر تبديل لغة الواجهة.
class HomeScreen extends StatelessWidget {
  final UserProgress progress;
  final DictionaryService dictService;
  final TtsService ttsService;
  final VoidCallback onProgressChanged;
  final VoidCallback onRetakePlacement;

  const HomeScreen({
    super.key,
    required this.progress,
    required this.dictService,
    required this.ttsService,
    required this.onProgressChanged,
    required this.onRetakePlacement,
  });

  @override
  Widget build(BuildContext context) {
    final lang = LanguageScope.of(context);
    final s = lang.strings;
    final level = progress.level ?? 'A1';
    return Scaffold(
      appBar: AppBar(
        title: Text('${s.appName} 🔥'),
        actions: [
          // زر تبديل المظهر (فاتح / غامق / حسب الجهاز)
          IconButton(
            icon: Icon(ThemeScope.of(context).icon),
            tooltip: s.themeToggleTooltip,
            onPressed: () => ThemeScope.of(context).cycle(),
          ),
          // زر تبديل لغة الواجهة (إنجليزي ⇄ عربي)
          TextButton(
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
            tooltip: s.retakeTestTooltip,
            onPressed: onRetakePlacement,
          ),
        ],
      ),
      body: AppBackground(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _levelCard(context, level),
          const SizedBox(height: 16),
          _featureButton(
            context,
            icon: Icons.lightbulb,
            title: s.wordOfDayTitle,
            subtitle: s.wordOfDaySubtitle,
            onTap: () => _open(
              context,
              WordOfDayScreen(
                progress: progress,
                dictService: dictService,
                ttsService: ttsService,
                onProgressChanged: onProgressChanged,
              ),
            ),
          ),
          _featureButton(
            context,
            icon: Icons.psychology,
            title: s.guessGameTitle,
            subtitle: s.guessGameSubtitle,
            onTap: () => _open(
              context,
              GuessGameScreen(
                progress: progress,
                dictService: dictService,
                ttsService: ttsService,
                onProgressChanged: onProgressChanged,
              ),
            ),
          ),
          _featureButton(
            context,
            icon: Icons.search,
            title: s.dictionaryTitle,
            subtitle: s.dictionarySubtitle,
            onTap: () => _open(
              context,
              DictionaryScreen(
                dictService: dictService,
                ttsService: ttsService,
              ),
            ),
          ),
          _featureButton(
            context,
            icon: Icons.sports_esports,
            title: s.hangmanTitle,
            subtitle: s.hangmanSubtitle,
            onTap: () => _open(
              context,
              HangmanScreen(
                progress: progress,
                ttsService: ttsService,
                onProgressChanged: onProgressChanged,
              ),
            ),
          ),
          _featureButton(
            context,
            icon: Icons.shuffle,
            title: s.scrambleTitle,
            subtitle: s.scrambleSubtitle,
            onTap: () => _open(
              context,
              WordScrambleScreen(
                progress: progress,
                ttsService: ttsService,
                onProgressChanged: onProgressChanged,
              ),
            ),
          ),
          _featureButton(
            context,
            icon: Icons.translate,
            title: s.meaningMatchTitle,
            subtitle: s.meaningMatchSubtitle,
            onTap: () => _open(
              context,
              MeaningMatchScreen(
                progress: progress,
                ttsService: ttsService,
                onProgressChanged: onProgressChanged,
              ),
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

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  Widget _levelCard(BuildContext context, String level) {
    final lang = LanguageScope.of(context);
    final s = lang.strings;
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // لينجو نعسان شوية على الرئيسية (idle)
                const LingoMascot(mood: MascotMood.sleepy, size: 62),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.levelLabel(level),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(lang.isArabic
                          ? levelDescriptionAr(level)
                          : levelDescriptionEn(level)),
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
                    '${progress.streak}'),
              ],
            ),
            const SizedBox(height: 14),
            // تقدّم الـ XP لأقرب ١٠٠ — بيتحرك بنعومة مع كل مكافأة
            Text(s.xpProgress, style: theme.textTheme.bodySmall),
            const SizedBox(height: 6),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(end: (progress.xp % 100) / 100),
              duration: const Duration(milliseconds: 500),
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                borderRadius: BorderRadius.circular(8),
                minHeight: 8,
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
        Icon(icon, size: 22),
        const SizedBox(height: 4),
        Text(value,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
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
        leading: Icon(icon,
            size: 32, color: Theme.of(context).colorScheme.primary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
        // سهم «قدّام» بيتبع اتجاه الواجهة: في العربي (RTL) بيشاور شمال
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
