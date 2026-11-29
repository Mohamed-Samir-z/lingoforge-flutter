import 'dart:math';

import 'package:flutter/material.dart';

import '../data/word_bank.dart';
import '../l10n/app_language.dart';
import '../models/user_progress.dart';
import '../models/word_entry.dart';
import '../services/dictionary_service.dart';
import '../services/tts_service.dart';
import '../widgets/app_background.dart';
import '../widgets/mascot.dart';

/// "كلمة على مستواك": كلمة عشوائية من بنك الكلمات عند مستوى
/// المستخدم بالظبط، في كارت بيقلب/بيتكشف: شرح إنجليزي، معنى عربي،
/// جملة مثال، وزر نطق (صوت حقيقي من القاموس لو متاح، وإلا TTS).
class WordOfDayScreen extends StatefulWidget {
  final UserProgress progress;
  final DictionaryService dictService;
  final TtsService ttsService;
  final VoidCallback onProgressChanged;

  const WordOfDayScreen({
    super.key,
    required this.progress,
    required this.dictService,
    required this.ttsService,
    required this.onProgressChanged,
  });

  @override
  State<WordOfDayScreen> createState() => _WordOfDayScreenState();
}

class _WordOfDayScreenState extends State<WordOfDayScreen> {
  final Random _random = Random();
  late WordEntry _entry;
  bool _revealed = false;
  String? _audioUrl;

  String get _level => widget.progress.level ?? 'A1';

  @override
  void initState() {
    super.initState();
    _entry = _pickWord();
    _fetchAudio();
  }

  WordEntry _pickWord() {
    var pool = wordsForLevel(_level);
    if (pool.isEmpty) pool = wordBank;
    // فضّل الكلمات اللي لسه متعلمتش
    final fresh = pool.where((e) => !widget.progress.learnedWords.contains(e.word)).toList();
    final source = fresh.isNotEmpty ? fresh : pool;
    return source[_random.nextInt(source.length)];
  }

  Future<void> _fetchAudio() async {
    try {
      final result = await widget.dictService.lookup(_entry.word);
      if (!mounted) return;
      setState(() => _audioUrl = result?.audioUrl);
    } catch (_) {
      // الصوت الحقيقي اختياري — هنرجع لـ TTS
    }
  }

  void _nextWord() {
    setState(() {
      _entry = _pickWord();
      _revealed = false;
      _audioUrl = null;
    });
    _fetchAudio();
  }

  Future<void> _markLearned() async {
    final already = widget.progress.learnedWords.contains(_entry.word);
    if (!already) {
      await widget.progress.markLearned(_entry.word);
      await widget.progress.addReward(xpGain: 5, pointsGain: 2);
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
          GestureDetector(
            onTap: () => setState(() => _revealed = !_revealed),
            child: Card(
              color: theme.colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    // لينجو بيفرح لما الكلمة تتعلم
                    LingoMascot(
                      mood: learned ? MascotMood.happy : MascotMood.normal,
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
                      onPressed: () => widget.ttsService
                          .pronounce(_entry.word, audioUrl: _audioUrl),
                      icon: const Icon(Icons.volume_up),
                      label: Text(s.listen),
                    ),
                    if (!_revealed) ...[
                      const SizedBox(height: 16),
                      Text(s.tapToReveal, style: theme.textTheme.bodySmall),
                    ],
                  ],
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
                      onPressed: () => widget.ttsService.speak(_entry.exampleEn),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: learned ? null : _markLearned,
                  icon: const Icon(Icons.check),
                  label: Text(learned ? s.alreadyLearned : s.markLearned),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _nextWord,
                  icon: const Icon(Icons.refresh),
                  label: Text(s.anotherWord),
                ),
              ),
            ],
          ),
          ],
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
