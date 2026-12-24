import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../data/word_bank.dart';
import '../l10n/app_language.dart';
import '../models/user_progress.dart';
import '../services/badges.dart';
import '../services/dict_library.dart';
import '../widgets/app_background.dart';

/// السلسلة المعروضة: لو آخر يوم لعب قبل امبارح، السلسلة انتهت
/// وبتتعرض صفر بدل ما تفضل باينة كأنها حية. لو مفيش تاريخ
/// محفوظ أصلًا (بيانات قديمة) بنعرض القيمة زي ما هي.
int displayStreak(UserProgress progress, {DateTime? now}) {
  final last = progress.lastPlayedDay;
  if (last == null) return progress.streak;
  final lastDate = DateTime.tryParse(last);
  if (lastDate == null) return progress.streak;
  final today = now ?? DateTime.now();
  final todayDate = DateTime(today.year, today.month, today.day);
  final lastDay = DateTime(lastDate.year, lastDate.month, lastDate.day);
  final diff = todayDate.difference(lastDay).inDays;
  return (diff == 0 || diff == 1) ? progress.streak : 0;
}

/// شاشة تقدّمي: إجماليات (XP/نقاط/التزام/كلمات)، هدف XP
/// الأسبوعي، رسم أعمدة بسيط لـ XP آخر 7 أيام، الكلمات المتعلمة
/// حسب المستوى، أفضل نتائج كل لعبة بوحدتها، والإنجازات.
class StatsScreen extends StatefulWidget {
  final UserProgress progress;

