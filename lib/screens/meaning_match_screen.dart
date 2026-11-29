import 'dart:math';

import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../data/word_bank.dart';
import '../l10n/app_language.dart';
import '../models/user_progress.dart';
import '../models/word_entry.dart';
import '../services/tts_service.dart';
import '../widgets/app_background.dart';
import '../services/sound_service.dart';

import '../widgets/mascot.dart';
import '../widgets/mascot_reaction.dart';

/// لعبة "المعنى الصح": بنعرض كلمة إنجليزية من بنك الكلمات عند
/// مستوى المستخدم، وأربع اختيارات لمعناها بالعربي — يختار الصح.
/// ١٠ جولات، بنحسب سلسلة الإجابات الصح المتتالية (streak)،
/// ونقاط وXP، وتغذية راجعة فورية بالألوان ورد فعل لينجو.
class MeaningMatchScreen extends StatefulWidget {
  final UserProgress progress;
  final TtsService ttsService;
  final VoidCallback onProgressChanged;

  const MeaningMatchScreen({
    super.key,
    required this.progress,
    required this.ttsService,
    required this.onProgressChanged,
  });

  @override
  State<MeaningMatchScreen> createState() => _MeaningMatchScreenState();
}

class _MeaningMatchScreenState extends State<MeaningMatchScreen> {
  static const _totalRounds = 10;

  final Random _random = Random();

  late WordEntry _entry;
  late List<String> _options; // معانٍ عربية — واحدة بس صح
  int _round = 1;
  int _score = 0;
  int _streak = 0;
  int _bestStreak = 0;
  String? _selected;
  bool _finished = false;

  // كلمات ظهرت في الجلسة دي — مبتتكررش قبل ما المجموعة تخلص
  final Set<String> _shownWords = {};

  String get _level => widget.progress.level ?? 'A1';
  bool get _answered => _selected != null;
  bool get _wasCorrect => _selected == _entry.meaningAr;

  @override
  void initState() {
    super.initState();
    _newRound();
  }

  void _newRound() {
    var pool = wordsForLevel(_level);
    if (pool.isEmpty) pool = wordsUpToLevel(_level);
    var fresh = pool.where((e) => !_shownWords.contains(e.word)).toList();
    if (fresh.isEmpty) {
      _shownWords.clear();
      fresh = pool.where((e) => e.word != _entry.word).toList();
      if (fresh.isEmpty) fresh = pool;
    }
    _entry = fresh[_random.nextInt(fresh.length)];
    _shownWords.add(_entry.word);
    // ٣ معاني غلط مميزة من كلمات تانية (يفضّل من نفس المستوى)
    final meanings = <String>{_entry.meaningAr};
    final others = pool.where((e) => e.word != _entry.word).toList()
      ..shuffle(_random);
    for (final other in others) {
      if (meanings.length >= 4) break;
      meanings.add(other.meaningAr);
    }
    if (meanings.length < 4) {
      final rest = wordBank.where((e) => e.word != _entry.word).toList()
        ..shuffle(_random);
      for (final other in rest) {
        if (meanings.length >= 4) break;
        meanings.add(other.meaningAr);
      }
    }
    _options = meanings.toList()..shuffle(_random);
    _selected = null;
  }

  Future<void> _answer(String meaning) async {
    if (_answered || _finished) return;
    final correct = meaning == _entry.meaningAr;
    setState(() {
      _selected = meaning;
      if (correct) {
        _score += 10;
        _streak++;
        if (_streak > _bestStreak) _bestStreak = _streak;
      } else {
        _streak = 0;
      }
    });
    if (correct) {
      SoundService.instance.correct();
    } else {
      SoundService.instance.wrong();
    }
    if (correct) {
      await widget.progress.markLearned(_entry.word);
      await widget.progress.addReward(xpGain: 10, pointsGain: 5);
      widget.onProgressChanged();
    }
    widget.ttsService.pronounce(_entry.word);
  }

  void _next() {
    if (_round >= _totalRounds) {
      widget.progress.recordBestScore('meaning', _score);
      setState(() => _finished = true);
      SoundService.instance.win();
    } else {
      setState(() {
        _round++;
        _newRound();
      });
    }
  }

  void _restart() {
    setState(() {
      _round = 1;
      _score = 0;
      _streak = 0;
      _bestStreak = 0;
      _finished = false;
      _shownWords.clear();
      _newRound();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    return Scaffold(
      appBar: AppBar(title: Text(s.meaningMatchTitle)),
      body: AppBackground(
        child: _finished ? _finishedView(context) : _gameView(context),
      ),
    );
  }

  Widget _gameView(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('${s.roundLabel(_round)} / $_totalRounds',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Text('${s.score}: $_score',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(s.streakCount(_streak),
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 12),
        Center(
          child: MascotReaction(
            mood: !_answered
                ? MascotMood.normal
                : _wasCorrect
                    ? MascotMood.happy
                    : MascotMood.sad,
            trigger: _round * 10 + (_answered ? 1 : 0),
            size: 76,
          ),
        ),
        const SizedBox(height: 12),
        Card(
          color: theme.colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    _entry.word,
                    style: theme.textTheme.headlineMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 4),
                Text('${_entry.partOfSpeech} • ${_entry.level}'),
                const SizedBox(height: 8),
                IconButton(
                  icon: const Icon(Icons.volume_up),
                  tooltip: s.listen,
                  onPressed: () => widget.ttsService.pronounce(_entry.word),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        ..._options.map((meaning) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _optionButton(context, meaning),
            )),
        if (_answered) ...[
          const SizedBox(height: 6),
          _feedbackCard(context),
        ],
      ],
    );
  }

  Widget _optionButton(BuildContext context, String meaning) {
    final theme = Theme.of(context);
    Color? bg;
    if (_answered) {
      if (meaning == _entry.meaningAr) {
        bg = theme.feedback.successContainer;
      } else if (meaning == _selected) {
        bg = theme.colorScheme.errorContainer;
      }
    }
    return OutlinedButton(
      onPressed: _answered ? null : () => _answer(meaning),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        backgroundColor: bg,
        side: BorderSide(
          color: _answered && meaning == _entry.meaningAr
              ? theme.feedback.success
              : theme.colorScheme.outline,
        ),
      ),
      child: Text(meaning, style: const TextStyle(fontSize: 17)),
    );
  }

  Widget _feedbackCard(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    final bg = _wasCorrect
        ? theme.feedback.successContainer
        : theme.colorScheme.errorContainer;
    final fg = _wasCorrect
        ? theme.feedback.onSuccessContainer
        : theme.colorScheme.onErrorContainer;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.85, end: 1),
      duration: const Duration(milliseconds: 250),
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: Card(
        color: bg,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text(
                _wasCorrect
                    ? s.correctMsg
                    : s.correctMeaningWas(_entry.meaningAr),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: fg,
                ),
              ),
              const SizedBox(height: 6),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(_entry.definitionEn,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontStyle: FontStyle.italic)),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _next,
                child: Text(s.nextRound),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _finishedView(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const LingoMascot(mood: MascotMood.celebrating, size: 110),
            const SizedBox(height: 16),
            Text(s.gameOverTitle,
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(s.finalScore(_score),
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(s.streakCount(_bestStreak),
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _restart,
              child: Text(s.playAgain),
            ),
          ],
        ),
      ),
    );
  }
}
