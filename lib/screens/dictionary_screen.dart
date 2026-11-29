import 'package:flutter/material.dart';

import '../data/word_bank.dart';
import '../l10n/app_language.dart';
import '../models/word_entry.dart';
import '../services/dict_library.dart';
import '../services/dictionary_service.dart';
import '../services/tts_service.dart';
import '../widgets/app_background.dart';

/// شاشة القاموس: بحث عن أي كلمة إنجليزية.
/// - التعريفات والنطق والأمثلة من Free Dictionary API.
/// - كلمات مرتبطة من Datamuse.
/// - ترجمة عربية best-effort من MyMemory — لو مش متاحة بنقول
///   كده بهدوء وبنكمل من غير ما نكسر أي حاجة.
class DictionaryScreen extends StatefulWidget {
  final DictionaryService dictService;
  final TtsService ttsService;

  const DictionaryScreen({
    super.key,
    required this.dictService,
    required this.ttsService,
  });

  @override
  State<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends State<DictionaryScreen> {
  final TextEditingController _controller = TextEditingController();
  bool _loading = false;
  String? _error;
  bool _notFound = false;
  DictionaryResult? _result;
  String? _translation;
  bool _translationTried = false;
  List<String> _related = [];

  // رقم بحث متزايد — نتائج وإضافات أي بحث قديم بتتجاهل
  int _searchToken = 0;

  // مدخل محلي من بنك الكلمات المدمج (بديل أوفلاين عند فشل النت)
  WordEntry? _localEntry;

  DictLibrary? _library;

  @override
  void initState() {
    super.initState();
    DictLibrary.load().then((lib) {
      if (mounted) setState(() => _library = lib);
    });
  }

  String? get _currentWord =>
      _result?.word ?? _localEntry?.word;

  Future<void> _toggleFavorite() async {
    final lib = _library;
    final w = _currentWord;
    if (lib == null || w == null) return;
    await lib.toggleFavorite(w);
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search([String? preset]) async {
    final word = (preset ?? _controller.text).trim();
    if (word.isEmpty) return;
    if (preset != null) _controller.text = preset;
    FocusScope.of(context).unfocus();
    final token = ++_searchToken;
    setState(() {
      _loading = true;
      _error = null;
      _notFound = false;
      _result = null;
      _localEntry = null;
      _translation = null;
      _translationTried = false;
      _related = [];
    });
    try {
      final result = await widget.dictService.lookup(word);
      if (!mounted || token != _searchToken) return;
      if (result == null) {
        // مش موجودة أونلاين — لو عندنا في البنك المدمج نعرضها
        if (!_showLocalFallback(word)) {
          setState(() {
            _loading = false;
            _notFound = true;
          });
        }
        return;
      }
      setState(() {
        _loading = false;
        _result = result;
      });
      _library?.recordSearch(result.word);
      // الترجمة والكلمات المرتبطة بييجوا في الخلفية، best-effort
      _loadExtras(result.word, token);
    } catch (_) {
      if (!mounted || token != _searchToken) return;
      // النت فشل — لو الكلمة في البنك المدمج نعرضها أوفلاين
      if (!_showLocalFallback(word)) {
        setState(() {
          _loading = false;
          _error = 'connection';
        });
      }
    }
  }

  /// بديل أوفلاين: بيعرض مدخل الكلمة من بنك الكلمات المدمج.
  /// بيرجع true لو الكلمة موجودة واتعرضت.
  bool _showLocalFallback(String word) {
    final local = bankWord(word);
    if (local == null) return false;
    _library?.recordSearch(local.word);
    setState(() {
      _loading = false;
      _localEntry = local;
    });
    return true;
  }

  Future<void> _loadExtras(String word, int token) async {
    final translation = await widget.dictService.translateToArabic(word);
    final related = await widget.dictService.relatedWords(word);
    // تجاهل إضافات بحث قديم: في بحث أحدث بدأ أو النتيجة اتغيرت
    if (!mounted || token != _searchToken || _result?.word != word) return;
    setState(() {
      _translation = translation;
      _translationTried = true;
      _related = related;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    return Scaffold(
      appBar: AppBar(title: Text(s.dictionaryTitle)),
      body: AppBackground(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
          Row(
            children: [
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: TextField(
                    controller: _controller,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: s.searchHint,
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onSubmitted: (_) => _search(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _loading ? null : () => _search(),
                child: Text(s.search),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (_loading)
            Center(
              child: Column(
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 12),
                  Text(s.searching),
                ],
              ),
            )
          else if (_localEntry != null)
            _localView(context)
          else if (_notFound)
            _messageCard(context, s.wordNotFound(_controller.text.trim()))
          else if (_error != null)
            _messageCard(context, s.connectionError)
          else if (_result == null)
            _messageCard(context, s.searchIntro),
          if (!_loading &&
              _result == null &&
              _localEntry == null &&
              _error == null &&
              !_notFound &&
              _library != null &&
              (_library!.history.isNotEmpty ||
                  _library!.favorites.isNotEmpty)) ...[
            if (_library!.favorites.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(s.favoritesLabel,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _library!.favorites
                    .map((w) => ActionChip(
                          avatar: const Icon(Icons.star,
                              size: 16, color: Colors.amber),
                          label: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(w),
                          ),
                          onPressed: () => _search(w),
                        ))
                    .toList(),
              ),
            ],
            if (_library!.history.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(s.recentSearches,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _library!.history
                    .map((w) => ActionChip(
                          label: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(w),
                          ),
                          onPressed: () => _search(w),
                        ))
                    .toList(),
              ),
            ],
          ]
          else
            _resultView(context),
          ],
        ),
      ),
    );
  }

  /// عرض المدخل المحلي (أوفلاين) من بنك الكلمات المدمج.
  Widget _localView(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    final e = _localEntry!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          color: theme.colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    e.word,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text('${e.partOfSpeech} • ${e.level}'),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => widget.ttsService.pronounce(e.word),
                  icon: const Icon(Icons.volume_up),
                  label: Text(s.listen),
                ),
                IconButton(
                  icon: Icon(
                    (_library?.isFavorite(e.word) ?? false)
                        ? Icons.star
                        : Icons.star_border,
                    color: Colors.amber,
                    size: 30,
                  ),
                  tooltip: (_library?.isFavorite(e.word) ?? false)
                      ? s.favoriteRemove
                      : s.favoriteAdd,
                  onPressed: _toggleFavorite,
                ),
                const SizedBox(height: 12),
                Chip(
                  avatar: const Icon(Icons.wifi_off, size: 16),
                  label: Text(s.offlineBankNote),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.definition,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(e.definitionEn,
                      style: const TextStyle(fontSize: 15)),
                ),
                const SizedBox(height: 12),
                Text(s.arabicMeaning,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(e.meaningAr,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                Text(s.example,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(e.exampleEn,
                      style: const TextStyle(fontStyle: FontStyle.italic)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _messageCard(BuildContext context, String text) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Text(text, textAlign: TextAlign.center),
      ),
    );
  }

  Widget _resultView(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    final r = _result!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          color: theme.colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    r.word,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (r.phonetic != null) ...[
                  const SizedBox(height: 4),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(r.phonetic!,
                        style: theme.textTheme.titleMedium),
                  ),
                ],
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => widget.ttsService
                      .pronounce(r.word, audioUrl: r.audioUrl),
                  icon: const Icon(Icons.volume_up),
                  label: Text(s.listen),
                ),
                IconButton(
                  icon: Icon(
                    (_library?.isFavorite(r.word) ?? false)
                        ? Icons.star
                        : Icons.star_border,
                    color: Colors.amber,
                    size: 30,
                  ),
                  tooltip: (_library?.isFavorite(r.word) ?? false)
                      ? s.favoriteRemove
                      : s.favoriteAdd,
                  onPressed: _toggleFavorite,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.arabicMeaning,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                if (_translation != null)
                  Text(_translation!,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold))
                else if (_translationTried)
                  Text(s.translationUnavailable,
                      style: theme.textTheme.bodySmall)
                else
                  const Text('…'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...r.meanings.map((m) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(m.partOfSpeech,
                          style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              fontStyle: FontStyle.italic)),
                    ),
                    const SizedBox(height: 8),
                    ...m.definitions.take(3).map((d) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('• ${d.definition}',
                                    style: const TextStyle(fontSize: 15)),
                                if (d.example != null)
                                  Text('"${d.example}"',
                                      style: const TextStyle(
                                          fontStyle: FontStyle.italic,
                                          color: Colors.grey)),
                              ],
                            ),
                          ),
                        )),
                  ],
                ),
              ),
            )),
        if (_related.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(s.relatedWords,
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _related
                .map((w) => ActionChip(
                      label: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(w),
                      ),
                      onPressed: () => _search(w),
                    ))
                .toList(),
          ),
        ],
      ],
    );
  }
}
