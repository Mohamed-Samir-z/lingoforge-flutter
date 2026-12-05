import 'dart:math';

import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../data/word_bank.dart';
import '../l10n/app_language.dart';
import '../models/user_progress.dart';
import '../models/word_entry.dart';
import '../services/dictionary_service.dart';
import '../services/tts_service.dart';
import '../utils/game_logic.dart';
import '../widgets/app_background.dart';
import '../services/sound_service.dart';

import '../widgets/mascot.dart';
import '../widgets/mascot_reaction.dart';

/// لعبة "خمّن الكلمة": بنعرض وصف/تلميح لكلمة من بنك الكلمات
/// (عند مستوى المستخدم أو أقل) من غير ما نقولها، مع تلميح تصنيف
/// (شخص/مكان/شيء/مهنة...) وعدد الحروف. المستخدم يختار من ٤ اختيارات
/// أو يكتب الإجابة بنفسه. جولات ومحاولات (lives) ونقاط وXP.
class GuessGameScreen extends StatefulWidget {
  final UserProgress progress;
  final DictionaryService dictService;
  final TtsService ttsService;
  final VoidCallback onProgressChanged;

  const GuessGameScreen({
    super.key,
    required this.progress,
    required this.dictService,
    required this.ttsService,
    required this.onProgressChanged,
  });

  @override
  State<GuessGameScreen> createState() => _GuessGameScreenState();
}

class _GuessGameScreenState extends State<GuessGameScreen> {
  final Random _random = Random();
  final TextEditingController _answerController = TextEditingController();

  late WordEntry _entry;
  late List<WordEntry> _options;
  int _clueIndex = 0;
  int _round = 1;
  int _score = 0;
  int _lives = 3;
  bool _typeMode = false;
  bool _answered = false;
  bool _wasCorrect = false;
  bool _gameOver = false;
  String? _audioUrl;
  bool _audioLoading = false;
  bool _audioFailed = false;
  final ActionGuard _nextGuard = ActionGuard();

  // رقم طلب صوت متزايد — نتائج الطلبات القديمة بتتجاهل
  int _audioToken = 0;

  // كلمات ظهرت في الجلسة دي — مبتتكررش قبل ما المجموعة تخلص
  final Set<String> _shownWords = {};

  String get _level => widget.progress.level ?? 'A1';

  @override
  void initState() {
    super.initState();
    _newRound();
  }

  @override
  void dispose() {
    _audioToken++;
    _answerController.dispose();
    super.dispose();
  }

  void _newRound() {
    final pool = wordsUpToLevel(_level);
    var fresh = pool.where((e) => !_shownWords.contains(e.word)).toList();
    if (fresh.isEmpty) {
      // المجموعة خلصت: نبدأ دورة جديدة (من غير تكرار فوري لنفس الكلمة)
      _shownWords.clear();
      fresh = pool.where((e) => e.word != _entry.word).toList();
      if (fresh.isEmpty) fresh = pool;
    }
    _entry = fresh[_random.nextInt(fresh.length)];
    _shownWords.add(_entry.word);
    // مشتتات معقولة: نفس التصنيف/النوع/المستوى عند الإمكان،
    // ومن غير مشاركة الهدف في المعنى أو التعريف.
    _options =
        buildWordOptions(_entry, pool, random: _random, fallbackPool: wordBank);
    _clueIndex = 0;
    _answered = false;
    _wasCorrect = false;
    _audioUrl = null;
    _audioLoading = false;
    _audioFailed = false;
    _audioToken++; // أي طلب صوت قديم يبقى باطل
    _answerController.clear();
    // ملحوظة خصوصية: مفيش جلب صوت من الشبكة تلقائيًا هنا.
    // الجلب بيحصل بس لما المستخدم يدوس زر السماع بنفسه.
  }

  /// جلب الصوت عند الطلب فقط (ضغطة زر السماع)، مع حالة تحميل
  /// وfeedback لو الجلب فشل (بنرجع لصوت الجهاز).
  Future<void> _playPronunciation() async {
    if (_audioLoading) return;
    final word = _entry.word;
    if (_audioUrl != null) {
      await widget.ttsService.pronounce(word, audioUrl: _audioUrl);
      return;
    }
    final token = ++_audioToken;
    setState(() {
      _audioLoading = true;
      _audioFailed = false;
    });
    String? audioUrl;
    var failed = false;
    try {
      final result = await widget.dictService.lookup(word);
      audioUrl = result?.audioUrl;
    } catch (_) {
      failed = true;
    }
    if (!mounted || token != _audioToken || _entry.word != word) return;
    setState(() {
      _audioUrl = audioUrl;
      _audioLoading = false;
      _audioFailed = failed;
    });
    await widget.ttsService.pronounce(word, audioUrl: audioUrl);
  }

