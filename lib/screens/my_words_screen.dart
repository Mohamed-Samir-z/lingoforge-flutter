import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../data/word_bank.dart';
import '../l10n/app_language.dart';
import '../models/user_progress.dart';
import '../models/word_entry.dart';
import '../services/srs_store.dart';
import '../services/tts_service.dart';
import '../widgets/app_background.dart';
import '../services/sound_service.dart';

import '../widgets/confetti.dart';
import '../widgets/mascot.dart';

/// "كلماتي": كل الكلمات اللي المستخدم اتعلمها، مجمّعة بالمستوى
/// ومعاها قوة حفظها (صناديق المراجعة المتباعدة)، وزر بدء المراجعة
/// الذكية للكلمات المستحقة النهاردة.
class MyWordsScreen extends StatefulWidget {
  final UserProgress progress;
  final SrsStore srs;
  final TtsService ttsService;

  const MyWordsScreen({
    super.key,
    required this.progress,
    required this.srs,
    required this.ttsService,
  });

  @override
  State<MyWordsScreen> createState() => _MyWordsScreenState();
}

class _MyWordsScreenState extends State<MyWordsScreen> {
  String _query = '';

  @override
  void initState() {
    super.initState();
    widget.srs.syncWithLearned(widget.progress.learnedWords);
  }

  List<WordEntry> get _learnedEntries {
    final byWord = {for (final e in wordBank) e.word: e};
    return [
      for (final w in widget.progress.learnedWords)
        if (byWord[w] != null) byWord[w]!,
    ]..sort((a, b) => a.word.compareTo(b.word));
  }

  Future<void> _startReview(List<String> due) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReviewScreen(
          words: due,
          srs: widget.srs,
          ttsService: widget.ttsService,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    final allEntries = _learnedEntries;
    final q = _query.trim().toLowerCase();
    final entries = q.isEmpty
        ? allEntries
        : allEntries
            .where((e) =>
                e.word.toLowerCase().contains(q) || e.meaningAr.contains(q))
            .toList();
    final due = widget.srs.dueWords(widget.progress.learnedWords);
    return Scaffold(
      appBar: AppBar(title: Text(s.myWordsTitle)),
      body: AppBackground(
        child: allEntries.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const LingoMascot(mood: MascotMood.sleepy, size: 100),
                      const SizedBox(height: 16),
                      Text(s.noWordsYet, textAlign: TextAlign.center),
                    ],
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextField(
                    decoration: InputDecoration(
                      hintText: s.searchWordsHint,
                      prefixIcon: const Icon(Icons.search),
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    color: theme.colorScheme.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            due.isEmpty
                                ? s.allReviewed
                                : s.reviewDueCount(due.length),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                          if (due.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: () => _startReview(due),
                              icon: const Icon(Icons.replay),
                              label: Text(s.startReview),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (entries.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(s.noSearchResults,
                          textAlign: TextAlign.center),
                    ),
                  for (final e in entries)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            e.word,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        subtitle: Text(e.meaningAr),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Chip(
                              label: Text(e.level),
                              visualDensity: VisualDensity.compact,
                            ),
                            const SizedBox(width: 6),
                            _boxDots(widget.srs.boxOf(e.word)),
                            IconButton(
                              icon: const Icon(Icons.volume_up, size: 20),
                              onPressed: () =>
                                  widget.ttsService.pronounce(e.word),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  /// نقط قوة الحفظ: صندوق أعلى = نقط أكتر (من 7).
  Widget _boxDots(int box) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i <= SrsStore.maxBox; i++)
          Container(
            width: 6,
            height: 6,
            margin: const EdgeInsets.symmetric(horizontal: 1),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i <= box
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
      ],
    );
  }
}

/// جلسة مراجعة: كروت للكلمات المستحقة — المستخدم يفتكر المعنى
/// وبعدين يكشفه ويقيّم نفسه (فاكر/ناسي)، والنظام يظبط مواعيد
/// المراجعة الجاية بصناديق Leitner.
class ReviewScreen extends StatefulWidget {
  final List<String> words;
  final SrsStore srs;
  final TtsService ttsService;

  const ReviewScreen({
    super.key,
    required this.words,
    required this.srs,
    required this.ttsService,
  });

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  int _index = 0;
  bool _revealed = false;
  int _remembered = 0;

  WordEntry? get _entry {
    if (_index >= widget.words.length) return null;
    final word = widget.words[_index];
    for (final e in wordBank) {
      if (e.word == word) return e;
    }
    return null;
  }

  Future<void> _answer(bool remembered) async {
    final entry = _entry;
    if (entry == null) return;
    await widget.srs.review(entry.word, remembered);
    if (remembered) {
      SoundService.instance.pop();
    } else {
      SoundService.instance.wrong();
    }
    setState(() {
      if (remembered) _remembered++;
      _index++;
      _revealed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    final entry = _entry;
    final done = entry == null;
    return Scaffold(
      appBar: AppBar(title: Text(s.startReview)),
      body: AppBackground(
        child: done
            ? ConfettiCelebration(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const LingoMascot(
                            mood: MascotMood.celebrating, size: 110),
                        const SizedBox(height: 16),
                        Text(
                          s.reviewDone,
                          style: theme.textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(s.correctCount(
                            _remembered, widget.words.length)),
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(s.startLearning),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      s.reviewProgress(_index + 1, widget.words.length),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: _index / widget.words.length,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    const Spacer(),
                    Card(
                      elevation: 3,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => setState(() => _revealed = true),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 36),
                          child: Column(
                            children: [
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(
                                  entry.word,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.headlineMedium
                                      ?.copyWith(fontWeight: FontWeight.w900),
                                ),
                              ),
                              const SizedBox(height: 8),
                              IconButton(
                                icon: const Icon(Icons.volume_up),
                                onPressed: () =>
                                    widget.ttsService.pronounce(entry.word),
                              ),
                              const SizedBox(height: 12),
                              if (_revealed) ...[
                                Text(
                                  entry.meaningAr,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    color:
                                        theme.feedback.success,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    entry.definitionEn,
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ),
                              ] else
                                Text(
                                  s.tapToRevealMeaning,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (_revealed)
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _answer(false),
                              icon: const Icon(Icons.close),
                              label: Text(s.iForgot),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => _answer(true),
                              icon: const Icon(Icons.check),
                              label: Text(s.iRemember),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}
