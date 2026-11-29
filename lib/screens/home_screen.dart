import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../data/word_bank.dart';
import '../l10n/app_language.dart';
import '../models/user_progress.dart';
import '../services/dictionary_service.dart';
import '../services/notification_service.dart';
import '../services/sound_service.dart';
import '../services/srs_store.dart';
import '../services/tts_service.dart';
import '../widgets/app_background.dart';
import '../widgets/mascot.dart';
import '../widgets/motion.dart';
import 'daily_challenge_screen.dart';
import 'dictionary_screen.dart';
import 'guess_game_screen.dart';
import 'hangman_screen.dart';
import 'listen_type_game_screen.dart';
import 'meaning_match_screen.dart';
import 'sentence_game_screen.dart';
import 'true_false_game_screen.dart';
import 'my_words_screen.dart';
import 'phrases_screen.dart';
import 'scramble_game_screen.dart';
import 'stats_screen.dart';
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

  const HomeScreen({
    super.key,
    required this.progress,
    required this.dictService,
    required this.ttsService,
    required this.srsStore,
    required this.onProgressChanged,
    required this.onRetakePlacement,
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
              icon: Icons.library_books,
              title: s.myWordsTitle,
              subtitle: s.myWordsSubtitle,
              onTap: () => _open(
                context,
                MyWordsScreen(
                  progress: progress,
                  srs: srsStore,
                  ttsService: ttsService,
                ),
              ),
            ),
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
            _featureButton(
              context,
              icon: Icons.chat_bubble_outline,
              title: s.phrasesTitle,
              subtitle: s.phrasesSubtitle,
              onTap: () => _open(
                context,
                PhrasesScreen(ttsService: ttsService),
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
              icon: Icons.bar_chart,
              title: s.statsTitle,
              subtitle: s.statsSubtitle,
              onTap: () => _open(
                context,
                StatsScreen(progress: progress),
              ),
            ),
            const SizedBox(height: 12),
            _sectionTitle(context, s.gamesSection),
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
            _featureButton(
              context,
              icon: Icons.hearing,
              title: s.listenTypeTitle,
              subtitle: s.listenTypeSubtitle,
              onTap: () => _open(
                context,
                ListenTypeGameScreen(
                  progress: progress,
                  ttsService: ttsService,
                  onProgressChanged: onProgressChanged,
                ),
              ),
            ),
            _featureButton(
              context,
              icon: Icons.fact_check,
              title: s.trueFalseTitle,
              subtitle: s.trueFalseSubtitle,
              onTap: () => _open(
                context,
                TrueFalseGameScreen(
                  progress: progress,
                  ttsService: ttsService,
                  onProgressChanged: onProgressChanged,
                ),
              ),
            ),
            _featureButton(
              context,
              icon: Icons.edit_note,
              title: s.sentenceTitle,
              subtitle: s.sentenceSubtitle,
              onTap: () => _open(
                context,
                SentenceGameScreen(
                  progress: progress,
                  ttsService: ttsService,
                  onProgressChanged: onProgressChanged,
                ),
              ),
            ),
            const SizedBox(height: 12),
            const _ReminderTile(),
            const SizedBox(height: 12),
            const _SoundTile(),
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
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => screen));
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
    final idx = cefrLevels.indexOf(level);
    final nextLevel =
        (idx >= 0 && idx < cefrLevels.length - 1) ? cefrLevels[idx + 1] : null;
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0E9488), Color(0xFF6C4CF1)],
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
                        s.levelLabel(level),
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
                        style: const TextStyle(color: Colors.white70),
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
                    '${progress.streak}'),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              nextLevel != null
                  ? s.levelProgressNote(nextLevel)
                  : s.topLevelNote,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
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
                fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white)),
        Text(label,
            style: const TextStyle(color: Colors.white70, fontSize: 12)),
      ],
    );
  }

  /// كلمة النهاردة: اختيار حتمي حسب التاريخ من كلمات المستوى
  /// (الأولوية للي لسه متعلمش)، والدوسة تفتح شاشة الكلمة.
  Widget _todayWordCard(BuildContext context, String level) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    final pool = wordsForLevel(level);
    if (pool.isEmpty) return const SizedBox.shrink();
    final fresh =
        pool.where((e) => !progress.learnedWords.contains(e.word)).toList();
    final source = fresh.isNotEmpty ? fresh : pool;
    final now = DateTime.now();
    final dayIndex = now.difference(DateTime(now.year)).inDays;
    final entry = source[dayIndex % source.length];
    return Card(
      child: ListTile(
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        trailing: TextButton(
          onPressed: () => _open(
            context,
            WordOfDayScreen(
              progress: progress,
              dictService: dictService,
              ttsService: ttsService,
              onProgressChanged: onProgressChanged,
            ),
          ),
          child: Text(s.seeWord),
        ),
      ),
    );
  }

  Widget _reviewBanner(BuildContext context, int dueCount) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.tertiaryContainer,
      child: ListTile(
        leading: Icon(Icons.alarm, color: theme.colorScheme.tertiary),
        title: Text(
          s.reviewDueCount(dueCount),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        trailing: FilledButton.tonal(
          onPressed: () => _open(
            context,
            MyWordsScreen(
              progress: progress,
              srs: srsStore,
              ttsService: ttsService,
            ),
          ),
          child: Text(s.startReview),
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
        leading: Icon(icon,
            size: 32, color: Theme.of(context).colorScheme.primary),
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

/// مفتاح المؤثرات الصوتية — حالة محلية مستقلة.
class _SoundTile extends StatefulWidget {
  const _SoundTile();

  @override
  State<_SoundTile> createState() => _SoundTileState();
}

class _SoundTileState extends State<_SoundTile> {
  bool _on = SoundService.instance.enabled;

  @override
  void initState() {
    super.initState();
    SoundService.instance.loadPref().then((_) {
      if (mounted) setState(() => _on = SoundService.instance.enabled);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    return Card(
      child: SwitchListTile(
        secondary: Icon(Icons.music_note,
            color: Theme.of(context).colorScheme.primary),
        title: Text(s.soundEffects,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(_on ? s.soundEffectsOn : s.soundEffectsOff),
        value: _on,
        onChanged: (v) {
          setState(() => _on = v);
          SoundService.instance.setEnabled(v);
        },
      ),
    );
  }
}

/// مفتاح التذكير اليومي (٧ مساءً) — حالة محلية مستقلة.
class _ReminderTile extends StatefulWidget {
  const _ReminderTile();

  @override
  State<_ReminderTile> createState() => _ReminderTileState();
}

class _ReminderTileState extends State<_ReminderTile> {
  final NotificationService _service = NotificationService();
  bool _on = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _service.isEnabled().then((v) {
      if (mounted) {
        setState(() {
          _on = v;
          _loaded = true;
        });
      }
    });
  }

  Future<void> _toggle(bool value) async {
    final s = LanguageScope.of(context).strings;
    setState(() => _on = value);
    final ok = await _service.setEnabled(
        value, s.reminderNotifTitle, s.reminderNotifBody);
    if (!ok && mounted) {
      setState(() => _on = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    return Card(
      child: SwitchListTile(
        secondary: Icon(Icons.notifications_active,
            color: Theme.of(context).colorScheme.primary),
        title: Text(s.reminderTitle,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(_on ? s.reminderOn : s.reminderOff),
        value: _on,
        onChanged: _loaded ? _toggle : null,
      ),
    );
  }
}
