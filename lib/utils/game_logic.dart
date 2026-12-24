import 'dart:math';

import '../models/word_entry.dart';

/// منطق ألعاب نقي وقابل للاختبار: بناء اختيارات فريدة، إخفاء كلمة
/// الجملة كـ token كامل، خلط الحروف، وحساب مكافآت عادلة.
///
/// لا يعتمد على Flutter ولا على أي خدمة، عشان كل قاعدة تتاختبر لوحدها.

/// تطبيع نص اختيار للمقارنة: حروف صغيرة، مسافات مفردة، من غير
/// علامات ترقيم/تشكيل عربي/تطويل. الهدف منع تكرار شكلي زي
/// "ماء" و"ماء " أو "Water" و"water".
String normalizeOptionText(String input) {
  var text = input.toLowerCase().trim();
  // تشكيل عربي + تطويل.
  text = text.replaceAll(RegExp(r'[ً-ٰٟـ]'), '');
  text = text.replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ');
  return text.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// أجزاء المعنى البديلة: "مية / ماء" معناها بديلين، وأي اختيار
/// بيشارك أي بديل مع الهدف يعتبر تكرارًا دلاليًا حتى لو النص الكلي
/// مختلف (مثال: الهدف "مية / ماء" والمشتت "ماء").
Set<String> meaningAlternatives(String meaning) {
  return meaning
      .split(RegExp(r'[/،,;؛]'))
      .map(normalizeOptionText)
      .where((part) => part.isNotEmpty)
      .toSet();
}

bool _sharesMeaning(String a, String b) {
  final left = meaningAlternatives(a);
  final right = meaningAlternatives(b);
  if (left.isEmpty || right.isEmpty) {
    return normalizeOptionText(a) == normalizeOptionText(b);
  }
  return left.intersection(right).isNotEmpty;
}

/// درجة قرب مشتت من الهدف: نفس التصنيف ونوع الكلمة والمستوى
/// بيخلوا الاختيار معقولًا ومش واضح الغلط من أول نظرة.
int distractorAffinity(WordEntry target, WordEntry candidate) {
  var score = 0;
  if (candidate.category == target.category) score += 4;
  if (candidate.partOfSpeech == target.partOfSpeech) score += 3;
  if (candidate.level == target.level) score += 3;
  return score;
}

/// ترتيب المرشحين: الأقرب دلاليًا الأول، وعشوائي داخل نفس الدرجة.
/// بنخلط الأول وبعدين نجمّع في buckets عشان العشوائية تفضل موجودة
/// (sort في Dart مش مضمون الاستقرار).
List<WordEntry> _rankedCandidates(
  WordEntry target,
  Iterable<WordEntry> pool,
  Random random,
) {
  final shuffled = pool.toList()..shuffle(random);
  final buckets = <int, List<WordEntry>>{};
  for (final candidate in shuffled) {
    buckets
        .putIfAbsent(distractorAffinity(target, candidate), () => [])
        .add(candidate);
  }
  final scores = buckets.keys.toList()..sort((a, b) => b.compareTo(a));
  return [for (final score in scores) ...buckets[score]!];
}

/// اختيار مشتتات (entries) فريدة:
/// - مش نفس كلمة الهدف نصيًا.
/// - مش نفس معنى الهدف ولا بتشاركه بديل معنى (دلاليًا).
/// - مش مكررة بينها وبين بعضها في الكلمة أو المعنى.
/// - تفضيل نفس category/POS/CEFR، وبعدين fallback لباقي الـ pool
///   ثم [fallbackPool] لو الـ pool الأساسي مش كفاية.
List<WordEntry> pickDistractorEntries(
  WordEntry target,
  Iterable<WordEntry> pool, {
  int count = 3,
  Random? random,
  Iterable<WordEntry> fallbackPool = const [],
}) {
  final rnd = random ?? Random();
  final picked = <WordEntry>[];
  final usedWords = <String>{normalizeOptionText(target.word)};
  final usedMeanings = <String>{...meaningAlternatives(target.meaningAr)};

  void consider(Iterable<WordEntry> source) {
    for (final candidate in _rankedCandidates(target, source, rnd)) {
      if (picked.length >= count) return;
      final wordKey = normalizeOptionText(candidate.word);
      if (wordKey.isEmpty || usedWords.contains(wordKey)) continue;
      if (_sharesMeaning(candidate.meaningAr, target.meaningAr)) continue;
      final alternatives = meaningAlternatives(candidate.meaningAr);
      if (alternatives.intersection(usedMeanings).isNotEmpty) continue;
      // نفس التعريف الإنجليزي = التلميح ممكن ينطبق على اختيارين.
      if (normalizeOptionText(candidate.definitionEn) ==
          normalizeOptionText(target.definitionEn)) {
        continue;
      }
      picked.add(candidate);
      usedWords.add(wordKey);
      usedMeanings.addAll(alternatives);
    }
  }

  consider(pool);
  if (picked.length < count) consider(fallbackPool);
  return picked;
}

/// اختيارات معنى عربي فريدة نصيًا ودلاليًا، شاملة معنى الهدف مرة
/// واحدة بس، ومخلوطة. لو البيانات مش كفاية بترجع أقل من [count]
/// بدل ما تكرر معنى (fallback آمن).
List<String> buildMeaningOptions(
  WordEntry target,
  Iterable<WordEntry> pool, {
  int count = 4,
  Random? random,
  Iterable<WordEntry> fallbackPool = const [],
}) {
  final rnd = random ?? Random();
  final distractors = pickDistractorEntries(
    target,
    pool,
    count: count - 1,
    random: rnd,
    fallbackPool: fallbackPool,
  );
  return [target.meaningAr, ...distractors.map((e) => e.meaningAr)]
    ..shuffle(rnd);
}

/// اختيارات كلمات إنجليزية فريدة (الهدف + مشتتات معقولة)، مخلوطة.
/// المشتتات لا تشارك الهدف في المعنى أو التعريف، عشان التلميح
/// ميقبلش إجابتين.
List<WordEntry> buildWordOptions(
  WordEntry target,
  Iterable<WordEntry> pool, {
  int count = 4,
  Random? random,
  Iterable<WordEntry> fallbackPool = const [],
}) {
  final rnd = random ?? Random();
  final distractors = pickDistractorEntries(
    target,
    pool,
    count: count - 1,
    random: rnd,
    fallbackPool: fallbackPool,
  );
  return [target, ...distractors]..shuffle(rnd);
}

// ---------------------------------------------------------------------------
// Sentence: إخفاء token كامل بصيغته المصرفة
// ---------------------------------------------------------------------------

enum InflectionKind {
  base,
  sForm,
  past,
  ing,
  comparative,
  superlative,
  adverb,
  unknown
}

/// نتيجة إخفاء كلمة من جملة مثال.
class SentenceBlank {
  /// الجملة بعد استبدال الـ token الكامل بـ ______.
  final String blanked;

  /// الصيغة اللي كانت ظاهرة فعلًا في الجملة (مثلًا "eyes" أو "decided").
  final String answerForm;

  final InflectionKind kind;

  const SentenceBlank({
    required this.blanked,
    required this.answerForm,
    required this.kind,
  });

  /// الصيغ المقبولة كإجابة: الصيغة المعروضة والصيغة الأساسية.
  Set<String> acceptedForms(String baseWord) => {
        normalizeOptionText(answerForm),
        normalizeOptionText(baseWord),
      };

  bool isAccepted(String option, String baseWord) =>
      acceptedForms(baseWord).contains(normalizeOptionText(option));
}

bool _isVowel(String ch) => 'aeiou'.contains(ch);

bool _endsConsonantY(String word) =>
    word.length >= 2 && word.endsWith('y') && !_isVowel(word[word.length - 2]);

bool _shouldDoubleFinal(String word) {
  if (word.length < 3) return false;
  final a = word[word.length - 3];
  final b = word[word.length - 2];
  final c = word[word.length - 1];
  return !_isVowel(a) && _isVowel(b) && !_isVowel(c) && !'wxy'.contains(c);
}

/// توليد الصيغ المصرفة المنتظمة لكلمة، مع نوع كل صيغة.
Map<String, InflectionKind> inflectedForms(String baseWord) {
  final base = baseWord.toLowerCase().trim();
  final forms = <String, InflectionKind>{base: InflectionKind.base};
  if (base.isEmpty) return forms;

  void add(String form, InflectionKind kind) {
    forms.putIfAbsent(form, () => kind);
  }

  // جمع / مضارع مع s
  if (RegExp(r'(s|x|z|ch|sh)$').hasMatch(base)) {
    add('${base}es', InflectionKind.sForm);
  } else if (_endsConsonantY(base)) {
    add('${base.substring(0, base.length - 1)}ies', InflectionKind.sForm);
  } else if (base.endsWith('fe')) {
    add('${base.substring(0, base.length - 2)}ves', InflectionKind.sForm);
  } else if (base.endsWith('f')) {
    add('${base.substring(0, base.length - 1)}ves', InflectionKind.sForm);
  }
  add('${base}s', InflectionKind.sForm);
  add('${base}es', InflectionKind.sForm);

  // ماضي منتظم
  if (base.endsWith('e')) {
    add('${base}d', InflectionKind.past);
  } else if (_endsConsonantY(base)) {
    add('${base.substring(0, base.length - 1)}ied', InflectionKind.past);
  } else if (_shouldDoubleFinal(base)) {
    add('$base${base[base.length - 1]}ed', InflectionKind.past);
  }
  add('${base}ed', InflectionKind.past);

  // ing
  if (base.endsWith('ie')) {
    add('${base.substring(0, base.length - 2)}ying', InflectionKind.ing);
  } else if (base.endsWith('e') && !base.endsWith('ee')) {
    add('${base.substring(0, base.length - 1)}ing', InflectionKind.ing);
  } else if (_shouldDoubleFinal(base)) {
    add('$base${base[base.length - 1]}ing', InflectionKind.ing);
  }
  add('${base}ing', InflectionKind.ing);

  // مقارنة وتفضيل
  if (base.endsWith('e')) {
    add('${base}r', InflectionKind.comparative);
    add('${base}st', InflectionKind.superlative);
  } else if (_endsConsonantY(base)) {
    add('${base.substring(0, base.length - 1)}ier', InflectionKind.comparative);
    add('${base.substring(0, base.length - 1)}iest',
        InflectionKind.superlative);
  } else if (_shouldDoubleFinal(base)) {
    add('$base${base[base.length - 1]}er', InflectionKind.comparative);
    add('$base${base[base.length - 1]}est', InflectionKind.superlative);
  }
  add('${base}er', InflectionKind.comparative);
  add('${base}est', InflectionKind.superlative);

  // حال
  if (_endsConsonantY(base)) {
    add('${base.substring(0, base.length - 1)}ily', InflectionKind.adverb);
  }
  add('${base}ly', InflectionKind.adverb);

  return forms;
}

/// تطبيق نفس نوع التصريف على كلمة مشتتة (eyes -> books مش book)،
/// عشان الاختيارات تبقى متسقة نحويًا. لو النوع غير معروف/أساسي
/// بترجع الكلمة كما هي.
String inflectLike(String word, InflectionKind kind) {
  final base = word.toLowerCase().trim();
  if (base.isEmpty ||
      kind == InflectionKind.base ||
      kind == InflectionKind.unknown) {
    return word;
  }
  final forms = inflectedForms(base);
  for (final entry in forms.entries) {
    if (entry.value == kind) return entry.key;
  }
  return word;
}

/// إخفاء الـ token الكامل للكلمة الهدف (أو صيغتها المصرفة) من
/// جملة المثال. بيرجع null لو الجملة مفيهاش الكلمة كـ token كامل
/// أو صيغة منتظمة منها — ومبيخفيش substring أبدًا، فمش هيطلع
/// شكل زي ______s.
SentenceBlank? sentenceBlankFor(WordEntry entry) {
  final forms = inflectedForms(entry.word);
  final tokenPattern = RegExp(r"[A-Za-z]+(?:'[A-Za-z]+)?");
  for (final match in tokenPattern.allMatches(entry.exampleEn)) {
    final token = match.group(0)!;
    var lower = token.toLowerCase();
    // ملكية: teacher's -> بنخفي الـ token كله ونقبل teacher كمان.
    if (lower.endsWith("'s")) {
      lower = lower.substring(0, lower.length - 2);
    }
    final kind = forms[lower];
    if (kind == null) continue;
    final blanked =
        entry.exampleEn.replaceRange(match.start, match.end, '______');
    return SentenceBlank(blanked: blanked, answerForm: token, kind: kind);
  }
  return null;
}

/// اختيارات لعبة الجملة: الصيغة الصحيحة المعروضة في الجملة +
/// مشتتات فريدة مصروفة بنفس النوع عند الإمكان.
List<String> buildSentenceOptions(
  WordEntry target,
  SentenceBlank blank,
  Iterable<WordEntry> pool, {
  int count = 4,
  Random? random,
  Iterable<WordEntry> fallbackPool = const [],
}) {
  final rnd = random ?? Random();
  final distractors = pickDistractorEntries(
    target,
    pool,
    count: count - 1,
    random: rnd,
    fallbackPool: fallbackPool,
  );
  final options = <String>[blank.answerForm];
  final used = <String>{
    normalizeOptionText(blank.answerForm),
    normalizeOptionText(target.word),
  };
  for (final distractor in distractors) {
    final form = inflectLike(distractor.word, blank.kind);
    final key = normalizeOptionText(form);
    if (key.isEmpty || used.contains(key)) continue;
    // المشتت مينفعش يكون صيغة مقبولة للهدف بأي شكل.
    if (blank.isAccepted(form, target.word)) continue;
    options.add(form);
    used.add(key);
  }
  return options..shuffle(rnd);
}

// ---------------------------------------------------------------------------
// Scramble
// ---------------------------------------------------------------------------

/// ترتيب فهارس حروف مخلوط بحيث النص الظاهر مختلف فعلًا عن الكلمة
/// (حتى مع حروف مكررة: "letter" مينفعش يظهر "letter" بتبديل حرفين
/// متطابقين). لو كل الحروف متطابقة مفيش ترتيب مختلف أصلًا.
List<int> scrambleOrder(String word, {Random? random}) {
  final rnd = random ?? Random();
  final order = List<int>.generate(word.length, (i) => i);
  if (word.length < 2) return order;
  String visible(List<int> o) => o.map((i) => word[i]).join().toLowerCase();
  final target = word.toLowerCase();
  if (visible(order).split('').toSet().length == 1) return order;
  for (var attempt = 0; attempt < 50; attempt++) {
    order.shuffle(rnd);
    if (visible(order) != target) return List<int>.of(order);
  }
  // fallback حتمي: بدّل أول موضعين بحرفين مختلفين.
  final fallback = List<int>.generate(word.length, (i) => i);
  for (var i = 0; i < word.length; i++) {
    for (var j = i + 1; j < word.length; j++) {
      if (word[i].toLowerCase() != word[j].toLowerCase()) {
        fallback[i] = j;
        fallback[j] = i;
        return fallback;
      }
    }
  }
  return fallback;
}

// ---------------------------------------------------------------------------
// مكافآت عادلة ومتسقة
// ---------------------------------------------------------------------------

class GameReward {
  final int score;
  final int xp;
  final int points;
  const GameReward(
      {required this.score, required this.xp, required this.points});
}

/// Scramble: إعادة المحاولة مسموحة لكن المكافأة بتقل بهدوء —
/// أول مرة كاملة، وبعدها 7 ثم 5 ثم حد أدنى 3 (مش صفر، عشان
/// التعلم نفسه له قيمة ومش عايزين إحباط).
GameReward scrambleReward(int wrongAttempts) {
  if (wrongAttempts <= 0) return const GameReward(score: 10, xp: 10, points: 5);
  if (wrongAttempts == 1) return const GameReward(score: 7, xp: 7, points: 3);
  if (wrongAttempts == 2) return const GameReward(score: 5, xp: 5, points: 2);
  return const GameReward(score: 3, xp: 3, points: 1);
}

/// True/False: احتمال التخمين 50%، فالمكافأة صغيرة (2 XP) والكلمة
/// لا تُعلَّم كمتعلمة من إجابة واحدة — النتيجة المعروضة تفضل 10
/// عشان أفضل النتائج القديمة تفضل قابلة للمقارنة.
GameReward trueFalseReward() => const GameReward(score: 10, xp: 2, points: 1);

/// Hangman: نتيجة جلسة ذات معنى — فوز بأخطاء أقل = نتيجة أعلى.
/// المقياس 100+ عشان يستبدل طبيعيًا القيمة القديمة اللي كانت
/// عدّاد فوز تراكمي (عادة أقل بكتير من 100) من غير تراكم جديد.
int hangmanSessionScore({
  required bool won,
  required int mistakes,
  required int maxMistakes,
  required int wordLength,
}) {
  if (!won) return 0;
  final safeMistakes = mistakes.clamp(0, maxMistakes);
  return 100 + (maxMistakes - safeMistakes) * 10 + wordLength.clamp(0, 15);
}

/// Hangman XP: بيقل مع الأخطاء بحد أدنى محترم.
GameReward hangmanReward(int mistakes) {
  final xp = (15 - mistakes.clamp(0, 6)).clamp(8, 15);
  return GameReward(score: 0, xp: xp, points: (xp / 2).ceil());
}

/// Guess: الكتابة الحرة أصعب من الاختيار من 4، فمكافأتها أكبر.
GameReward guessReward({required bool typed}) => typed
    ? const GameReward(score: 10, xp: 10, points: 5)
    : const GameReward(score: 10, xp: 6, points: 3);

// ---------------------------------------------------------------------------
// حماية من الضغط المكرر / الانتقالات السريعة
// ---------------------------------------------------------------------------

/// حارس بسيط: أول استدعاء يعدي، وأي استدعاء تاني خلال فترة
/// التهدئة يترفض. بيمنع double-tap على "التالي" من تخطي جولة،
/// وdouble submit من تكرار XP. [now] قابلة للحقن للاختبار.
class ActionGuard {
  DateTime? _lastAccepted;

  bool tryAcquire({
    Duration cooldown = const Duration(milliseconds: 400),
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final last = _lastAccepted;
    if (last != null && current.difference(last) < cooldown) return false;
    _lastAccepted = current;
    return true;
  }

  void reset() => _lastAccepted = null;
}

/// حد جلسة مراجعة واحدة: أول [limit] كلمة مستحقة بس، والباقي
/// يفضل مستحقًا لمراجعة تانية بدل جلسة مرهقة بلا نهاية.
List<String> reviewSessionWords(List<String> due, {int limit = 20}) {
  if (due.length <= limit) return List<String>.of(due);
  return due.take(limit).toList();
}
