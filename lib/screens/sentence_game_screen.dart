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

/// لعبة "كمّل الجملة": جملة مثال حقيقية من بنك الكلمات والكلمة
/// الهدف مخفية — المستخدم يختارها من ٤ اختيارات. تعلّم في سياق.
/// ١٠ جولات بنقاط وXP.
class SentenceGameScreen extends StatefulWidget {
  final UserProgress progress;
  final TtsService ttsService;
  final VoidCallback onProgressChanged;

  const SentenceGameScreen({
    super.key,
    required this.progress,
    required this.ttsService,
    required this.onProgressChanged,
  });

  @override
  State<SentenceGameScreen> createState() => _SentenceGameScreenState();
}

class _SentenceGameScreenState extends State<SentenceGameScreen> {
  static const _totalRounds = 10;

  final Random _random = Random();

  late WordEntry _entry;
  late SentenceBlank _blank;
  late List<String> _options;
  final ActionGuard _nextGuard = ActionGuard();
  String? _selected;
  int _round = 1;
  int _score = 0;
  bool _finished = false;
  final Set<String> _shownWords = {};

  String get _level => widget.progress.level ?? 'A1';

  @override
  void initState() {
    super.initState();
    _newRound();
  }

  void _newRound() {
    // بس الكلمات اللي مثالها بيحتويها كـ token كامل أو صيغة
    // مصروفة منتظمة — مفيش إخفاء substring ينتج ______s.
    final pool = wordsUpToLevel(_level)
        .where((e) => sentenceBlankFor(e) != null)
        .toList();
    var fresh = pool.where((e) => !_shownWords.contains(e.word)).toList();
    if (fresh.isEmpty) {
      _shownWords.clear();
      fresh = pool.where((e) => e.word != _entry.word).toList();
      if (fresh.isEmpty) fresh = pool;
    }
    _entry = fresh[_random.nextInt(fresh.length)];
    _shownWords.add(_entry.word);
    _blank = sentenceBlankFor(_entry)!;
    _options = buildSentenceOptions(_entry, _blank, pool,
        random: _random, fallbackPool: wordBank);
    _selected = null;
  }

  Future<void> _answer(String word) async {
    if (_selected != null || _finished) return;
    // بنقبل الصيغة المعروضة في الجملة والصيغة الأساسية.
    final correct = _blank.isAccepted(word, _entry.word);
    setState(() {
      _selected = word;
      if (correct) _score += 10;
    });
    if (correct) {
      SoundService.instance.correct();
      await widget.progress.markLearned(_entry.word);
      await widget.progress.addReward(xpGain: 10, pointsGain: 5);
      widget.onProgressChanged();
    } else {
      SoundService.instance.wrong();
    }
    widget.ttsService.pronounce(_entry.word);
  }

  void _next() {
    if (!_nextGuard.tryAcquire() || _finished) return;
    if (_round >= _totalRounds) {
      widget.progress.recordBestScore('sentence', _score);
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
      _finished = false;
      _shownWords.clear();
      _newRound();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    return Scaffold(
      appBar: AppBar(title: Text(s.sentenceTitle)),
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
            Text('${s.score}: $_score', style: theme.textTheme.titleMedium),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: _round / _totalRounds),
        const SizedBox(height: 28),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                _blank.blanked,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w600, height: 1.4),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(_entry.meaningAr,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 20),
        ..._options.map((word) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _optionButton(context, word),
            )),
        if (_selected != null) ...[
          const SizedBox(height: 8),
          _feedbackCard(context, _blank.isAccepted(_selected!, _entry.word)),
        ],
      ],
    );
  }

  Widget _optionButton(BuildContext context, String word) {
    final theme = Theme.of(context);
    Color? bg;
    if (_selected != null) {
      if (_blank.isAccepted(word, _entry.word)) {
        bg = theme.feedback.successContainer;
      } else if (word == _selected) {
        bg = theme.colorScheme.errorContainer;
      }
    }
    return OutlinedButton(
      onPressed: _selected == null ? () => _answer(word) : null,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 14),
        backgroundColor: bg,
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Text(word, style: const TextStyle(fontSize: 17)),
      ),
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
              correct ? s.correctMsg : s.wrongMsg(_blank.answerForm),
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.bold, color: fg),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(_entry.exampleEn,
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