  Future<void> _answer(String guess) async {
    if (_answered || _gameOver) return;
    if (guess.trim().isEmpty) return;
    final entry = _entry;
    final typed = _typeMode;
    final correct = guess.trim().toLowerCase() == entry.word.toLowerCase();
    setState(() {
      _answered = true;
      _wasCorrect = correct;
      if (correct) {
        _score += 10;
      } else {
        _lives -= 1;
      }
    });
    if (correct) {
      final reward = guessReward(typed: typed);
      await widget.progress.markLearned(entry.word);
      await widget.progress
          .addReward(xpGain: reward.xp, pointsGain: reward.points);
      widget.onProgressChanged();
    }
    if (correct) {
      SoundService.instance.correct();
    } else {
      SoundService.instance.wrong();
    }
    // مفيش نطق تلقائي: السماع بطلب المستخدم من زر الصوت.
    if (!correct && _lives <= 0) {
      await widget.progress.recordBestScore('guess', _score);
      if (!mounted || _entry.word != entry.word) return;
      setState(() => _gameOver = true);
      SoundService.instance.lose();
    }
  }

  void _next() {
    if (!_nextGuard.tryAcquire() || _gameOver) return;
    setState(() {
      _round++;
      _newRound();
    });
  }

  void _restart() {
    setState(() {
      _round = 1;
      _score = 0;
      _lives = 3;
      _gameOver = false;
      _shownWords.clear();
      _newRound();
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageScope.of(context);
    final s = lang.strings;
    return Scaffold(
      appBar: AppBar(title: Text(s.guessGameTitle)),
      body: AppBackground(
        child: _gameOver ? _gameOverView(context) : _gameView(context),
      ),
    );
  }

  Widget _gameView(BuildContext context) {
    final lang = LanguageScope.of(context);
    final s = lang.strings;
    final theme = Theme.of(context);
    final clue = _entry.clues[_clueIndex % _entry.clues.length];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(s.roundLabel(_round),
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Text('${s.score}: $_score',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(s.livesLabel(_lives),
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          color: theme.colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Text(s.whatAmI, style: theme.textTheme.titleLarge),
                const SizedBox(height: 12),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '"$clue"',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 18, fontStyle: FontStyle.italic),
                  ),
                ),
                const SizedBox(height: 12),
                Text(s.categoryHint(_entry.categoryLabel(lang.isArabic))),
                Text(s.lengthHint(_entry.word.length)),
                if (_clueIndex + 1 < _entry.clues.length && !_answered)
                  TextButton(
                    onPressed: () => setState(() => _clueIndex++),
                    child: Text(s.anotherClue),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (!_answered) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ChoiceChip(
                label: Text(s.optionsMode),
                selected: !_typeMode,
                onSelected: (_) => setState(() => _typeMode = false),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: Text(s.typeMode),
                selected: _typeMode,
                onSelected: (_) => setState(() => _typeMode = true),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_typeMode)
            Row(
              children: [
                Expanded(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: TextField(
                      controller: _answerController,
                      decoration: InputDecoration(
                        hintText: s.typeAnswerHint,
                        border: const OutlineInputBorder(),
                      ),
                      onSubmitted: _answer,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => _answer(_answerController.text),
                  child: Text(s.checkAnswer),
                ),
              ],
            )
          else
            ..._options.map((opt) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: OutlinedButton(
                    onPressed: () => _answer(opt.word),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child:
                          Text(opt.word, style: const TextStyle(fontSize: 17)),
                    ),
                  ),
                )),
        ] else
          _answerReveal(context),
      ],
    );
  }

  Widget _answerReveal(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    final bg = _wasCorrect
        ? theme.feedback.successContainer
        : theme.colorScheme.errorContainer;
    final fg = _wasCorrect
        ? theme.feedback.onSuccessContainer
        : theme.colorScheme.onErrorContainer;
    // الكارت بيظهر بنطّة صغيرة، ولينجو بيتفاعل مع النتيجة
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
              MascotReaction(
                mood: _wasCorrect ? MascotMood.happy : MascotMood.sad,
                trigger: _round,
                size: 64,
              ),
              const SizedBox(height: 8),
              Text(
                _wasCorrect ? s.correctMsg : s.wrongMsg(_entry.word),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: fg,
                ),
              ),
              const SizedBox(height: 8),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(_entry.word,
                    style: const TextStyle(
                        fontSize: 24, fontWeight: FontWeight.bold)),
              ),
              Text('${s.arabicMeaning}: ${_entry.meaningAr}',
                  style: const TextStyle(fontSize: 16)),
              const SizedBox(height: 4),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(_entry.definitionEn,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontStyle: FontStyle.italic)),
              ),
              const SizedBox(height: 8),
              IconButton(
                icon: _audioLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.volume_up),
                tooltip: s.listen,
                onPressed: _audioLoading ? null : _playPronunciation,
              ),
              if (_audioLoading)
                Text(
                  LanguageScope.of(context).isArabic
                      ? 'بنجيب النطق…'
                      : 'Loading pronunciation…',
                  style: theme.textTheme.bodySmall,
                ),
              if (_audioFailed)
                Text(
                  LanguageScope.of(context).isArabic
                      ? 'معرفناش نجيب صوت من النت، استخدمنا صوت الجهاز.'
                      : "Couldn't load online audio; using the device voice.",
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              if (!_gameOver)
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

  Widget _gameOverView(BuildContext context) {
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
