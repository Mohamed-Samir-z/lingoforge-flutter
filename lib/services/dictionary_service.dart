import 'dart:collection';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// نتيجة بحث في القاموس من Free Dictionary API.
class DictionaryResult {
  final String word;
  final String? phonetic;
  final String? audioUrl; // رابط MP3 لنطق حقيقي، لو متاح
  final List<DictionaryMeaning> meanings;

  const DictionaryResult({
    required this.word,
    this.phonetic,
    this.audioUrl,
    required this.meanings,
  });
}

class DictionaryMeaning {
  final String partOfSpeech;
  final List<DictionaryDefinition> definitions;

  const DictionaryMeaning({
    required this.partOfSpeech,
    required this.definitions,
  });
}

class DictionaryDefinition {
  final String definition;
  final String? example;

  const DictionaryDefinition({required this.definition, this.example});
}

/// خدمة الكلمات والقاموس.
///
/// المصادر (كلها مجانية ومن غير مفاتيح API):
/// - Free Dictionary API: تعريفات ونطق صوتي حقيقي (MP3).
/// - Datamuse: كلمات مشابهة ومرادفات وكلمات مرتبطة بالمعنى.
/// - MyMemory: ترجمة عربية "على قد ما تقدر" (best-effort) — حصتها
///   اليومية بتخلص بسرعة، فأي فشل فيها بيعدي بصمت ومبيكسرش التطبيق.
///
/// قابلية الاختبار: [client] اختياري للحقن (الافتراضي عميل http
/// عادي)، فالاستدعاءات الحالية `DictionaryService()` زي ما هي.
/// كل الـ caches محدودة LRU، وفي negative cache محدود للكلمات
/// غير الموجودة عشان ما نعيدش fetch لنفس الكلمة. تحليل JSON
/// دفاعي: أي عنصر مشوه يُتخطى، والبنية غير القابلة للاستخدام
/// كلها بتترمي كـ [FormatException] بدل ما تتحول لنتيجة ناقصة.
class DictionaryService {
  static const _dictBase = 'https://api.dictionaryapi.dev/api/v2/entries/en';
  static const _datamuseBase = 'https://api.datamuse.com/words';
  static const _myMemoryBase = 'https://api.mymemory.translated.net/get';

  static const int _cacheMax = 50;

  final http.Client _client;
  final Duration _timeout;

  DictionaryService({http.Client? client, Duration? timeout})
      : _client = client ?? http.Client(),
        _timeout = timeout ?? const Duration(seconds: 12);

  final LinkedHashMap<String, DictionaryResult> _dictCache =
      LinkedHashMap<String, DictionaryResult>();
  final LinkedHashMap<String, String> _translationCache =
      LinkedHashMap<String, String>();
  final LinkedHashMap<String, List<String>> _relatedCache =
      LinkedHashMap<String, List<String>>();

  /// كلمات ثبت إنها مش موجودة (404 / قائمة فارغة).
  final LinkedHashSet<String> _notFoundCache = LinkedHashSet<String>();

  void dispose() => _client.close();

  static V? _cacheGet<K, V>(LinkedHashMap<K, V> cache, K key) {
    final value = cache.remove(key);
    if (value == null) return null;
    cache[key] = value; // الأحدث استخدامًا في الآخر
    return value;
  }

  static void _cachePut<K, V>(LinkedHashMap<K, V> cache, K key, V value) {
    cache.remove(key);
    cache[key] = value;
    while (cache.length > _cacheMax) {
      cache.remove(cache.keys.first);
    }
  }

  void _rememberNotFound(String word) {
    _notFoundCache.remove(word);
    _notFoundCache.add(word);
    while (_notFoundCache.length > _cacheMax) {
      _notFoundCache.remove(_notFoundCache.first);
    }
  }

  static Map<dynamic, dynamic>? _asMap(Object? value) =>
      value is Map ? value : null;

  static List<dynamic> _asList(Object? value) =>
      value is List ? value : const [];

  static String? _asText(Object? value) {
    if (value is! String) return null;
    final text = value.trim();
    return text.isEmpty ? null : text;
  }

