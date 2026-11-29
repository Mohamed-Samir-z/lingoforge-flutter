import 'dart:math';

import 'package:flutter/material.dart';

import '../data/word_bank.dart';
import '../l10n/app_language.dart';
import '../models/user_progress.dart';
import '../models/word_entry.dart';
import '../services/tts_service.dart';
import '../widgets/app_background.dart';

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

  String get _level => widget.progress.level ?? 'A1';

  @override
  void initState() {
    super.initState();
    _newGame();
  }

  void _newGame() {
    final pool = wordsUpToLevel(_level);
    _entry = pool[_random.nextInt(pool.length)];
    _guessed.clear();
    _mistakes = 0;
    _finished = false;
    _won = false;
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
    final allRevealed =
        _entry.word.split('').every((ch) => _guessed.contains(ch));
    if (allRevealed) {
      setState(() {
        _finished = true;
        _won = true;
      });
      await widget.progress.markLearned(_entry.word);
      await widget.progress.addReward(xpGain: 15, pointsGain: 7);
      widget.onProgressChanged();
      widget.ttsService.pronounce(_entry.word);
    } else if (_mistakes >= _maxMistakes) {
      setState(() {
        _finished = true;
        _won = false;
      });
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
          Center(
            child: Text(
              _gallowsArt(_mistakes),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 16,
                height: 1.2,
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
              color: _won ? Colors.green.shade50 : Colors.red.shade50,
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
                            ? Colors.green.shade800
                            : Colors.red.shade800,
                      ),
                    ),
                    if (!_won) ...[
                      const SizedBox(height: 6),
                      Text(s.theWordWas(_entry.word)),
                    ],
                    const SizedBox(height: 6),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(_entry.definitionEn,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontStyle: FontStyle.italic)),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => setState(_newGame),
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
                    width: 42,
                    height: 42,
                    child: FilledButton.tonal(
                      onPressed: used ? null : () => _guessLetter(letter),
                      style: FilledButton.styleFrom(
                        padding: EdgeInsets.zero,
                        backgroundColor: used
                            ? (inWord
                                ? Colors.green.shade200
                                : Colors.red.shade200)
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

  String _gallowsArt(int mistakes) {
    final head = mistakes >= 1 ? 'O' : ' ';
    final body = mistakes >= 2 ? '|' : ' ';
    final leftArm = mistakes >= 3 ? '/' : ' ';
    final rightArm = mistakes >= 4 ? '\\' : ' ';
    final leftLeg = mistakes >= 5 ? '/' : ' ';
    final rightLeg = mistakes >= 6 ? '\\' : ' ';
    return '  +---+\n'
        '  |   |\n'
        '  |   $head\n'
        '  |  $leftArm$body$rightArm\n'
        '  |  $leftLeg $rightLeg\n'
        '  |\n'
        '======';
  }
}
