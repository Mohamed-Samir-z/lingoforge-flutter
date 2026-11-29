import 'dart:math';

import '../models/word_entry.dart';
import 'word_bank.dart';

/// نوع سؤال اختبار تحديد المستوى.
enum PlacementQuestionType {
  choice, // اختيار من متعدد (النوع الأصلي)
  typeWord, // إنتاج: المستخدم بيكتب الكلمة الإنجليزية بنفسه
  listen, // استماع: بيسمع كلمة وبيختارها من الاختيارات
}

/// سؤال في اختبار تحديد المستوى.
class PlacementQuestion {
  final String level; // مستوى السؤال A1..C1
  final PlacementQuestionType type;
  final String question; // نص السؤال بالإنجليزية (فاضي في أسئلة الاستماع)
  final String? questionHintAr; // توضيح عربي اختياري
  final List<String> options;
  final int correctIndex;

  /// الكلمة الهدف في أسئلة الكتابة والاستماع.
  final String? targetWord;

  /// المعنى العربي للكلمة الهدف (بيتعرض كتلميح في سؤال الكتابة).
  final String? meaningAr;

  /// شرح إنجليزي بسيط للكلمة الهدف (بيتعرض في سؤال الكتابة).
  final String? definitionEn;

  const PlacementQuestion({
    required this.level,
    this.type = PlacementQuestionType.choice,
    required this.question,
    this.questionHintAr,
    required this.options,
    required this.correctIndex,
    this.targetWord,
    this.meaningAr,
    this.definitionEn,
  });

  /// نسخة من السؤال باختيارات مخلوطة، مع تعديل مؤشر الإجابة الصح.
  /// أسئلة الكتابة ملهاش اختيارات فبترجع زي ما هي.
  PlacementQuestion shuffledOptions(Random random) {
    if (type == PlacementQuestionType.typeWord) return this;
    final order = List<int>.generate(options.length, (i) => i)
      ..shuffle(random);
    return PlacementQuestion(
      level: level,
      type: type,
      question: question,
      questionHintAr: questionHintAr,
      options: [for (final i in order) options[i]],
      correctIndex: order.indexOf(correctIndex),
      targetWord: targetWord,
      meaningAr: meaningAr,
      definitionEn: definitionEn,
    );
  }

  /// هل الاختيار ده هو الإجابة الصح؟ (لأسئلة الاختيار والاستماع)
  bool isCorrectOption(int index) =>
      type != PlacementQuestionType.typeWord && index == correctIndex;

  /// بيتحقق من إجابة مكتوبة في سؤال الكتابة: مقارنة من غير
  /// حساسية لحالة الحروف، وبتتجاهل المسافات من الطرفين.
  bool checkTyped(String input) =>
      type == PlacementQuestionType.typeWord &&
      targetWord != null &&
      input.trim().toLowerCase() == targetWord!.toLowerCase();
}

/// مستويات الاختبار بالترتيب من الأسهل للأصعب.
const List<String> placementLevels = ['A1', 'A2', 'B1', 'B2', 'C1'];

/// عدد أسئلة كل مستوى في المحاولة الواحدة (المجموع ٢٤ سؤال).
const Map<String, int> placementCountPerLevel = {
  'A1': 4,
  'A2': 4,
  'B1': 5,
  'B2': 5,
  'C1': 6,
};

