import 'dart:math';

import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../data/word_bank.dart';
import '../l10n/app_language.dart';
import '../models/user_progress.dart';
import '../models/word_entry.dart';
import '../services/sound_service.dart';
import '../services/tts_service.dart';
import '../utils/game_logic.dart';
import '../widgets/app_background.dart';
import '../widgets/mascot.dart';

/// لعبة "صح ولا غلط": بنعرض كلمة ومعنى عربي — نص المرات المعنى
/// بتاعها فعلًا، ونص المرات معنى كلمة تانية. المستخدم يحكم.
/// ١٠ جولات سريعة بنقاط وسلسلة صح.
class TrueFalseGameScreen extends StatefulWidget {
  final UserProgress progress;
  final TtsService ttsService;
  final VoidCallback onProgressChanged;

  const TrueFalseGameScreen({
    super.key,
    required this.progress,
    required this.ttsService,
    required this.onProgressChanged,
  });

  @override
  State<TrueFalseGameScreen> createState() => _TrueFalseGameScreenState();
}

class _TrueFalseGameScreenState extends State<TrueFalseGameScreen> {
  static const _totalRounds = 10;

  final Random _random = Random();

  late WordEntry _entry;
  late String _shownMeaning;
  late bool _isTrue;
  int _round = 1;
  int _score = 0;
  int _streak = 0;
  bool? _lastCorrect;
  bool _answered = false;
  bool _finished = false;
  final Set<String> _shownWords = {};
  final ActionGuard _nextGuard = ActionGuard();

  String get _level => widget.progress.level ?? 'A1';

  @override
  void initState() {
    super.initState();
    _newRound();
  }

  void _newRound() {
    final pool = wordsUpToLevel(_level);
    var fresh = pool.where((e) => !_shownWords.contains(e.word)).toList();
    if (fresh.isEmpty) {
      _shownWords.clear();
      fresh = pool;
    }
    _entry = fresh[_random.nextInt(fresh.length)];
    _shownWords.add(_entry.word);
    _isTrue = _random.nextBool();
    if (_isTrue) {
      _shownMeaning = _entry.meaningAr;
    } else {
      // معنى غلط فعلًا: لا يشارك معنى الهدف ولا أي بديل منه.
      final others = pickDistractorEntries(_entry, pool,
          count: 1, random: _random, fallbackPool: wordBank);
      _shownMeaning =
          others.isEmpty ? _entry.meaningAr : others.first.meaningAr;
      if (others.isEmpty) _isTrue = true;
    }
    _answered = false;
    _lastCorrect = null;
  }

  Future<void> _answer(bool userSaysTrue) async {
    if (_answered || _finished) return;
    final correct = userSaysTrue == _isTrue;
    setState(() {
      _answered = true;
      _lastCorrect = correct;
      if (correct) {
        _score += 10;
        _streak++;
      } else {
        _streak = 0;
      }
    });
    if (correct) {
      SoundService.instance.correct();
      // احتمال التخمين 50%: مكافأة صغيرة، والكلمة لا تُعلَّم
      // كمتعلمة من إجابة واحدة بلا إثبات أقوى.
      final reward = trueFalseReward();
      await widget.progress
          .addReward(xpGain: reward.xp, pointsGain: reward.points);
      widget.onProgressChanged();
    } else {
      SoundService.instance.wrong();
    }
    widget.ttsService.pronounce(_entry.word);
  }

  void _next() {
    if (!_nextGuard.tryAcquire() || _finished) return;
    if (_round >= _totalRounds) {
      widget.progress.recordBestScore('truefalse', _score);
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
      _finished = false;
      _shownWords.clear();
      _newRound();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    return Scaffold(
      appBar: AppBar(title: Text(s.trueFalseTitle)),
      body: AppBackground(
        child: _finished ? _finishedView(context) : _gameView(context),
      ),
    );
  }

  Widget _gameView(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(s.roundLabel(_round), style: theme.textTheme.titleMedium),
            if (_streak >= 2)
              Text('🔥 $_streak', style: theme.textTheme.titleMedium),
            Text('${s.score}: $_score', style: theme.textTheme.titleMedium),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: _round / _totalRounds),
        const SizedBox(height: 32),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            _entry.word,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 6),
        Text(s.trueFalseSubtitle,
            textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              _shownMeaning,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _answered ? null : () => _answer(true),
                icon: const Icon(Icons.check),
                label: Text(s.trueLabel),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.green.shade600,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: _answered ? null : () => _answer(false),
                icon: const Icon(Icons.close),
                label: Text(s.falseLabel),
                style: FilledButton.styleFrom(
                  backgroundColor: theme.colorScheme.error,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
          ],
        ),
        if (_answered) ...[
          const SizedBox(height: 20),
          _feedbackCard(context, _lastCorrect == true),
        ],
      ],
    );
  }

  Widget _feedbackCard(BuildContext context, bool correct) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    final bg = correct
        ? theme.feedback.successContainer
        : theme.colorScheme.errorContainer;
    final fg = correct
        ? theme.feedback.onSuccessContainer
        : theme.colorScheme.onErrorContainer;
    return Card(
      color: bg,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              correct ? s.correctMsg : s.wrongMsg(_entry.word),
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.bold, color: fg),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text('${_entry.word} = ${_entry.meaningAr}',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              LanguageScope.of(context).isArabic
                  ? 'اللعبة دي مكافأتها صغيرة ومش بتعلّم الكلمة، عشان التخمين فيها ٥٠٪.'
                  : 'This game gives small XP and does not mark the word as learned, since guessing is 50/50.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: _next, child: Text(s.nextRound)),
          ],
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
            const SizedBox(height: 24),
            FilledButton(onPressed: _restart, child: Text(s.playAgain)),
          ],
        ),
      ),
    );
  }
}
