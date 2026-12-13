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
/// - لو النت فشل والكلمة في بنك الكلمات المدمج، بنعرضها أوفلاين.
///
/// العرض حالات صريحة mutually exclusive ([_DictViewState]):
/// كل حالة ليها ويدجت واحدة، ونتيجة البحث بتتمرر كباراميتر
/// غير قابل للـ null — مفيش unsafe null assertion على النتيجة.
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

enum _DictViewState {
  initial,
  favorites,
  history,
  loading,
  localResult,
  onlineResult,
  empty,
  error,
}

class _DictionaryScreenState extends State<DictionaryScreen> {
  final TextEditingController _controller = TextEditingController();

  _DictViewState _state = _DictViewState.initial;
  DictionaryResult? _result;
  WordEntry? _localEntry;
  String _searchedWord = '';
  String? _translation;
  bool _translationTried = false;
  List<String> _related = [];

  // رقم بحث متزايد — نتائج وإضافات أي بحث قديم بتتجاهل
  int _searchToken = 0;

  DictLibrary? _library;

  @override
  void initState() {
    super.initState();
    DictLibrary.load().then((lib) {
      if (!mounted) return;
      setState(() {
        _library = lib;
        if (_isLibraryState) _state = _libraryState();
      });
    }).catchError((Object _) {
      if (!mounted) return;
      setState(() {
        _library = DictLibrary(<String>[], <String>[]);
        if (_isLibraryState) _state = _libraryState();
      });
    });
  }

  /// حالة المكتبة (قبل أي بحث / بعد بحث فارغ) حسب المفضلة والسجل.
  _DictViewState _libraryState() {
    final lib = _library;
    if (lib != null && lib.favorites.isNotEmpty) {
      return _DictViewState.favorites;
    }
    if (lib != null && lib.history.isNotEmpty) {
      return _DictViewState.history;
    }
    return _DictViewState.initial;
  }

  bool get _isLibraryState =>
      _state == _DictViewState.initial ||
      _state == _DictViewState.favorites ||
      _state == _DictViewState.history;