/// بنك أسئلة اختبار تحديد المستوى: ٤٠ سؤال (٨ لكل مستوى)، مفردات وقواعد.
/// أول أسئلة كل مستوى في البنك هي "المحاولة الافتراضية" الثابتة
/// ([placementQuestions])، والباقي بيتبدل عشوائيًا بين المحاولات.
const List<PlacementQuestion> placementQuestionBank = [
  // ---------- A1 ----------
  PlacementQuestion(
    level: 'A1',
    question: 'She ___ a teacher.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['is', 'are', 'am', 'be'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'What is the meaning of "hungry"?',
    questionHintAr: 'يعني إيه بالإنجليزي؟',
    options: ['Wanting food', 'Wanting sleep', 'Feeling cold', 'Feeling happy'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'I have two ___.',
    options: ['childs', 'children', 'childes', 'child'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'They ___ from Egypt.',
    options: ['is', 'are', 'am', 'be'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'What is the meaning of "big"?',
    options: ['Very small', 'Large in size', 'Very fast', 'Very old'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'I ___ coffee every morning.',
    options: ['drink', 'drinks', 'drinking', 'drank'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'There is a cat ___ the table.',
    options: ['on', 'in', 'at', 'to'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'How ___ are you? — I am twenty.',
    options: ['old', 'many', 'much', 'long'],
    correctIndex: 0,
  ),
  // ---------- A2 ----------
  PlacementQuestion(
    level: 'A2',
    question: 'Yesterday, we ___ to the beach.',
    options: ['go', 'goes', 'went', 'gone'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'This book is ___ than that one.',
    options: ['interesting', 'more interesting', 'most interesting', 'interestinger'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'What is the meaning of "borrow"?',
    options: ['To give forever', 'To take and return later', 'To buy something', 'To break something'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'She ___ her homework before dinner yesterday.',
    options: ['finish', 'finishes', 'finished', 'finishing'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'You ___ stop when the light is red.',
    options: ['must', 'musts', 'to must', 'musting'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'What is the meaning of "journey"?',
    options: ['A long trip', 'A kind of food', 'A small house', 'A fast car'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'I have lived here ___ 2015.',
    options: ['for', 'since', 'from', 'at'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'He is ___ football player in the team.',
    options: ['good', 'better', 'the best', 'bestest'],
    correctIndex: 2,
  ),
  // ---------- B1 ----------
  PlacementQuestion(
    level: 'B1',
    question: 'I ___ my keys. I can\'t find them anywhere.',
    options: ['lose', 'am losing', 'have lost', 'loses'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'If it ___ tomorrow, we will stay at home.',
    options: ['rains', 'will rain', 'rained', 'would rain'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'What is the meaning of "salary"?',
    options: ['Money paid every month for work', 'A kind of food', 'A free day', 'A work meeting'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'The report ___ by the manager yesterday.',
    options: ['wrote', 'was written', 'writes', 'has write'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'You look tired. You ___ go to bed early.',
    options: ['should', 'shoulds', 'ought', 'musted'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'What is the meaning of "decide"?',
    options: ['To choose after thinking', 'To forget something', 'To run fast', 'To speak loudly'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'I\'m looking forward ___ you soon.',
    options: ['see', 'to see', 'to seeing', 'seeing'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'This is the man ___ helped me yesterday.',
    options: ['which', 'who', 'whose', 'where'],
    correctIndex: 1,
  ),
  // ---------- B2 ----------
  PlacementQuestion(
    level: 'B2',
    question: 'By the time we arrived, the film ___.',
    options: ['already started', 'has already started', 'had already started', 'starts'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'What is the meaning of "generous"?',
    options: ['Happy to give to others', 'Afraid of people', 'Always late', 'Very quiet'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'I wish I ___ more time to study.',
    options: ['have', 'had', 'will have', 'am having'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'Despite ___ tired, she finished the work.',
    options: ['she was', 'of being', 'being', 'was'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'What is the meaning of "reluctant"?',
    options: ['Unwilling and hesitant', 'Very excited', 'Completely sure', 'Quite rude'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'The new bridge ___ next year.',
    options: ['will build', 'will be built', 'builds', 'has build'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'She denied ___ the money.',
    options: ['to take', 'take', 'taking', 'took'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'B2',
    question: '___ the rain, the match continued.',
    options: ['Despite', 'Although', 'Because', 'Unless'],
    correctIndex: 0,
  ),
  // ---------- C1 ----------
  PlacementQuestion(
    level: 'C1',
    question: 'What is the meaning of "inevitable"?',
    options: ['Easy to avoid', 'Certain to happen', 'Very expensive', 'Hard to understand'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'Hardly ___ the door when the phone rang.',
    options: ['I had closed', 'had I closed', 'I closed', 'did I closed'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'The committee\'s decision was highly ___; people argued about it for weeks.',
    options: ['controversial', 'scarce', 'delicate', 'vivid'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'She spoke so quietly that her voice was barely ___.',
    options: ['audible', 'visible', 'legible', 'edible'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'What is the meaning of "meticulous"?',
    options: ['Very careful and precise', 'Quite careless', 'Extremely loud', 'Rather boring'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'No sooner ___ the house than it started to rain.',
    options: ['I had left', 'had I left', 'I left', 'did I leave'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'The meeting was ___ until next week.',
    options: ['put off', 'put on', 'put up', 'put in'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'His argument was so ___ that nobody could follow it.',
    options: ['convoluted', 'transparent', 'trivial', 'fragile'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'What does \'happy\' mean?',
    questionHintAr: 'فكّر في الشعور العكس للحزن',
    options: ['sad', 'glad', 'angry', 'tired'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'Which sentence is correct?',
    questionHintAr: 'ركّز على فعل الكينونة مع I',
    options: ['I is a student.', 'I are a student.', 'I am a student.', 'I be a student.'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'What is the opposite of \'hot\'?',
    questionHintAr: 'ما عكس كلمة حار؟',
    options: ['warm', 'cold', 'wet', 'dry'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'Yesterday, we ___ to the park.',
    questionHintAr: 'الكلمة Yesterday تدل على الماضي',
    options: ['go', 'went', 'gone', 'going'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'What does \'borrow\' mean?',
    questionHintAr: 'فكّر: تأخذ شيئًا ثم ترجّعه',
    options: ['to buy something', 'to break something', 'to give something forever', 'to take something and return it later'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'Which sentence is correct?',
    questionHintAr: 'انتبه لصيغة النفي مع He',
    options: ['He don\'t like coffee.', 'She doesn\'t likes tea.', 'He doesn\'t like coffee.', 'They doesn\'t like juice.'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'She is ___ than her sister.',
    questionHintAr: 'المقارنة بين شخصين تحتاج صيغة خاصة',
    options: ['tall', 'tallest', 'taller', 'more tall'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'If it rains tomorrow, we ___ at home.',
    questionHintAr: 'جملة شرطية عن المستقبل',
    options: ['stay', 'will stay', 'stayed', 'would stayed'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'What does \'generous\' mean?',
    questionHintAr: 'صفة لشخص يحب العطاء',
    options: ['careful with money', 'very tired', 'selfish', 'happy to give and share with others'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'Which sentence is correct?',
    questionHintAr: 'انتبه لاستخدام since مع سنة محددة',
    options: ['I have lived here since five years.', 'I am living here since 2019.', 'I have lived here since 2019.', 'I live here since 2019.'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'The report must be finished ___ Friday.',
    questionHintAr: 'نحتاج حرفًا يدل على الموعد النهائي',
    options: ['until', 'by', 'since', 'for'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'What does \'reluctant\' mean?',
    questionHintAr: 'شخص لا يريد فعل شيء ويتردد',
    options: ['very eager', 'unwilling and hesitant', 'completely sure', 'extremely happy'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'The new law will have a significant ___ on small businesses.',
    questionHintAr: 'كلمة ثابتة تأتي مع have و on',
    options: ['effect', 'affect', 'result', 'cause'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'Which sentence is correct?',
    questionHintAr: 'أسلوب متقدم يبدأ بـ Hardly',
    options: ['Hardly he had arrived when the phone rang.', 'Hardly had he arrived when the phone rang.', 'Hardly he arrived when the phone rang.', 'Hardly had he arrive when the phone rang.'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'C1',
    question: '___ the bad weather, the event was a complete success.',
    questionHintAr: 'نحتاج أداة ربط تدل على التباين ويأتي بعدها اسم',
    options: ['Although', 'However', 'In spite', 'Despite'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'Which sentence is the most formal?',
    questionHintAr: 'ابحث عن الأسلوب الرسمي المهذب',
    options: ['Can you send me the file?', 'Please send me the file ASAP.', 'I would be grateful if you could forward the document at your earliest convenience.', 'Send the file when you can.'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'What does \'ambiguous\' mean?',
    questionHintAr: 'كلمة تصف شيئًا غير واضح المعنى',
    options: ['very clear', 'open to more than one interpretation', 'extremely rare', 'highly emotional'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'C1',
    question: '___ had the announcement been made than shares began to fall.',
    questionHintAr: 'تركيب ثابت يقترن بـ than',
    options: ['No sooner', 'Hardly', 'Scarcely', 'Barely'],
    correctIndex: 0,
  ),
];

/// المحاولة الافتراضية الثابتة: أول أسئلة كل مستوى من البنك
/// (٣/٣/٤/٤/٤ = ١٨ سؤال) من غير خلط — بتُستخدم كمرجع ثابت.
final List<PlacementQuestion> placementQuestions = [
  for (final level in placementLevels)
    ...placementQuestionBank
        .where((q) => q.level == level)
        .take(placementCountPerLevel[level]!),
];

/// المستويات اللي بييجي فيها سؤال استماع في كل محاولة.
const Set<String> _listenLevels = {'A1', 'B1', 'C1'};

/// سؤال كتابة (إنتاج) من كلمة في بنك الكلمات: بنعرض المعنى
/// العربي والشرح الإنجليزي، والمستخدم بيكتب الكلمة بنفسه.
PlacementQuestion typeWordQuestion(WordEntry entry) {
  return PlacementQuestion(
    level: entry.level,
    type: PlacementQuestionType.typeWord,
    question: '',
    options: const [],
    correctIndex: 0,
    targetWord: entry.word,
    meaningAr: entry.meaningAr,
    definitionEn: entry.definitionEn,
  );
}

/// سؤال استماع من كلمة في بنك الكلمات: الكلمة بتتنطق، والاختيارات
/// هي الكلمة نفسها + ٣ كلمات تانية من نفس المستوى، مخلوطين.
PlacementQuestion listenQuestion(
    WordEntry entry, List<WordEntry> levelPool, Random rng) {
  final others = levelPool.where((e) => e.word != entry.word).toList()
    ..shuffle(rng);
  return PlacementQuestion(
    level: entry.level,
    type: PlacementQuestionType.listen,
    question: '',
    options: [entry.word, ...others.take(3).map((e) => e.word)],
    correctIndex: 0,
    targetWord: entry.word,
  ).shuffledOptions(rng);
}

/// بيبني محاولة اختبار جديدة من ٢٤ سؤال بأنواع مخلوطة، بنفس
/// توزيع المستويات (٤/٤/٥/٥/٦):
/// - أسئلة اختيار من متعدد بتتختار عشوائيًا من بنك الأسئلة.
/// - سؤال كتابة واحد لكل مستوى من كلمات بنك الكلمات.
/// - سؤال استماع في مستويات A1 وB1 وC1.
/// واختيارات كل سؤال بتتخلط. الأسئلة بتفضل مرتبة من الأسهل
/// للأصعب حسب المستوى، وكل سؤال بيتحسب لمستواه زي الاختيار
/// من متعدد بالظبط في حساب النتيجة.
List<PlacementQuestion> buildPlacementTest({Random? random}) {
  final rng = random ?? Random();
  final attempt = <PlacementQuestion>[];
  for (final level in placementLevels) {
    final quota = placementCountPerLevel[level]!;
    final hasListen = _listenLevels.contains(level);
    final mcqCount = quota - 1 - (hasListen ? 1 : 0);

    final pool =
        placementQuestionBank.where((q) => q.level == level).toList()
          ..shuffle(rng);
    final levelQuestions = pool
        .take(mcqCount)
        .map((q) => q.shuffledOptions(rng))
        .toList();

    // كلمات المستوى لأسئلة الكتابة والاستماع (من غير تكرار)
    final words = wordsForLevel(level)..shuffle(rng);
    var wordIndex = 0;
    WordEntry nextWord() => words[wordIndex++ % words.length];

    // سؤال الكتابة تاني سؤال في كل مستوى (بعد أول اختيار) للتنويع بدري
    levelQuestions.insert(1, typeWordQuestion(nextWord()));
    if (hasListen) {
      levelQuestions
          .add(listenQuestion(nextWord(), wordsForLevel(level), rng));
    }
    attempt.addAll(levelQuestions);
  }
  return attempt;
}

/// بيحسب مستوى CEFR من إجابات محاولة معيّنة.
///
/// المنطق: بنعدّ الإجابات الصح لكل مستوى. المستخدم "بيعدّي" المستوى
/// لو جاوب صح على أغلب أسئلته (٦٠٪+)، ومستواه هو أعلى مستوى عدّاه بالتسلسل.
String scorePlacementAttempt(
    List<PlacementQuestion> questions, List<bool> results) {
  final correctPerLevel = <String, int>{};
  final totalPerLevel = <String, int>{};
  for (var i = 0; i < questions.length; i++) {
    final lvl = questions[i].level;
    totalPerLevel[lvl] = (totalPerLevel[lvl] ?? 0) + 1;
    if (i < results.length && results[i]) {
      correctPerLevel[lvl] = (correctPerLevel[lvl] ?? 0) + 1;
    }
  }

  String achieved = 'A1';
  for (final lvl in placementLevels) {
    final total = totalPerLevel[lvl] ?? 0;
    final correct = correctPerLevel[lvl] ?? 0;
    final passed = total > 0 && correct / total >= 0.6;
    if (passed) {
      achieved = lvl;
    } else {
      break; // المستويات متسلسلة: لو وقع في مستوى، منطلعش فوقه
    }
  }
  return achieved;
}

/// بيحسب المستوى من إجابات المحاولة الافتراضية الثابتة.
String scorePlacementTest(List<bool> results) {
  return scorePlacementAttempt(placementQuestions, results);
}
