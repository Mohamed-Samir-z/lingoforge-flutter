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
class DictionaryService {
  static const _dictBase = 'https://api.dictionaryapi.dev/api/v2/entries/en';
  static const _datamuseBase = 'https://api.datamuse.com/words';
  static const _myMemoryBase = 'https://api.mymemory.translated.net/get';

  final Map<String, DictionaryResult> _dictCache = {};
  final Map<String, String> _translationCache = {};
  final Map<String, List<String>> _relatedCache = {};

  static const _timeout = Duration(seconds: 12);

  /// بحث كامل عن كلمة في القاموس. بيرجع null لو الكلمة مش موجودة.
  Future<DictionaryResult?> lookup(String word) async {
    final w = word.trim().toLowerCase();
    if (w.isEmpty) return null;
    if (_dictCache.containsKey(w)) return _dictCache[w];

    final uri = Uri.parse('$_dictBase/${Uri.encodeComponent(w)}');
    final response = await http.get(uri).timeout(_timeout);
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw Exception('Dictionary request failed: ${response.statusCode}');
    }

    final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
    if (data.isEmpty) return null;
    final entry = data.first as Map<String, dynamic>;

    String? phonetic = entry['phonetic'] as String?;
    String? audioUrl;
    final phonetics = entry['phonetics'] as List<dynamic>? ?? [];
    for (final p in phonetics) {
      final map = p as Map<String, dynamic>;
      phonetic ??= map['text'] as String?;
      final audio = map['audio'] as String?;
      if (audioUrl == null && audio != null && audio.isNotEmpty) {
        audioUrl = audio;
      }
    }

    final meanings = <DictionaryMeaning>[];
    final rawMeanings = entry['meanings'] as List<dynamic>? ?? [];
    for (final m in rawMeanings) {
      final map = m as Map<String, dynamic>;
      final defs = <DictionaryDefinition>[];
      final rawDefs = map['definitions'] as List<dynamic>? ?? [];
      for (final d in rawDefs) {
        final dmap = d as Map<String, dynamic>;
        final def = dmap['definition'] as String?;
        if (def != null) {
          defs.add(DictionaryDefinition(
            definition: def,
            example: dmap['example'] as String?,
          ));
        }
      }
      if (defs.isNotEmpty) {
        meanings.add(DictionaryMeaning(
          partOfSpeech: (map['partOfSpeech'] as String?) ?? '',
          definitions: defs,
        ));
      }
    }

    final result = DictionaryResult(
      word: (entry['word'] as String?) ?? w,
      phonetic: phonetic,
      audioUrl: audioUrl,
      meanings: meanings,
    );
    _dictCache[w] = result;
    return result;
  }

  /// ترجمة عربية best-effort من MyMemory.
  /// بترجع null بصمت لو الحصة خلصانة أو مفيش نت — التطبيق مبيقفش عليها.
  Future<String?> translateToArabic(String text) async {
    final t = text.trim();
    if (t.isEmpty) return null;
    if (_translationCache.containsKey(t)) return _translationCache[t];
    try {
      final uri = Uri.parse(_myMemoryBase).replace(queryParameters: {
        'q': t,
        'langpair': 'en|ar',
      });
      final response = await http.get(uri).timeout(_timeout);
      if (response.statusCode != 200) return null;
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final responseData = data['responseData'] as Map<String, dynamic>?;
      final translated = responseData?['translatedText'] as String?;
      if (translated == null || translated.isEmpty) return null;
      // MyMemory بيحط رسالة تحذير الحصة جوه النص نفسه لما الحصة تخلص
      if (translated.toUpperCase().contains('MYMEMORY WARNING') ||
          translated.toUpperCase().contains('QUOTA')) {
        return null;
      }
      // لو الترجمة هي نفس النص، يبقى مفيش ترجمة حقيقية
      if (translated.toLowerCase() == t.toLowerCase()) return null;
      _translationCache[t] = translated;
      return translated;
    } catch (_) {
      return null; // best-effort: أي خطأ بيعدي بصمت
    }
  }

  /// كلمات مرتبطة بالمعنى (ml=) أو مرادفات (rel_syn=) من Datamuse.
  /// مفيدة لتوسيع تلميحات الألعاب. بترجع لستة فاضية عند أي فشل.
  Future<List<String>> relatedWords(String word, {bool synonyms = false}) async {
    final w = word.trim().toLowerCase();
    if (w.isEmpty) return [];
    final key = '${synonyms ? 'syn' : 'ml'}:$w';
    if (_relatedCache.containsKey(key)) return _relatedCache[key]!;
    try {
      final uri = Uri.parse(_datamuseBase).replace(queryParameters: {
        synonyms ? 'rel_syn' : 'ml': w,
        'max': '10',
      });
      final response = await http.get(uri).timeout(_timeout);
      if (response.statusCode != 200) return [];
      final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
      final words = data
          .map((e) => (e as Map<String, dynamic>)['word'] as String?)
          .whereType<String>()
          .toList();
      _relatedCache[key] = words;
      return words;
    } catch (_) {
      return [];
    }
  }
}
