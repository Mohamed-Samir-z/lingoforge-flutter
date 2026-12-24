import 'dart:math';

import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../data/word_bank.dart';
import '../l10n/app_language.dart';
import '../models/user_progress.dart';
import '../models/word_entry.dart';
import '../services/tts_service.dart';
import '../utils/game_logic.dart';
import '../widgets/app_background.dart';
import '../services/sound_service.dart';

import '../widgets/mascot.dart';
import '../widgets/mascot_reaction.dart';

/// لعبة "رتّب الحروف": كلمة من بنك الكلمات (عند مستوى المستخدم
/// أو أقل) حروفها متلخبطة في شرايح قابلة للدوس، والمستخدم يدوس
/// الحروف بالترتيب الصح عشان يبني الكلمة. المعنى العربي تلميح.
/// ١٠ جولات، نقاط وXP، ولينجو بيتفاعل مع كل محاولة.
class WordScrambleScreen extends StatefulWidget {
  final UserProgress progress;
  final TtsService ttsService;
  final VoidCallback onProgressChanged;

  const WordScrambleScreen({
    super.key,
    required this.progress,
    required this.ttsService,
    required this.onProgressChanged,
  });

  @override
  State<WordScrambleScreen> createState() => _WordScrambleScreenState();
}

class _WordScrambleScreenState extends State<WordScrambleScreen> {
  static const _totalRounds = 10;

  final Random _random = Random();

  late WordEntry _entry;
  late List<int> _chipOrder; // ترتيب عرض الحروف (فهارس في كلمة الهدف)
  final List<int> _picked = []; // الفهارس اللي اتداست بالترتيب
  int _round = 1;
  int _score = 0;
  bool? _feedbackCorrect; // null = لسه بيبني الكلمة
  bool _finished = false;
  int _wrongAttempts = 0;
  bool _checking = false;
  bool _awarded = false;
  final ActionGuard _nextGuard = ActionGuard();

  // كلمات ظهرت في الجلسة دي — مبتتكررش قبل ما المجموعة تخلص
  final Set<String> _shownWords = {};

  String get _level => widget.progress.level ?? 'A1';
  String get _word => _entry.word;

  @override
  void initState() {
    super.initState();
    _newRound();
  }

  void _newRound() {
    var pool = wordsUpToLevel(_level).where((e) => e.word.length >= 4).toList();
    if (pool.isEmpty) pool = wordsUpToLevel(_level);
    var fresh = pool.where((e) => !_shownWords.contains(e.word)).toList();
    if (fresh.isEmpty) {
      _shownWords.clear();
      fresh = pool.where((e) => e.word != _entry.word).toList();
      if (fresh.isEmpty) fresh = pool;
    }
    _entry = fresh[_random.nextInt(fresh.length)];
    _shownWords.add(_entry.word);
    // النص المخلوط الظاهر مختلف فعلًا عن الكلمة حتى مع حروف مكررة.
    _chipOrder = scrambleOrder(_word, random: _random);
    _picked.clear();
    _feedbackCorrect = null;
    _wrongAttempts = 0;
    _checking = false;
    _awarded = false;
  }

  void _tapChip(int chipPos) {
    if (_feedbackCorrect == true || _finished || _checking) return;
    final letterIndex = _chipOrder[chipPos];
    if (_picked.contains(letterIndex)) return;
    setState(() {
      _picked.add(letterIndex);
      _feedbackCorrect = null;
    });
  }

  void _clear() {
    if (_feedbackCorrect == true || _checking) return;
    setState(() {
      _picked.clear();
      _feedbackCorrect = null;
    });
  }