  const StatsScreen({super.key, required this.progress});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> with WidgetsBindingObserver {
  int _weeklyGoal = WeeklyGoal.defaultGoal;
  bool _loadingGoal = false;

  UserProgress get progress => widget.progress;

  /// إجمالي كلمات كل مستوى — البنك ثابت فبيتحسب مرة واحدة.
  static final Map<String, int> _levelTotals = {
    for (final level in cefrLevels) level: wordsForLevel(level).length,
  };

  /// ترتيب ثابت لعرض أفضل النتائج: وحدات الألعاب مختلفة
  /// (نقاط/مرات فوز/صح في ٦٠ ثانية) فترتيبها بالأرقام مضلل.
  static const List<String> _gameOrder = [
    'guess',
    'hangman',
    'scramble',
    'meaning',
    'listen',
    'truefalse',
    'sentence',
  ];

  /// ألعاب مخفية مؤقتًا: نتيجتها القديمة متتعرضش في التقدّم
  /// لحد ما اللعبة ترجع تظهر في تبويب الألعاب.
  static const Set<String> _hiddenScoreKeys = {'speed'};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reloadGoal();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didUpdateWidget(StatsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // التبويبات عايشة في IndexedStack: الرجوع لتبويب Progress
    // أو أي تغير في progress بيعيد بناء الودجت، فبنعيد تحميل
    // الهدف بدل ما يفضل قديم من initState لحد إعادة التشغيل.
    _reloadGoal();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _reloadGoal();
  }

  Future<void> _reloadGoal() async {
    if (_loadingGoal) return;
    _loadingGoal = true;
    try {
      final value = await WeeklyGoal.load();
      if (mounted && value != _weeklyGoal) {
        setState(() => _weeklyGoal = value);
      }
    } finally {
      _loadingGoal = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    // حسابات مرة واحدة لكل build بدل تكرارها في كل صف/بطاقة
    final xpWeek = progress.xpThisWeek();
    final learnedByLevel = <String, int>{};
    for (final word in progress.learnedWords) {
      final entry = bankWord(word);
      if (entry != null) {
        learnedByLevel[entry.level] = (learnedByLevel[entry.level] ?? 0) + 1;
      }
    }
    final weekDays = _lastSevenDays();
    return Scaffold(
      appBar: AppBar(title: Text(s.statsTitle)),
      body: AppBackground(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _totalsRow(context),
            const SizedBox(height: 10),
            Text(s.xpPointsNote, style: theme.textTheme.bodySmall),
            const SizedBox(height: 20),
            _sectionTitle(context, s.weeklyGoalLabel),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(s.weeklyGoalProgress(xpWeek, _weeklyGoal)),
                    const SizedBox(height: 8),
                    Semantics(
                      label: s.weeklyGoalProgress(xpWeek, _weeklyGoal),
                      child: LinearProgressIndicator(
                        value: _weeklyGoal == 0
                            ? 0
                            : (xpWeek / _weeklyGoal).clamp(0.0, 1.0),
                        minHeight: 10,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    if (_weeklyGoal > 0 && xpWeek >= _weeklyGoal) ...[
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
            _sectionTitle(context, s.xpThisWeek),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
                child: _weekChart(context, weekDays),
              ),
            ),
            const SizedBox(height: 20),
            _sectionTitle(context, s.wordsByLevel),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    for (final level in cefrLevels)
                      _levelRow(
                        context,
                        level,
                        learnedByLevel[level] ?? 0,
                        _levelTotals[level] ?? 0,
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            _sectionTitle(context, s.bestScores),
            const SizedBox(height: 6),
            Text(s.bestScoresNote, style: theme.textTheme.bodySmall),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: progress.bestScores.isEmpty
                    ? Text(s.noScoresYet)
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final e in _orderedScores())
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Text(
                                '${s.bestScoreLine(_gameName(s, e.key), e.value)}'
                                ' ${s.bestScoreUnit(e.key)}',
                                style: theme.textTheme.bodyLarge,
                              ),
                            ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 20),
            _sectionTitle(context, s.badgesTitle),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final b in allAchievements) _badgeChip(context, b),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Text(
      title,
      style: Theme.of(context)
          .textTheme
          .titleMedium
          ?.copyWith(fontWeight: FontWeight.bold),
    );
  }

  /// بطاقات الإجماليات: ٤ في صف، و٢×٢ مع تكبير خط كبير
  /// عشان النص ميفيضش بره البطاقات.
  Widget _totalsRow(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final cards = <Widget>[
      _statCard(context, Icons.star, '${progress.xp}', s.totalXp),
      _statCard(
          context, Icons.monetization_on, '${progress.points}', s.pointsLabel),
      _statCard(context, Icons.local_fire_department,
          '${displayStreak(progress)}', s.streakLabel),
      _statCard(context, Icons.menu_book, '${progress.learnedWords.length}',
          s.myWordsTitle),
    ];
    final scaled = MediaQuery.textScalerOf(context).scale(14);
    if (scaled > 20) {
      return Column(
        children: [
          Row(children: [cards[0], cards[1]]),
          const SizedBox(height: 6),
          Row(children: [cards[2], cards[3]]),
        ],
      );
    }
    return Row(children: cards);
  }

  Widget _badgeChip(BuildContext context, Achievement b) {
    final theme = Theme.of(context);
    final ar = LanguageScope.of(context).isArabic;
    final unlocked = b.unlocked(progress);
    final current = b.current(progress);
    final color =
        unlocked ? theme.colorScheme.primary : theme.colorScheme.outline;
    return Tooltip(
      message: '${b.desc(ar)} — $current/${b.target}',
      child: Semantics(
        label: '${b.title(ar)}: $current/${b.target}',
        child: Container(
          constraints: const BoxConstraints(minWidth: 96, maxWidth: 160),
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
                '$current/${b.target}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// أفضل النتائج بترتيب ألعاب ثابت (مش مترتبة بالأرقام،
  /// لأن وحداتها مختلفة)، وأي مفاتيح غريبة بعدها أبجديًا.
  List<MapEntry<String, int>> _orderedScores() {
    final known = <MapEntry<String, int>>[
      for (final key in _gameOrder)
        if (progress.bestScores.containsKey(key))
          MapEntry(key, progress.bestScores[key]!),
    ];
    final unknownKeys = progress.bestScores.keys
        .where((k) => !_gameOrder.contains(k) && !_hiddenScoreKeys.contains(k))
        .toList()
      ..sort();
    return [
      ...known,
      for (final key in unknownKeys) MapEntry(key, progress.bestScores[key]!),
    ];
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
      child: Semantics(
        label: '$label: $value',
        child: Card(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Column(
              children: [
                Icon(icon,
                    size: 20, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w900),
                  ),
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
      ),
    );
  }

  List<(String, int)> _lastSevenDays() {
    final days = <(String, int)>[];
    final now = DateTime.now();
    for (var i = 6; i >= 0; i--) {
      final d = now.subtract(Duration(days: i));
      final key =
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      days.add((key, progress.xpLog[key] ?? 0));
    }
    return days;
  }

  Widget _weekChart(BuildContext context, List<(String, int)> days) {
    final theme = Theme.of(context);
    final maxXp = days.map((e) => e.$2).fold(1, (a, b) => a > b ? a : b);
    const weekDaysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const weekDaysAr = [
      'إثنين',
      'ثلاثاء',
      'أربعاء',
      'خميس',
      'جمعة',
      'سبت',
      'أحد'
    ];
    final arabic = LanguageScope.of(context).isArabic;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (key, xp) in days)
          Expanded(
            child: Semantics(
              label:
                  '${(arabic ? weekDaysAr : weekDaysEn)[DateTime.parse(key).weekday - 1]}: $xp XP',
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('$xp', style: theme.textTheme.bodySmall),
                  ),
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
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      (arabic
                          ? weekDaysAr
                          : weekDaysEn)[DateTime.parse(key).weekday - 1],
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _levelRow(BuildContext context, String level, int learned, int total) {
    final theme = Theme.of(context);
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
            child: Semantics(
              label: '$level: $learned / $total',
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : learned / total,
                minHeight: 10,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text('$learned / $total', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
