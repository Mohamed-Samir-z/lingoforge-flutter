import 'package:flutter/material.dart';

import '../data/word_bank.dart';
import '../l10n/app_language.dart';
import '../models/user_progress.dart';
import '../widgets/app_background.dart';

/// شاشة تقدّمي: إجماليات (XP/نقاط/التزام/كلمات)، رسم أعمدة
/// بسيط لـ XP آخر 7 أيام، الكلمات المتعلمة حسب المستوى،
/// وأفضل نتائج الألعاب.
class StatsScreen extends StatelessWidget {
  final UserProgress progress;

  const StatsScreen({super.key, required this.progress});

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
                _statCard(context, '⭐', '${progress.xp}', s.totalXp),
                _statCard(context, '🏅', '${progress.points}', s.pointsLabel),
                _statCard(context, '🔥', '${progress.streak}', s.streakLabel),
                _statCard(context, '📚', '${progress.learnedWords.length}',
                    s.myWordsTitle),
              ],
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
        return '${s.hangmanTitle} 🏆';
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
      default:
        return key;
    }
  }

  Widget _statCard(
      BuildContext context, String emoji, String value, String label) {
    final theme = Theme.of(context);
    return Expanded(
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Column(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 18)),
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
