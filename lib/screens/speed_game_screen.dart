import 'dart:async';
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

/// جولة السرعة: 60 ثانية، كلمة إنجليزية و4 معانٍ عربية — كل
/// إجابة صح +10 فورًا والسؤال اللي بعده على طول. النتيجة هي
/// عدد الصح، وبتتسجل كأفضل نتيجة 'speed'.
class SpeedGameScreen extends StatefulWidget {
  final UserProgress progress;
  final TtsService ttsService;
  final VoidCallback onProgressChanged;

  const SpeedGameScreen({
    super.key,
    required this.progress,
    required this.ttsService,
    required this.onProgressChanged,
  });

  @override
  State<SpeedGameScreen> createState() => _SpeedGameScreenState();
}

class _SpeedGameScreenState extends State<SpeedGameScreen> {
  final Random _random = Random();
  Timer? _timer;
  int _secondsLeft = 60;
  bool _started = false;
  bool _finished = false;
  int _correct = 0;
  int _score = 0;
  WordEntry? _current;
  List<String> _options = [];
  String? _picked;
  bool _pickedCorrect = false;
  bool _answering = false;
  int _roundToken = 0;
  int _sessionToken = 0;
  final Set<String> _shownWords = {};

  String get _level => widget.progress.level ?? 'A1';

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    if (_started && !_finished) return;
    _shownWords.clear();
    final token = ++_sessionToken;
    setState(() {
      _started = true;
      _finished = false;
      _secondsLeft = 60;
      _correct = 0;
      _score = 0;
    });
    _next();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || token != _sessionToken || _finished) return;
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 0) _finish();
    });
  }

  void _next() {
    final pool = wordsUpToLevel(_level);
    if (pool.length < 4) return;
    var fresh = pool.where((e) => !_shownWords.contains(e.word)).toList();
    if (fresh.isEmpty) {
      _shownWords.clear();
      fresh = pool.where((e) => e.word != _current?.word).toList();
      if (fresh.isEmpty) fresh = pool;
    }
    final entry = fresh[_random.nextInt(fresh.length)];
    _shownWords.add(entry.word);
    _roundToken++;
    setState(() {
      _current = entry;
      // معانٍ فريدة نصيًا ودلاليًا: معنى الهدف مرة واحدة بس.
      _options = buildMeaningOptions(entry, pool,
          random: _random, fallbackPool: wordBank);
      _picked = null;
      _answering = false;
    });
  }

  Future<void> _answer(String meaning) async {
    if (_finished || _current == null || _picked != null || _answering) {
      return;
    }
    _answering = true;
    final entry = _current!;
    final token = _roundToken;
    final correct = meaning == entry.meaningAr;
    setState(() {
      _picked = meaning;
      _pickedCorrect = correct;
    });
    if (correct) {
      SoundService.instance.correct();
      _correct++;
      _score += 10;
      await widget.progress.markLearned(entry.word);
      await widget.progress.addReward(xpGain: 2, pointsGain: 1);
      widget.onProgressChanged();
    } else {
      SoundService.instance.wrong();
    }
    await Future.delayed(const Duration(milliseconds: 350));
    // نتيجة قديمة (الوقت خلص أو بدأت جولة جديدة) متحرّكش اللعبة.
    if (mounted && !_finished && token == _roundToken) _next();
  }

  void _finish() {
    _timer?.cancel();
    if (_finished) return;
    setState(() => _finished = true);
    SoundService.instance.win();
    widget.progress.recordBestScore('speed', _score).then((_) {
      if (mounted) widget.onProgressChanged();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.speedTitle)),
      body: AppBackground(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: !_started
              ? _introView(context)
              : _finished
                  ? _finishedView(context)
                  : _gameView(context, theme),
        ),
      ),
    );
  }

  Widget _introView(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const LingoMascot(mood: MascotMood.happy, size: 110),
          const SizedBox(height: 16),
          Text(s.speedSubtitle,
              textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _start,
            icon: const Icon(Icons.timer),
            label: Text(s.startChallenge),
          ),
        ],
      ),
    );
  }

  Widget _gameView(BuildContext context, ThemeData theme) {
    final s = LanguageScope.of(context).strings;
    final entry = _current;
    if (entry == null) return const Center(child: CircularProgressIndicator());
    final danger = _secondsLeft <= 10;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Chip(
              avatar: Icon(Icons.timer,
                  size: 18, color: danger ? theme.colorScheme.error : null),
              label: Text(
                s.secondsLeft(_secondsLeft),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: danger ? theme.colorScheme.error : null,
                ),
              ),
            ),
            Chip(
              avatar: const Icon(Icons.check_circle, size: 18),
              label: Text('$_correct',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: _secondsLeft / 60,
          borderRadius: BorderRadius.circular(6),
          color: danger ? theme.colorScheme.error : null,
        ),
        const SizedBox(height: 24),
        Text(s.speedInstruction,
            textAlign: TextAlign.center, style: theme.textTheme.titleSmall),
        const SizedBox(height: 10),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            entry.word,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineLarge
                ?.copyWith(fontWeight: FontWeight.w900),
          ),
        ),
        const SizedBox(height: 6),
        IconButton(
          icon: const Icon(Icons.volume_up),
          tooltip: s.listen,
          onPressed: () => widget.ttsService.pronounce(entry.word),
        ),
        const SizedBox(height: 16),
        for (final opt in _options)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _optionButton(context, opt),
          ),
      ],
    );
  }

  Widget _optionButton(BuildContext context, String meaning) {
    final theme = Theme.of(context);
    final isPicked = _picked == meaning;
    final isAnswer = _current != null && meaning == _current!.meaningAr;
    Color? bg;
    if (_picked != null) {
      if (isAnswer) bg = theme.feedback.successContainer;
      if (isPicked && !_pickedCorrect) bg = theme.colorScheme.errorContainer;
    }
    return FilledButton.tonal(
      style: FilledButton.styleFrom(
        backgroundColor: bg,
        disabledBackgroundColor: bg,
        disabledForegroundColor: theme.colorScheme.onSurface,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      ),
      onPressed: _picked == null ? () => _answer(meaning) : null,
      child: Text(meaning, style: const TextStyle(fontSize: 17)),
    );
  }

  Widget _finishedView(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const LingoMascot(mood: MascotMood.celebrating, size: 110),
          const SizedBox(height: 16),
          Text(s.timeUp,
              style: theme.textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(s.speedResult(_correct), textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(s.finalScore(_score), style: theme.textTheme.titleMedium),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _start,
            icon: const Icon(Icons.replay),
            label: Text(s.playAgain),
          ),
        ],
      ),
    );
  }
}
