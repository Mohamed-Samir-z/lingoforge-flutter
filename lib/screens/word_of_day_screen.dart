import 'dart:math';

import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../app_theme.dart';
import '../data/word_bank.dart';
import '../l10n/app_language.dart';
import '../models/user_progress.dart';
import '../models/word_entry.dart';
import '../services/dictionary_service.dart';
import '../services/tts_service.dart';
import '../utils/pronunciation.dart';
import '../widgets/app_background.dart';
import '../services/sound_service.dart';

import '../widgets/mascot.dart';
import '../widgets/mascot_reaction.dart';

/// "كلمة على مستواك": كلمة عشوائية من بنك الكلمات عند مستوى
/// المستخدم بالظبط، في كارت بيقلب/بيتكشف: شرح إنجليزي، معنى عربي،
/// جملة مثال، وزر نطق (صوت حقيقي من القاموس لو متاح، وإلا TTS).
class WordOfDayScreen extends StatefulWidget {
  final UserProgress progress;
  final DictionaryService dictService;
  final TtsService ttsService;
  final VoidCallback onProgressChanged;
  final WordEntry? initialEntry;

  const WordOfDayScreen({
    super.key,
    required this.progress,
    required this.dictService,
    required this.ttsService,
    required this.onProgressChanged,
    this.initialEntry,
  });

  @override
  State<WordOfDayScreen> createState() => _WordOfDayScreenState();
}

class _WordOfDayScreenState extends State<WordOfDayScreen> {
  final Random _random = Random();
  late WordEntry _entry;
  bool _revealed = false;
  String? _audioUrl;

  // رقم طلب صوت متزايد — نتائج أي طلب قديم بتتجاهل
  int _audioToken = 0;

  // --- تدريب النطق (speech_to_text) ---
  final SpeechToText _speech = SpeechToText();
  bool? _sttAvailable; // null = لسه معرفناش
  bool _listening = false;
  bool? _pronCorrect; // null = لسه مفيش محاولة
  String? _heardText;
  String? _pronNote;
  int _pronAttempts = 0;
  final Set<String> _pronAwarded = {}; // كلمات خدت مكافأة النطق في الجلسة دي
  // هوية محاولة النطق الحالية: أي نتيجة قديمة بتترفض.
  final PronunciationSession _pronSession = PronunciationSession();

  String get _level => widget.progress.level ?? 'A1';

  @override
  void dispose() {
    _pronSession.invalidate();
    _speech.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _entry = widget.initialEntry ?? _pickWord();
  }

  WordEntry _pickWord() {
    var pool = wordsForLevel(_level);
    if (pool.isEmpty) pool = wordBank;
    // فضّل الكلمات اللي لسه متعلمتش
    final fresh = pool
        .where((e) => !widget.progress.learnedWords.contains(e.word))
        .toList();
    final source = fresh.isNotEmpty ? fresh : pool;
    return source[_random.nextInt(source.length)];
  }

  Future<void> _playAudio() async {
    final token = ++_audioToken;
    final word = _entry.word;
    try {
      final result = await widget.dictService.lookup(word);
      // تجاهل أي نتيجة قديمة: طلب أحدث بدأ، أو الكلمة اتغيرت
      if (!mounted || token != _audioToken || _entry.word != word) return;
      _audioUrl = result?.audioUrl;
    } catch (_) {
      // الصوت الحقيقي اختياري — هنرجع لـ TTS
    }
    if (mounted && token == _audioToken && _entry.word == word && !_listening) {
      await widget.ttsService.pronounce(word, audioUrl: _audioUrl);
    }
  }

  void _nextWord() {
    _audioToken++;
    widget.ttsService.stop();
    // إبطال محاولة النطق الحالية وإيقاف التسجيل قبل الانتقال،
    // عشان نتيجة قديمة متقارنش بالكلمة الجديدة.
    _pronSession.invalidate();
    if (_listening) {
      _speech.cancel();
      _listening = false;
    }
    setState(() {
      _entry = _pickWord();
      _revealed = false;
      _audioUrl = null;
      _pronCorrect = null;
      _heardText = null;
      _pronNote = null;
    });
  }

  // ---------- تدريب النطق ----------