  static String? _asAudioUrl(Object? value) {
    final text = _asText(value);
    if (text == null) return null;
    final uri = Uri.tryParse(text);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      return null;
    }
    return text;
  }

  /// بحث كامل عن كلمة في القاموس. بيرجع null لو الكلمة مش موجودة.
  /// بيرمي عند فشل الشبكة أو رد مشوه البنية، عشان الشاشة تعرض
  /// حالة خطأ أو البديل المحلي بدل «مش موجودة» كاذبة.
  Future<DictionaryResult?> lookup(String word) async {
    final w = word.trim().toLowerCase();
    if (w.isEmpty) return null;
    final cached = _cacheGet(_dictCache, w);
    if (cached != null) return cached;
    if (_notFoundCache.contains(w)) {
      _rememberNotFound(w);
      return null;
    }

    final uri = Uri.parse('$_dictBase/${Uri.encodeComponent(w)}');
    final response = await _client.get(uri).timeout(_timeout);
    if (response.statusCode == 404) {
      _rememberNotFound(w);
      return null;
    }
    if (response.statusCode != 200) {
      throw Exception('Dictionary request failed: ${response.statusCode}');
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw const FormatException('Dictionary response is not valid JSON');
    }
    if (decoded is! List) {
      throw const FormatException('Dictionary response has unexpected shape');
    }
    if (decoded.isEmpty) {
      _rememberNotFound(w);
      return null;
    }
    final entry = _asMap(decoded.first);
    if (entry == null) {
      throw const FormatException('Dictionary entry has unexpected shape');
    }

    String? phonetic = _asText(entry['phonetic']);
    String? audioUrl;
    for (final rawPhonetic in _asList(entry['phonetics']).take(20)) {
      final map = _asMap(rawPhonetic);
      if (map == null) continue;
      phonetic ??= _asText(map['text']);
      audioUrl ??= _asAudioUrl(map['audio']);
      if (phonetic != null && audioUrl != null) break;
    }

    final meanings = <DictionaryMeaning>[];
    for (final rawMeaning in _asList(entry['meanings']).take(10)) {
      final map = _asMap(rawMeaning);
      if (map == null) continue;
      final defs = <DictionaryDefinition>[];
      for (final rawDef in _asList(map['definitions']).take(10)) {
        final dmap = _asMap(rawDef);
        if (dmap == null) continue;
        final def = _asText(dmap['definition']);
        if (def == null) continue;
        defs.add(DictionaryDefinition(
          definition: def,
          example: _asText(dmap['example']),
        ));
      }
      if (defs.isNotEmpty) {
        meanings.add(DictionaryMeaning(
          partOfSpeech: _asText(map['partOfSpeech']) ?? '',
          definitions: defs,
        ));
      }
    }
    if (meanings.isEmpty) {
      throw const FormatException('Dictionary entry has no usable meanings');
    }

    final result = DictionaryResult(
      word: _asText(entry['word']) ?? w,
      phonetic: phonetic,
      audioUrl: audioUrl,
      meanings: meanings,
    );
    _cachePut(_dictCache, w, result);
    return result;
  }

  /// ترجمة عربية best-effort من MyMemory.
  /// بترجع null بصمت لو الحصة خلصانة أو مفيش نت — التطبيق مبيقفش عليها.
  /// الفشل لا يُخزَّن في الـ cache عشان المحاولة الجاية تقدر تنجح.
  Future<String?> translateToArabic(String text) async {
    final t = text.trim();
    if (t.isEmpty) return null;
    final key = t.toLowerCase();
    final cached = _cacheGet(_translationCache, key);
    if (cached != null) return cached;
    try {
      final uri = Uri.parse(_myMemoryBase).replace(queryParameters: {
        'q': t,
        'langpair': 'en|ar',
      });
      final response = await _client.get(uri).timeout(_timeout);
      if (response.statusCode != 200) return null;
      final data = _asMap(jsonDecode(utf8.decode(response.bodyBytes)));
      final responseData = _asMap(data?['responseData']);
      final translated = _asText(responseData?['translatedText']);
      if (translated == null) return null;
      // MyMemory بيحط رسالة تحذير الحصة جوه النص نفسه لما الحصة تخلص
      final upper = translated.toUpperCase();
      if (upper.contains('MYMEMORY WARNING') || upper.contains('QUOTA')) {
        return null;
      }
      // لو الترجمة هي نفس النص، يبقى مفيش ترجمة حقيقية
      if (translated.toLowerCase() == t.toLowerCase()) return null;
      _cachePut(_translationCache, key, translated);
      return translated;
    } catch (_) {
      return null; // best-effort: أي خطأ بيعدي بصمت
    }
  }

  /// كلمات مرتبطة بالمعنى (ml=) أو مرادفات (rel_syn=) من Datamuse.
  /// مفيدة لتوسيع تلميحات الألعاب. بترجع لستة فاضية عند أي فشل.
  Future<List<String>> relatedWords(String word,
      {bool synonyms = false}) async {
    final w = word.trim().toLowerCase();
    if (w.isEmpty) return [];
    final key = '${synonyms ? 'syn' : 'ml'}:$w';
    final cached = _cacheGet(_relatedCache, key);
    if (cached != null) return List<String>.of(cached);
    try {
      final uri = Uri.parse(_datamuseBase).replace(queryParameters: {
        synonyms ? 'rel_syn' : 'ml': w,
        'max': '10',
      });
      final response = await _client.get(uri).timeout(_timeout);
      if (response.statusCode != 200) return [];
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! List) return [];
      final seen = <String>{};
      final words = <String>[];
      for (final item in decoded.take(20)) {
        final map = _asMap(item);
        final related = _asText(map?['word'])?.toLowerCase();
        if (related == null || related == w || !seen.add(related)) continue;
        words.add(related);
        if (words.length >= 10) break;
      }
      _cachePut(_relatedCache, key, List<String>.unmodifiable(words));
      return words;
    } catch (_) {
      return [];
    }
  }
}