  Future<void> _check() async {
    // منع double submit: ضغطة واحدة بس لكل محاولة، ومكافأة واحدة
    // لكل جولة مهما اتكررت الضغطات.
    if (_checking || _awarded || _finished) return;
    if (_picked.length != _word.length) return;
    _checking = true;
    final entry = _entry;
    final built = _picked.map((i) => _word[i]).join();
    final correct = built.toLowerCase() == _word.toLowerCase();
    if (!correct) _wrongAttempts++;
    setState(() => _feedbackCorrect = correct);
    if (correct) {
      SoundService.instance.correct();
    } else {
      SoundService.instance.wrong();
    }
    if (correct) {
      _awarded = true;
      // المكافأة بتقل مع المحاولات الغلط (10/7/5/3) من غير صفر.
      final reward = scrambleReward(_wrongAttempts);
      _score += reward.score;
      await widget.progress.markLearned(entry.word);
      await widget.progress
          .addReward(xpGain: reward.xp, pointsGain: reward.points);
      widget.onProgressChanged();
      if (mounted && _entry.word == entry.word) {
        widget.ttsService.pronounce(entry.word);
      }
    }
    _checking = false;
  }

  void _next() {
    if (!_nextGuard.tryAcquire() || _finished || _checking) return;
    if (_round >= _totalRounds) {
      widget.progress.recordBestScore('scramble', _score);
      setState(() => _finished = true);
      SoundService.instance.win();
    } else {
      setState(() {
        _round++;
        _newRound();
      });
    }
  }

  void _skip() => _next();

  void _restart() {
    setState(() {
      _round = 1;
      _score = 0;
      _finished = false;
      _shownWords.clear();
      _newRound();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    return Scaffold(
      appBar: AppBar(title: Text(s.scrambleTitle)),
      body: AppBackground(
        child: _finished ? _finishedView(context) : _gameView(context),
      ),
    );
  }

  Widget _gameView(BuildContext context) {
    final lang = LanguageScope.of(context);
    final s = lang.strings;
    final theme = Theme.of(context);
    final solved = _feedbackCorrect == true;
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
          ],
        ),
        const SizedBox(height: 12),
        Center(
          child: MascotReaction(
            mood: _feedbackCorrect == null
                ? MascotMood.normal
                : _feedbackCorrect!
                    ? MascotMood.happy
                    : MascotMood.sad,
            trigger: _round * 100 +
                _picked.length +
                (_feedbackCorrect == null ? 0 : 50),
            size: 76,
          ),
        ),
        const SizedBox(height: 8),
        Text(s.scrambleInstruction, textAlign: TextAlign.center),
        const SizedBox(height: 6),
        Text(
          s.hangmanHint(_entry.meaningAr),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        // الكلمة اللي المستخدم بيبنيها
        Directionality(
          textDirection: TextDirection.ltr,
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            children: List.generate(_word.length, (i) {
              final filled = i < _picked.length;
              return Container(
                width: 48,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: solved
                      ? theme.feedback.successContainer
                      : theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: solved
                        ? theme.feedback.success
                        : theme.colorScheme.primary.withOpacity(0.4),
                  ),
                ),
                child: Text(
                  filled ? _word[_picked[i]].toUpperCase() : '',
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 24),
        // شرايح الحروف المتلخبطة
        Directionality(
          textDirection: TextDirection.ltr,
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: List.generate(_chipOrder.length, (chipPos) {
              final letterIndex = _chipOrder[chipPos];
              final used = _picked.contains(letterIndex);
              return ActionChip(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                label: Text(
                  _word[letterIndex].toUpperCase(),
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold),
                ),
                onPressed: used ? null : () => _tapChip(chipPos),
                backgroundColor: used
                    ? theme.colorScheme.surfaceContainerHighest
                    : theme.colorScheme.secondaryContainer,
              );
            }),
          ),
        ),
        const SizedBox(height: 20),
        if (_feedbackCorrect != null)
          _feedbackCard(context, solved)
        else
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _picked.isEmpty ? null : _clear,
                  child: Text(s.clearLetters),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: _picked.length == _word.length ? _check : null,
                  child: Text(s.checkAnswer),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextButton(
                  onPressed: _skip,
                  child: Text(s.skipRound),
                ),
              ),
            ],
          ),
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
                correct ? s.correctMsg : s.wrongFeedback,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: fg,
                ),
              ),
              if (correct) ...[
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
              ] else ...[
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _clear,
                  child: Text(s.retry),
                ),
              ],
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
