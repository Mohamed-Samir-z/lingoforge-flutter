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

import '../widgets/hangman_figure.dart';

/// لعبة الرجل المشنوق (Hangman) — منقولة من نسخة الويب:
/// كلمة من بنك الكلمات عند مستوى المستخدم أو أقل، ٦ غلطات مسموحة،
/// وتلميح بالمعنى العربي.
class HangmanScreen extends StatefulWidget {
  final UserProgress progress;
  final TtsService ttsService;
  final VoidCallback onProgressChanged;

  const HangmanScreen({
    super.key,
    required this.progress,
    required this.ttsService,
    required this.onProgressChanged,
  });

  @override
  State<HangmanScreen> createState() => _HangmanScreenState();
}

class _HangmanScreenState extends State<HangmanScreen> {
  static const int _maxMistakes = 6;
  static const String _alphabet = 'abcdefghijklmnopqrstuvwxyz';

  final Random _random = Random();
  late WordEntry _entry;
  final Set<String> _guessed = {};
  int _mistakes = 0;
  bool _finished = false;
  bool _won = false;
  bool _awarded = false;
  int? _sessionScore;
  final Set<String> _shownWords = {};
  final ActionGuard _restartGuard = ActionGuard();

  String get _level => widget.progress.level ?? 'A1';

  @override
  void initState() {
    super.initState();
    _newGame();
  }

  void _newGame() {
    final pool = wordsUpToLevel(_level);
    var fresh = pool.where((e) => !_shownWords.contains(e.word)).toList();
    if (fresh.isEmpty) {
      _shownWords.clear();
      fresh = pool.where((e) => e.word != _entry.word).toList();
      if (fresh.isEmpty) fresh = pool;
    }
    _entry = fresh[_random.nextInt(fresh.length)];
    _shownWords.add(_entry.word);
    _guessed.clear();
    _mistakes = 0;
    _finished = false;
    _won = false;
    _awarded = false;
    _sessionScore = null;
  }

  String get _displayWord {
    return _entry.word
        .split('')
        .map((ch) => _guessed.contains(ch) ? ch : '_')
        .join(' ');
  }

  Future<void> _guessLetter(String letter) async {
    if (_finished || _guessed.contains(letter)) return;
    setState(() {
      _guessed.add(letter);
      if (!_entry.word.contains(letter)) {
        _mistakes++;
      }
    });
    if (_entry.word.contains(letter)) {
      SoundService.instance.pop();
    } else {
      SoundService.instance.wrong();
    }
    final allRevealed =
        _entry.word.split('').every((ch) => _guessed.contains(ch));
    if (allRevealed && !_awarded) {
      // مكافأة واحدة بس للجولة، وأفضل نتيجة = أفضل جلسة
      // (أخطاء أقل = نتيجة أعلى) مش عدّاد فوز متراكم.
      _awarded = true;
      final entry = _entry;
      final score = hangmanSessionScore(
        won: true,
        mistakes: _mistakes,
        maxMistakes: _maxMistakes,
        wordLength: entry.word.length,
      );
      setState(() {
        _finished = true;
        _won = true;
        _sessionScore = score;
      });
      SoundService.instance.win();
      final reward = hangmanReward(_mistakes);
      await widget.progress.markLearned(entry.word);
      await widget.progress
          .addReward(xpGain: reward.xp, pointsGain: reward.points);
      await widget.progress.recordBestScore('hangman', score);
      widget.onProgressChanged();
      if (mounted && _entry.word == entry.word) {
        widget.ttsService.pronounce(entry.word);
      }
    } else if (_mistakes >= _maxMistakes && !_finished) {
      setState(() {
        _finished = true;
        _won = false;
      });
      SoundService.instance.lose();
      widget.ttsService.pronounce(_entry.word);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.hangmanTitle)),
      body: AppBackground(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Center(
                child: HangmanFigure(
                  wrongGuesses: _mistakes,
                  maxGuesses: _maxMistakes,
                  finished: _finished,
                  won: _won,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              s.livesLeft(_maxMistakes - _mistakes),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              s.hangmanHint(_entry.meaningAr),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                _displayWord,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                ),
              ),
            ),
            const SizedBox(height: 24),
            if (_finished)
              Card(
                color: _won
                    ? theme.feedback.successContainer
                    : theme.colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text(
                        _won ? s.youWin : s.youLose,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: _won
                              ? theme.feedback.onSuccessContainer
                              : theme.colorScheme.onErrorContainer,
                        ),
                      ),
                      if (!_won) ...[
                        const SizedBox(height: 6),
                        Text(s.theWordWas(_entry.word)),
                      ],
                      if (_won && _sessionScore != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          LanguageScope.of(context).isArabic
                              ? 'نتيجة الجلسة: $_sessionScore (أخطاء: $_mistakes)'
                              : 'Session score: $_sessionScore (mistakes: $_mistakes)',
                        ),
                      ],
                      const SizedBox(height: 6),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(_entry.definitionEn,
                            textAlign: TextAlign.center,
                            style:
                                const TextStyle(fontStyle: FontStyle.italic)),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () {
                          if (_restartGuard.tryAcquire()) {
                            setState(_newGame);
                          }
                        },
                        child: Text(s.playAgain),
                      ),
                    ],
                  ),
                ),
              )
            else
              Directionality(
                textDirection: TextDirection.ltr,
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: _alphabet.split('').map((letter) {
                    final used = _guessed.contains(letter);
                    final inWord = _entry.word.contains(letter);
                    return SizedBox(
                      width: 48,
                      height: 48,
                      child: FilledButton.tonal(
                        onPressed: used ? null : () => _guessLetter(letter),
                        style: FilledButton.styleFrom(
                          padding: EdgeInsets.zero,
                          backgroundColor: used
                              ? (inWord
                                  ? theme.feedback.successContainer
                                  : theme.colorScheme.errorContainer)
                              : null,
                        ),
                        child: Text(letter.toUpperCase(),
                            style: const TextStyle(fontSize: 16)),
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