  String? get _currentWord => switch (_state) {
        _DictViewState.onlineResult => _result?.word,
        _DictViewState.localResult => _localEntry?.word,
        _ => null,
      };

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
    if (preset != null) _controller.text = preset;
    if (word.isEmpty) {
      // بحث فارغ بيرجع لحالة المكتبة بدل ما يسيب نتيجة قديمة.
      _searchToken++;
      setState(() {
        _result = null;
        _localEntry = null;
        _searchedWord = '';
        _translation = null;
        _translationTried = false;
        _related = [];
        _state = _libraryState();
      });
      return;
    }
    // نفس الكلمة وهي بتتحمّل: مفيش fetch مكرر.
    if (_state == _DictViewState.loading &&
        _searchedWord.toLowerCase() == word.toLowerCase()) {
      return;
    }
    FocusScope.of(context).unfocus();
    final token = ++_searchToken;
    setState(() {
      _state = _DictViewState.loading;
      _searchedWord = word;
      _result = null;
      _localEntry = null;
      _translation = null;
      _translationTried = false;
      _related = [];
    });
    if (_showLocalFallback(word)) return;
    try {
      final result = await widget.dictService.lookup(word);
      if (!mounted || token != _searchToken) return;
      if (result == null) {
        // مش موجودة أونلاين — لو عندنا في البنك المدمج نعرضها
        if (!_showLocalFallback(word)) {
          setState(() => _state = _DictViewState.empty);
        }
        return;
      }
      setState(() {
        _result = result;
        _state = _DictViewState.onlineResult;
      });
      _recordSearch(result.word);
      // الترجمة والكلمات المرتبطة بييجوا في الخلفية، best-effort
      _loadExtras(result.word, token);
    } catch (_) {
      if (!mounted || token != _searchToken) return;
      // النت فشل — لو الكلمة في البنك المدمج نعرضها أوفلاين
      if (!_showLocalFallback(word)) {
        setState(() => _state = _DictViewState.error);
      }
    }
  }

  void _recordSearch(String word) {
    final lib = _library;
    if (lib == null) return;
    lib.recordSearch(word).then((_) {
      if (mounted && _isLibraryState) {
        setState(() => _state = _libraryState());
      }
    }).catchError((Object _) {});
  }

  /// بديل أوفلاين: بيعرض مدخل الكلمة من بنك الكلمات المدمج.
  /// بيرجع true لو الكلمة موجودة واتعرضت.
  bool _showLocalFallback(String word) {
    final local = bankWord(word);
    if (local == null) return false;
    setState(() {
      _localEntry = local;
      _state = _DictViewState.localResult;
    });
    _recordSearch(local.word);
    return true;
  }

  Future<void> _loadExtras(String word, int token) async {
    final results = await Future.wait<Object?>([
      widget.dictService.translateToArabic(word),
      widget.dictService.relatedWords(word),
    ]);
    // تجاهل إضافات بحث قديم: في بحث أحدث بدأ أو النتيجة اتغيرت
    if (!mounted || token != _searchToken) return;
    if (_state != _DictViewState.onlineResult || _result?.word != word) {
      return;
    }
    setState(() {
      _translation = results[0] as String?;
      _translationTried = true;
      _related = (results[1] as List<String>?) ?? [];
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final loading = _state == _DictViewState.loading;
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
                  onPressed: loading ? null : () => _search(),
                  child: Text(s.search),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              s.dictionaryNetworkNote,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            _body(context),
          ],
        ),
      ),
    );
  }

  /// ويدجت واحدة بالضبط لكل حالة.
  Widget _body(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    switch (_state) {
      case _DictViewState.loading:
        return Center(
          child: Column(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 12),
              Text(s.searching),
            ],
          ),
        );
      case _DictViewState.onlineResult:
        final result = _result;
        if (result == null) return _messageCard(context, s.searchIntro);
        return _resultView(context, result);
      case _DictViewState.localResult:
        final entry = _localEntry;
        if (entry == null) return _messageCard(context, s.searchIntro);
        return _localView(context, entry);
      case _DictViewState.empty:
        return _messageCard(context, s.wordNotFound(_searchedWord));
      case _DictViewState.error:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _messageCard(context, s.connectionError),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _search(_searchedWord),
              icon: const Icon(Icons.refresh),
              label: Text(s.retry),
            ),
          ],
        );
      case _DictViewState.initial:
      case _DictViewState.favorites:
      case _DictViewState.history:
        return _libraryView(context);
    }
  }

  /// الحالة الابتدائية: مقدمة + مفضلة + سجل (حسب المتاح).
  Widget _libraryView(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final lib = _library;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _messageCard(context, s.searchIntro),
        if (lib != null && lib.favorites.isNotEmpty) ...[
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
            children: lib.favorites
                .map((w) => ActionChip(
                      avatar:
                          const Icon(Icons.star, size: 16, color: Colors.amber),
                      label: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(w),
                      ),
                      onPressed: () => _search(w),
                    ))
                .toList(),
          ),
        ],
        if (lib != null && lib.history.isNotEmpty) ...[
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
            children: lib.history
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

  Widget _favoriteButton(BuildContext context, String word) {
    final s = LanguageScope.of(context).strings;
    final isFavorite = _library?.isFavorite(word) ?? false;
    return IconButton(
      icon: Icon(
        isFavorite ? Icons.star : Icons.star_border,
        color: Colors.amber,
        size: 30,
      ),
      tooltip: isFavorite ? s.favoriteRemove : s.favoriteAdd,
      onPressed: _toggleFavorite,
    );
  }

  /// عرض المدخل المحلي (أوفلاين) من بنك الكلمات المدمج.
  Widget _localView(BuildContext context, WordEntry e) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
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
                _favoriteButton(context, e.word),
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

  Widget _resultView(BuildContext context, DictionaryResult r) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    final phonetic = r.phonetic;
    final translation = _translation;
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
                if (phonetic != null) ...[
                  const SizedBox(height: 4),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(phonetic, style: theme.textTheme.titleMedium),
                  ),
                ],
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () =>
                      widget.ttsService.pronounce(r.word, audioUrl: r.audioUrl),
                  icon: const Icon(Icons.volume_up),
                  label: Text(s.listen),
                ),
                _favoriteButton(context, r.word),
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
                if (translation != null)
                  Text(translation,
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