  Future<void> _toggleListen() async {
    _audioToken++;
    final s = LanguageScope.of(context).strings;
    if (_listening) {
      _pronSession.invalidate();
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    final word = _entry.word;
    final token = _pronSession.begin(word);
    try {
      _speech.statusListener = (status) {
        if ((status == 'done' || status == 'notListening') &&
            mounted &&
            _pronSession.isCurrent(token, word)) {
          setState(() => _listening = false);
        }
      };
      _speech.errorListener =
          (error) => _onSpeechError(error.errorMsg, token, word);
      final available = await _speech.initialize(
        onStatus: _speech.statusListener,
        onError: _speech.errorListener,
      );
      // الكلمة اتغيرت أو الشاشة اتقفلت أثناء التهيئة: منبدأش تسجيل.
      if (!mounted || !_pronSession.isCurrent(token, word)) return;
      if (!available) {
        setState(() {
          _sttAvailable = false;
          _pronNote = s.pronUnavailable;
        });
        return;
      }
      _sttAvailable = true;
      setState(() {
        _listening = true;
        _pronCorrect = null;
        _heardText = null;
        _pronNote = null;
      });
      // وقّف أي صوت شغال قبل ما المايك يفتح
      await widget.ttsService.stop();
      if (!mounted || !_pronSession.isCurrent(token, word)) return;
      await _speech.listen(
        onResult: (result) => _onSpeechResult(result, token, word),
        listenOptions: SpeechListenOptions(
          localeId: 'en_US',
          partialResults: false,
          listenFor: const Duration(seconds: 8),
          pauseFor: const Duration(seconds: 3),
        ),
      );
    } catch (_) {
      if (!mounted || !_pronSession.isCurrent(token, word)) return;
      setState(() {
        _listening = false;
        _sttAvailable = false;
        _pronNote = s.pronUnavailable;
      });
    }
  }

  void _onSpeechError(String errorMsg, int token, String word) {
    if (!mounted || !_pronSession.isCurrent(token, word)) return;
    final s = LanguageScope.of(context).strings;
    setState(() {
      _listening = false;
      _pronNote =
          errorMsg.contains('permission') ? s.pronPermission : s.pronNoSpeech;
    });
  }

  Future<void> _onSpeechResult(
      SpeechRecognitionResult result, int token, String word) async {
    // نتيجة قديمة (كلمة تانية/محاولة تانية) لا تُقارن أبدًا
    // بالكلمة الحالية ولا تمنح مكافأة.
    if (!result.finalResult ||
        !mounted ||
        !_pronSession.isCurrent(token, word) ||
        _entry.word != word) {
      return;
    }
    final heard = result.recognizedWords.trim();
    final s = LanguageScope.of(context).strings;
    setState(() => _listening = false);
    if (heard.isEmpty) {
      setState(() => _pronNote = s.pronNoSpeech);
      return;
    }
    final correct = pronunciationMatches(heard, word);
    setState(() {
      _pronCorrect = correct;
      _heardText = heard;
      _pronAttempts++;
      _pronNote = null;
    });
    if (correct) {
      SoundService.instance.correct();
    } else {
      SoundService.instance.wrong();
    }
    // النطق الصح بيعلّم الكلمة ويدي XP صغيرة — مرة واحدة لكل
    // كلمة في الجلسة (اختيار المستخدم: الإجابة الصح = اتعلمت)
    if (correct && !_pronAwarded.contains(word)) {
      _pronAwarded.add(word);
      await widget.progress.markLearned(word);
      await widget.progress.addReward(xpGain: 5);
      widget.onProgressChanged();
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageScope.of(context);
    final s = lang.strings;
    final theme = Theme.of(context);
    final learned = widget.progress.learnedWords.contains(_entry.word);
    return Scaffold(
      appBar: AppBar(title: Text(s.wordOfDayTitle)),
      body: AppBackground(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SizedBox(
              width: double.infinity,
              child: GestureDetector(
                onTap: () => setState(() => _revealed = !_revealed),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale:
                          Tween<double>(begin: 0.96, end: 1).animate(animation),
                      child: child,
                    ),
                  ),
                  child: Card(
                    key: ValueKey(_entry.word),
                    color: theme.colorScheme.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          // لينجو بيفرح لما الكلمة تتعلم أو نطقها يبقى صح
                          MascotReaction(
                            mood: _pronCorrect == true
                                ? MascotMood.celebrating
                                : _pronCorrect == false
                                    ? MascotMood.sad
                                    : learned
                                        ? MascotMood.happy
                                        : MascotMood.normal,
                            trigger: _pronAttempts,
                            size: 64,
                          ),
                          const SizedBox(height: 8),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              _entry.word,
                              style: theme.textTheme.displaySmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${_entry.partOfSpeech} • ${_entry.level} • '
                            '${s.category}: ${_entry.categoryLabel(lang.isArabic)}',
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            // أثناء التسجيل زرار السماع مقفول — عشان صوت
                            // التطبيق نفسه ميتلقطش في المايك ويتحسب نطق
                            onPressed: _listening ? null : _playAudio,
                            icon: const Icon(Icons.volume_up),
                            label: Text(s.listen),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: _toggleListen,
                            icon: Icon(_listening ? Icons.mic : Icons.mic_none),
                            label: Text(
                                _listening ? s.listeningNow : s.sayItYourself),
                          ),
                          if (_sttAvailable == false) ...[
                            const SizedBox(height: 6),
                            Text(s.pronUnavailable,
                                style: theme.textTheme.bodySmall),
                          ],
                          if (!_revealed) ...[
                            const SizedBox(height: 16),
                            Text(s.tapToReveal,
                                style: theme.textTheme.bodySmall),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (_revealed) ...[
              const SizedBox(height: 12),
              _infoCard(
                context,
                title: s.definition,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(_entry.definitionEn,
                      style: const TextStyle(fontSize: 16)),
                ),
              ),
              _infoCard(
                context,
                title: s.arabicMeaning,
                child: Text(_entry.meaningAr,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              _infoCard(
                context,
                title: s.example,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(_entry.exampleEn,
                            style: const TextStyle(
                                fontSize: 16, fontStyle: FontStyle.italic)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.volume_up_outlined),
                        onPressed: _listening
                            ? null
                            : () => widget.ttsService.speak(_entry.exampleEn),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (_pronCorrect != null || _pronNote != null) ...[
              const SizedBox(height: 12),
              _pronFeedback(context),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _nextWord,
                icon: const Icon(Icons.refresh, size: 22),
                label: Text(s.anotherWord),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pronFeedback(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    final correct = _pronCorrect;
    if (correct == null) {
      return Text(_pronNote ?? '',
          textAlign: TextAlign.center, style: theme.textTheme.bodyMedium);
    }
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
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                correct
                    ? s.pronSuccess
                    : '${s.heardYou(_heardText ?? '')}\n${s.wrongFeedback}',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium
                    ?.copyWith(color: fg, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                LanguageScope.of(context).isArabic
                    ? 'ده فحص تعرّف صوتي بسيط، مش تقييم نطق احترافي.'
                    : 'This is a simple speech-recognition check, not a professional pronunciation assessment.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoCard(BuildContext context,
      {required String title, required Widget child}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}
