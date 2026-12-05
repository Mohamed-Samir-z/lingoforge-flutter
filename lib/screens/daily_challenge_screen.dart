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

import '../widgets/confetti.dart';
import '../widgets/mascot.dart';

/// التحدي اليومي: 5 أسئلة سريعة من كلمات مستوى المستخدم أو أقل،
/// بتتولّد ببذرة ثابتة حسب التاريخ (نفس الأسئلة طول اليوم)،
/// وإتمامها بيكسب XP إضافي وبيتحفظ إنها اتعملت النهاردة.
class DailyChallengeScreen extends StatefulWidget {
  final UserProgress progress;
  final TtsService ttsService;
  final VoidCallback onProgressChanged;

  const DailyChallengeScreen({
    super.key,
    required this.progress,
    required this.ttsService,
    required this.onProgressChanged,
  });

  @override
  State<DailyChallengeScreen> createState() => _DailyChallengeScreenState();
}

class _ChallengeQ {
  final WordEntry entry;
  final int kind; // 0 معنى، 1 كلمة، 2 استماع، 3 معنى، 4 تعريف
  final List<String> options;
  final int correctIndex;

  const _ChallengeQ(this.entry, this.kind, this.options, this.correctIndex);
}

class _DailyChallengeScreenState extends State<DailyChallengeScreen> {
  late final List<_ChallengeQ> _questions;
  int _index = 0;
  int? _selected;
  int _correct = 0;
  bool _finished = false;
  bool _awarded = false;
  final ActionGuard _nextGuard = ActionGuard();

  @override
  void initState() {
    super.initState();
    _questions = _generate();
  }

  List<_ChallengeQ> _generate() {
    final level = widget.progress.level ?? 'A1';
    final pool = wordsUpToLevel(level);
    final now = DateTime.now();
    final seed = now.year * 10000 + now.month * 100 + now.day;
    final rnd = Random(seed);
    final picked = [...pool]..shuffle(rnd);
    final questions = <_ChallengeQ>[];
    for (var i = 0; i < 5 && i < picked.length; i++) {
      final entry = picked[i];
      final kind = i % 5 == 2 ? 2 : (i % 5 == 4 ? 4 : (i.isEven ? 0 : 1));
      // اختيارات فريدة نصيًا ودلاليًا، مفضّلة نفس التصنيف/النوع/المستوى.
      final List<String> options;
      final String correctText;
      switch (kind) {
        case 0:
        case 3:
          correctText = entry.meaningAr;
          options = buildMeaningOptions(entry, pool,
              random: rnd, fallbackPool: wordBank);
        default:
          correctText = entry.word;
          options =
              buildWordOptions(entry, pool, random: rnd, fallbackPool: wordBank)
                  .map((e) => e.word)
                  .toList();
      }
      questions
          .add(_ChallengeQ(entry, kind, options, options.indexOf(correctText)));
    }
    return questions;
  }

  Future<void> _answer(int i) async {
    if (_selected != null) return;
    final q = _questions[_index];
    setState(() {
      _selected = i;
      if (i == q.correctIndex) _correct++;
    });
    if (i == q.correctIndex) {
      SoundService.instance.correct();
    } else {
      SoundService.instance.wrong();
    }
    widget.ttsService.pronounce(q.entry.word);
  }

  Future<void> _next() async {
    if (!_nextGuard.tryAcquire()) return;
    if (_finished) return;
    if (_index < _questions.length - 1) {
      setState(() {
        _index++;
        _selected = null;
      });
      return;
    }
    // النهاية: المكافأة مرة واحدة
    if (!_awarded) {
      _awarded = true;
      final bonus = _correct == _questions.length ? 10 : 0;
      await widget.progress
          .addReward(xpGain: _correct * 4 + bonus, pointsGain: _correct * 2);
      await widget.progress.markChallengeDone();
      widget.onProgressChanged();
    }
    if (!mounted) return;
    setState(() => _finished = true);
    if (_correct == _questions.length) {
      SoundService.instance.levelUp();
    } else {
      SoundService.instance.win();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    return Scaffold(
      appBar: AppBar(title: Text(s.dailyChallengeTitle)),
      body: AppBackground(
        child: widget.progress.challengeDoneToday && !_finished
            ? _doneView(context)
            : _finished
                ? _resultView(context)
                : _questionView(context),
      ),
    );
  }

  Widget _doneView(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const LingoMascot(mood: MascotMood.happy, size: 110),
            const SizedBox(height: 16),
            Text(
              s.challengeDoneToday,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  Widget _resultView(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    final body = Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const LingoMascot(mood: MascotMood.celebrating, size: 110),
            const SizedBox(height: 16),
            Text(
              s.challengeDone,
              style: theme.textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(s.challengeScore(_correct)),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(s.startLearning),
            ),
          ],
        ),
      ),
    );
    return _correct >= 4 ? ConfettiCelebration(child: body) : body;
  }

  Widget _questionView(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    final q = _questions[_index];
    final fb = theme.feedback;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s.challengeQ(_index + 1),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: (_index + 1) / _questions.length,
            borderRadius: BorderRadius.circular(6),
          ),
          const SizedBox(height: 24),
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  if (q.kind == 0 || q.kind == 3) ...[
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        q.entry.word,
                        style: theme.textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w900),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(s.arabicMeaning, style: theme.textTheme.bodySmall),
                  ] else if (q.kind == 1) ...[
                    Text(
                      q.entry.meaningAr,
                      style: theme.textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ] else if (q.kind == 2) ...[
                    IconButton.filled(
                      iconSize: 40,
                      tooltip: s.listen,
                      onPressed: () =>
                          widget.ttsService.pronounce(q.entry.word),
                      icon: const Icon(Icons.volume_up),
                    ),
                    const SizedBox(height: 6),
                    Text(s.listenInstruction, style: theme.textTheme.bodySmall),
                  ] else ...[
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        q.entry.definitionEn,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(s.definition, style: theme.textTheme.bodySmall),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < q.options.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  backgroundColor: _selected == null
                      ? null
                      : i == q.correctIndex
                          ? fb.successContainer
                          : i == _selected
                              ? theme.colorScheme.errorContainer
                              : null,
                ),
                onPressed: _selected == null ? () => _answer(i) : null,
                child: Text(
                  q.options[i],
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ),
          const Spacer(),
          if (_selected != null)
            FilledButton(
              onPressed: _next,
              child: Text(
                  _index < _questions.length - 1 ? s.obNext : s.challengeDone),
            ),
        ],
      ),
    );
  }
}
