import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../data/word_bank.dart';
import '../l10n/app_language.dart';
import '../models/user_progress.dart';
import '../services/badges.dart';
import '../services/dict_library.dart';
import '../widgets/app_background.dart';

/// شاشة تقدّمي: إجماليات (XP/نقاط/التزام/كلمات)، رسم أعمدة
/// بسيط لـ XP آخر 7 أيام، الكلمات المتعلمة حسب المستوى،
/// وأفضل نتائج الألعاب.
class StatsScreen extends StatefulWidget {
  final UserProgress progress;

  const StatsScreen({super.key, required this.progress});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  int _weeklyGoal = WeeklyGoal.defaultGoal;

  UserProgress get progress => widget.progress;

  @override
  void initState() {
    super.initState();
    WeeklyGoal.load().then((v) {
      if (mounted) setState(() => _weeklyGoal = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.statsTitle)),
      body: AppBackground(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                _statCard(context, Icons.star, '${progress.xp}', s.totalXp),
                _statCard(context, Icons.monetization_on, '${progress.points}',
                    s.pointsLabel),
                _statCard(context, Icons.local_fire_department,
                    '${progress.streak}', s.streakLabel),
                _statCard(context, Icons.menu_book,
                    '${progress.learnedWords.length}', s.myWordsTitle),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              s.weeklyGoalLabel,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(s.weeklyGoalProgress(
                        progress.xpThisWeek(), _weeklyGoal)),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: _weeklyGoal == 0
                          ? 0
                          : (progress.xpThisWeek() / _weeklyGoal)
                              .clamp(0.0, 1.0),
                      minHeight: 10,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    if (progress.xpThisWeek() >= _weeklyGoal) ...[
                      const SizedBox(height: 8),
                      Text(s.weeklyGoalDone,
                          style: TextStyle(
                              color: theme.feedback.success,
                              fontWeight: FontWeight.bold)),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              s.xpThisWeek,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
                child: _weekChart(context),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              s.wordsByLevel,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    for (final level in cefrLevels)
                      _levelRow(context, level),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              s.bestScores,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: progress.bestScores.isEmpty
                    ? Text(s.noScoresYet)
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final e in _sortedScores())
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Text(
                                s.bestScoreLine(_gameName(s, e.key), e.value),
                                style: theme.textTheme.bodyLarge,
                              ),
                            ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              s.badgesTitle,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final b in allAchievements)
                      _badgeChip(context, b),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _badgeChip(BuildContext context, Achievement b) {
    final theme = Theme.of(context);
    final ar = LanguageScope.of(context).isArabic;
    final unlocked = b.unlocked(progress);
    final color = unlocked
        ? theme.colorScheme.primary
        : theme.colorScheme.outline;
    return Tooltip(
      message:
          '${b.desc(ar)} — ${b.current(progress)}/${b.target}',
      child: Container(
        width: 96,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          border: Border.all(color: color),
          borderRadius: BorderRadius.circular(12),
          color: unlocked
              ? theme.colorScheme.primaryContainer.withOpacity(0.5)
              : null,
        ),
        child: Column(
          children: [
            Icon(b.icon, color: color, size: 28),
            const SizedBox(height: 6),
            Text(
              b.title(ar),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: unlocked ? null : theme.colorScheme.outline,
              ),
            ),
            Text(
              '${b.current(progress)}/${b.target}',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  List<MapEntry<String, int>> _sortedScores() {
    final list = progress.bestScores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return list;
  }

  String _gameName(AppStrings s, String key) {
    switch (key) {
      case 'guess':
        return s.guessGameTitle;
      case 'hangman':
        return s.hangmanTitle;
      case 'scramble':
        return s.scrambleTitle;
      case 'meaning':
        return s.meaningMatchTitle;
      case 'listen':
        return s.listenTypeTitle;
      case 'truefalse':
        return s.trueFalseTitle;
      case 'sentence':
        return s.sentenceTitle;
      case 'speed':
        return s.speedTitle;
      default:
        return key;
    }
  }

  Widget _statCard(
      BuildContext context, IconData icon, String value, String label) {
    final theme = Theme.of(context);
    return Expanded(
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Column(
            children: [
              Icon(icon,
                  size: 20, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 4),
              Text(
                value,
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
              Text(
                label,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _weekChart(BuildContext context) {
    final theme = Theme.of(context);
    final days = <(String, int)>[];
    final now = DateTime.now();
    for (var i = 6; i >= 0; i--) {
      final d = now.subtract(Duration(days: i));
      final key =
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      days.add((key, progress.xpLog[key] ?? 0));
    }
    final maxXp = days.map((e) => e.$2).fold(1, (a, b) => a > b ? a : b);
    const weekDaysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const weekDaysAr = ['إثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت', 'أحد'];
    final arabic = LanguageScope.of(context).isArabic;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (key, xp) in days)
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$xp', style: theme.textTheme.bodySmall),
                const SizedBox(height: 4),
                Container(
                  width: 22,
                  height: 8 + (xp / maxXp) * 72,
                  decoration: BoxDecoration(
                    color: xp > 0
                        ? theme.colorScheme.primary
                        : theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  (arabic ? weekDaysAr : weekDaysEn)[
                      DateTime.parse(key).weekday - 1],
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _levelRow(BuildContext context, String level) {
    final theme = Theme.of(context);
    final total = wordsForLevel(level).length;
    final learned = wordsForLevel(level)
        .where((e) => progress.learnedWords.contains(e.word))
        .length;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              level,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : learned / total,
              minHeight: 10,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const SizedBox(width: 10),
          Text('$learned / $total', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
