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

/// لعبة "اسمع واكتب": بننطق كلمة من بنك كلمات مستوى المستخدم،
/// وهو يكتبها — تدريب سمع وإملاء. ١٠ جولات، محاولة واحدة لكل كلمة.
class ListenTypeGameScreen extends StatefulWidget {
  final UserProgress progress;
  final TtsService ttsService;
  final VoidCallback onProgressChanged;

  const ListenTypeGameScreen({
    super.key,
    required this.progress,
    required this.ttsService,
    required this.onProgressChanged,
  });

  @override
  State<ListenTypeGameScreen> createState() => _ListenTypeGameScreenState();
}

class _ListenTypeGameScreenState extends State<ListenTypeGameScreen> {
  static const _totalRounds = 10;

  final Random _random = Random();
  final TextEditingController _controller = TextEditingController();

  late WordEntry _entry;
  int _round = 1;
  int _score = 0;
  bool? _feedbackCorrect;
  bool _finished = false;
  final Set<String> _shownWords = {};
  final ActionGuard _nextGuard = ActionGuard();
  int _roundToken = 0;

  String get _level => widget.progress.level ?? 'A1';

  @override
  void initState() {
    super.initState();
    _newRound();
    final token = _roundToken;
    final word = _entry.word;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && token == _roundToken && _entry.word == word) _speak();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _newRound() {
    var pool = wordsUpToLevel(_level).where((e) => e.word.length >= 3).toList();
    if (pool.isEmpty) pool = wordsUpToLevel(_level);
    var fresh = pool.where((e) => !_shownWords.contains(e.word)).toList();
    if (fresh.isEmpty) {
      _shownWords.clear();
      fresh = pool.where((e) => e.word != _entry.word).toList();
      if (fresh.isEmpty) fresh = pool;
    }
    _roundToken++;
    _entry = fresh[_random.nextInt(fresh.length)];
    _shownWords.add(_entry.word);
    _controller.clear();
    _feedbackCorrect = null;
  }

  void _speak() => widget.ttsService.pronounce(_entry.word);

  Future<void> _check() async {
    if (_feedbackCorrect != null || _finished) return;
    if (_controller.text.trim().isEmpty) return;
    final entry = _entry;
    final correct =
        _controller.text.trim().toLowerCase() == entry.word.toLowerCase();
    setState(() {
      _feedbackCorrect = correct;
      if (correct) _score += 10;
    });
    if (correct) {
      SoundService.instance.correct();
      await widget.progress.markLearned(entry.word);
      await widget.progress.addReward(xpGain: 10, pointsGain: 5);
      widget.onProgressChanged();
    } else {
      SoundService.instance.wrong();
    }
  }

  void _next() {
    if (!_nextGuard.tryAcquire() || _finished) return;
    if (_round >= _totalRounds) {
      widget.progress.recordBestScore('listen', _score);
      setState(() => _finished = true);
      SoundService.instance.win();
    } else {
      setState(() {
        _round++;
        _newRound();
      });
      final token = _roundToken;
      final word = _entry.word;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && token == _roundToken && _entry.word == word) _speak();
      });
    }
  }

  void _restart() {
    setState(() {
      _round = 1;
      _score = 0;
      _finished = false;
      _shownWords.clear();
      _newRound();
    });
    final token = _roundToken;
    final word = _entry.word;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && token == _roundToken && _entry.word == word) _speak();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    return Scaffold(
      appBar: AppBar(title: Text(s.listenTypeTitle)),
      body: AppBackground(
        child: _finished ? _finishedView(context) : _gameView(context),
      ),
    );
  }

  Widget _gameView(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    final feedback = _feedbackCorrect;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(s.roundLabel(_round), style: theme.textTheme.titleMedium),
            Text('${s.score}: $_score', style: theme.textTheme.titleMedium),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: _round / _totalRounds),
        const SizedBox(height: 28),
        Text(s.listenTypeInstruction,
            textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
        const SizedBox(height: 20),
        Center(
          child: IconButton.filled(
            iconSize: 54,
            onPressed: _speak,
            icon: const Padding(
              padding: EdgeInsets.all(14),
              child: Icon(Icons.volume_up),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(_entry.meaningAr,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: TextField(
                  controller: _controller,
                  enabled: feedback == null,
                  autocorrect: false,
                  decoration: InputDecoration(
                    hintText: s.typeHeardHint,
                    border: const OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _check(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: feedback == null ? _check : null,
              child: Text(s.checkAnswer),
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (feedback != null) _feedbackCard(context, feedback),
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
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(_entry.definitionEn,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontStyle: FontStyle.italic)),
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
