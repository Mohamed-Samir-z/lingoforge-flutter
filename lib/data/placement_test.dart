import 'dart:math';

import '../models/word_entry.dart';
import 'word_bank.dart';

/// نتيجة إجابة سؤال واحد في اختبار تحديد المستوى.
/// [unknown] يعني المستخدم اختار «مش عارف»: مبياخدش نقاط،
/// وبيتحسب في مقام المستوى زي الإجابة الغلط بالظبط من غير
/// أي عقوبة إضافية — فايدته إنه بيمنع التخمين العشوائي من
/// رفع التقدير، وبيعرفنا إن الكلمة/القاعدة دي مش معروفة فعلًا.
enum PlacementAnswer { correct, wrong, unknown }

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

  /// المعنى العربي للكلمة الهدف (مبيتعرضش فوق سؤال الكتابة؛
  /// بيظهر بس في مراجعة ما بعد الاختبار).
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

/// بنك أسئلة الاختيار من متعدد لاختبار تحديد المستوى: ٢٠٠ سؤال
/// مفردات وقواعد (A1: 39، A2: 39، B1: 42، B2: 39، C1: 41).
/// كل محاولة بتسحب منها عشوائيًا وبتكمل بأسئلة كتابة واستماع
/// من بنك الكلمات لحد ٢٤ سؤال (انظر [buildPlacementTest]).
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
  // ===== أسئلة v1.3 =====
  PlacementQuestion(
    level: 'A1',
    question: 'My father ___ in a bank.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['works', 'work', 'working', 'worked'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'A1',
    question: '___ you from Alexandria?',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['Is', 'Are', 'Am', 'Be'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'He ___ a new car.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['haves', 'having', 'has', 'have'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'What is the meaning of "easy"?',
    questionHintAr: 'اختار معنى الكلمة',
    options: ['difficult', 'expensive', 'heavy', 'not difficult'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'They ___ football on Fridays.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['play', 'plays', 'playing', 'played'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'There ___ a book on the desk.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['are', 'is', 'were', 'be'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A1',
    question: '___ is that man? — He is my uncle.',
    questionHintAr: 'اختار كلمة السؤال الصح',
    options: ['Where', 'When', 'Who', 'What'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'She ___ to music every night.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['listen', 'listening', 'listened', 'listens'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'We ___ hungry. Let\'s eat.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['are', 'is', 'am', 'be'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'Cats ___ milk.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['likes', 'like', 'liking', 'liked'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'We ___ a great film last night.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['watch', 'watches', 'watched', 'watching'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'This road is ___ than the old one.',
    questionHintAr: 'اختار صيغة المقارنة الصح',
    options: ['wide', 'widest', 'more wide', 'wider'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'I think it ___ rain this evening.',
    questionHintAr: 'اختار التعبير الصح عن المستقبل',
    options: ['is going to', 'goes to', 'went to', 'go to'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'He didn\'t ___ to the party.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['came', 'come', 'comes', 'coming'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'Mount Everest is the ___ mountain in the world.',
    questionHintAr: 'اختار صيغة التفضيل الصح',
    options: ['high', 'higher', 'highest', 'more high'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'She was born ___ 2010.',
    questionHintAr: 'اختار حرف الجر الصح',
    options: ['at', 'on', 'by', 'in'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'How ___ sugar do you want?',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['much', 'many', 'few', 'some'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'They ___ while I was cooking.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['arrives', 'arrived', 'arrive', 'arriving'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'Students ___ wear a uniform at this school.',
    questionHintAr: 'اختار التعبير الصح',
    options: ['has to', 'doesn\'t have to', 'have to', 'mustn\'t'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'What is the meaning of "cheap"?',
    questionHintAr: 'اختار معنى الكلمة',
    options: ['expensive', 'heavy', 'difficult', 'not expensive'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'I have never ___ sushi before.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['eaten', 'eat', 'ate', 'eating'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'If I ___ enough money, I would buy a car.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['have', 'had', 'will have', 'am having'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'The windows ___ every week.',
    questionHintAr: 'اختار صيغة المبني للمجهول الصح',
    options: ['clean', 'are cleaning', 'are cleaned', 'cleans'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'She asked me where I ___.',
    questionHintAr: 'اختار الشكل الصح في الكلام المنقول',
    options: ['live', 'lives', 'am living', 'lived'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'He has worked here ___ five years.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['for', 'since', 'from', 'ago'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'I\'m looking forward ___ you again.',
    questionHintAr: 'اختار التكملة الصح',
    options: ['see', 'to seeing', 'saw', 'seen'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'The man ___ car was stolen called the police.',
    questionHintAr: 'اختار الضمير الصح',
    options: ['who', 'which', 'whose', 'whom'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'You ___ smoke here. It\'s forbidden.',
    questionHintAr: 'اختار التعبير الصح',
    options: ['don\'t have to', 'needn\'t', 'shouldn\'t', 'mustn\'t'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'While I ___ home, it started to rain.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['was walking', 'walk', 'am walking', 'walks'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'He succeeded ___ passing the test.',
    questionHintAr: 'اختار حرف الجر الصح',
    options: ['on', 'in', 'at', 'for'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'What is the meaning of "achieve"?',
    questionHintAr: 'اختار معنى الكلمة',
    options: ['to fail', 'to avoid', 'to reach a goal successfully', 'to forget'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'By 2030, they ___ the new hospital.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['build', 'are building', 'will build', 'will have built'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'He said that he ___ the report the day before.',
    questionHintAr: 'اختار الشكل الصح في الكلام المنقول',
    options: ['had finished', 'finishes', 'finish', 'is finishing'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'If you ___ harder, you would have passed the exam.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['study', 'had studied', 'have studied', 'studied'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'The company is planning to ___ new staff next month.',
    questionHintAr: 'اختار الفعل المركب الصح',
    options: ['take after', 'take off', 'take on', 'take over'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'Scarcely ___ down when the doorbell rang.',
    questionHintAr: 'اختار التكملة الصح',
    options: ['I sat', 'I have sat', 'did I sat', 'had I sat'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'The thief is believed ___ the country.',
    questionHintAr: 'اختار التكملة الصح',
    options: ['to have left', 'leave', 'left', 'leaving'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'I regret ___ you that your application was unsuccessful.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['inform', 'to inform', 'informing', 'informed'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'It ___ all day; the streets are wet.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['rains', 'rained', 'has been raining', 'rain'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'The manager demanded that the report ___ immediately.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['is finished', 'was finished', 'finishes', 'be finished'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'What is the meaning of "postpone"?',
    questionHintAr: 'اختار معنى الكلمة',
    options: ['to delay until later', 'to cancel forever', 'to hurry up', 'to repeat'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'We need to ___ a decision before Friday.',
    questionHintAr: 'اختار الفعل الصح',
    options: ['do', 'make', 'get', 'put'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'The minister\'s remarks were widely ___ as a sign of weakness.',
    questionHintAr: 'اختار الكلمة الأدق في السياق',
    options: ['watched', 'looked', 'construed', 'glanced'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'Only after the meeting ___ allowed to leave.',
    questionHintAr: 'اختار التكملة الصح',
    options: ['we are', 'we have', 'we did', 'were we'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'His theory, ___ controversial at first, is now widely accepted.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['though', 'despite', 'in spite', 'however'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'The two companies decided to ___ forces to develop the new product.',
    questionHintAr: 'اختار التعبير الاصطلاحي الصح',
    options: ['connect', 'join', 'attach', 'tie'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'She has a remarkable ability to ___ complex ideas in simple terms.',
    questionHintAr: 'اختار الكلمة الأدق في السياق',
    options: ['say', 'tell', 'articulate', 'speak'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'Were it not for your help, we ___ in serious trouble.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['will be', 'are', 'shall be', 'would be'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'The report\'s findings are ___ odds with the official statistics.',
    questionHintAr: 'اختار حرف الجر الصح',
    options: ['at', 'in', 'on', 'by'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'He spoke with such ___ that everyone was persuaded.',
    questionHintAr: 'اختار الشكل الصح للكلمة',
    options: ['eloquently', 'eloquence', 'eloquent', 'eloquency'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'What is the meaning of "candid"?',
    questionHintAr: 'اختار معنى الكلمة',
    options: ['secretive', 'dishonest', 'frank and honest', 'shy'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'The committee\'s proposal was rejected ___ the grounds that it was too costly.',
    questionHintAr: 'اختار حرف الجر الصح',
    options: ['in', 'at', 'by', 'on'],
    correctIndex: 3,
  ),
  // ===== أسئلة v1.3 (الجولة الثالثة) =====
  // ===== أسئلة v1.3 (الجولة الثالثة) =====
  PlacementQuestion(
    level: 'A1',
    question: '___ is your name? — My name is Omar.',
    questionHintAr: 'اختار كلمة السؤال الصح',
    options: ['What', 'Who', 'Where', 'When'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'She is my sister. ___ name is Salma.',
    questionHintAr: 'اختار الضمير الصح',
    options: ['His', 'Her', 'Hers', 'She'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'The ___ are playing in the garden.',
    questionHintAr: 'اختار صيغة الجمع الصح',
    options: ['child', 'childs', 'children', 'childes'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'He ___ speak French very well.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['cans', 'is can', 'do can', 'can'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'The shop opens ___ 9 o\'clock.',
    questionHintAr: 'اختار حرف الجر الصح',
    options: ['in', 'on', 'at', 'to'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'My birthday is ___ June.',
    questionHintAr: 'اختار حرف الجر الصح',
    options: ['on', 'at', 'of', 'in'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'The picture is ___ the wall.',
    questionHintAr: 'اختار حرف الجر الصح',
    options: ['on', 'in', 'at', 'under'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'He ___ to school by bus every day.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['go', 'goes', 'going', 'gone'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'Do you ___ any brothers or sisters?',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['has', 'having', 'have', 'haves'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'A1',
    question: '___ they happy with the results?',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['Is', 'Do', 'Does', 'Are'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'What is the meaning of "window"?',
    questionHintAr: 'اختار معنى الكلمة',
    options: ['باب', 'شباك', 'سقف', 'حيطة'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'I am thirsty. I want some ___.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['water', 'bread', 'rice', 'cake'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'My mother ___ a nurse.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['are', 'is', 'am', 'be'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A1',
    question: '___ old is your brother?',
    questionHintAr: 'اختار كلمة السؤال الصح',
    options: ['What', 'Who', 'How', 'Where'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'That car is ___.',
    questionHintAr: 'اختار الضمير الصح',
    options: ['their', 'they', 'them', 'theirs'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'Can you ___ me, please?',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['help', 'helps', 'helping', 'helped'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'The dog is sleeping ___ the chair.',
    questionHintAr: 'اختار حرف الجر الصح',
    options: ['in', 'at', 'under', 'between'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'A1',
    question: 'It ___ a lot here in winter.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['rain', 'rains', 'raining', 'rainning'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'She ___ a nice song at the party last night.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['sing', 'sings', 'sang', 'sung'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'He ___ his arm while he was skiing.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['broke', 'break', 'breaks', 'broken'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'She ___ three emails yesterday.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['written', 'writes', 'write', 'wrote'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'They ___ a new house last year.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['buys', 'bought', 'buy', 'buying'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'Our teacher ___ us a new song last week.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['teaches', 'teach', 'taught', 'teaching'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'We ___ the museum two days ago.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['visited', 'visit', 'visiting', 'visits'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'A plane is ___ than a train.',
    questionHintAr: 'اختار صيغة المقارنة الصح',
    options: ['fast', 'fastest', 'more fast', 'faster'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'The weather today is ___ than yesterday.',
    questionHintAr: 'اختار صيغة المقارنة الصح',
    options: ['warm', 'warmer', 'warmest', 'more warm'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'The Nile is ___ than the Thames.',
    questionHintAr: 'اختار صيغة المقارنة الصح',
    options: ['longest', 'long', 'more long', 'longer'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'This hotel is ___ better than the other one.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['very', 'more', 'much', 'many'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'I don\'t have ___ money with me.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['some', 'any', 'a', 'an'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'Would you like ___ tea?',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['an', 'any', 'some', 'a'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'Do you have ___ questions?',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['a', 'some', 'an', 'any'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'Look at those clouds! It ___ rain.',
    questionHintAr: 'اختار صيغة المستقبل الصح',
    options: ['is going to', 'go yesterday', 'goes', 'going'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'Don\'t worry. I ___ help you with your bags.',
    questionHintAr: 'اختار صيغة المستقبل الصح',
    options: ['helps', 'helped', 'will', 'is help'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'He arrived ___ the airport at midnight.',
    questionHintAr: 'اختار حرف الجر الصح',
    options: ['in', 'at', 'on', 'by'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'She travelled to Aswan ___ train.',
    questionHintAr: 'اختار حرف الجر الصح',
    options: ['on', 'in', 'with', 'by'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'A2',
    question: 'What is the meaning of "quickly"?',
    questionHintAr: 'اختار معنى الكلمة',
    options: ['ببطء', 'بهدوء', 'بسرعة', 'بصوت عالٍ'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'I ___ him since we were at school.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['knew', 'have known', 'know', 'knows'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'She ___ to Paris last spring.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['has gone', 'has been', 'went', 'goes'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'If I ___ rich, I would travel the world.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['were', 'will be', 'am', 'be'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'If you ___ hard, you will pass the exam.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['will study', 'would study', 'study', 'studied'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'The bridge ___ in 1990.',
    questionHintAr: 'اختار صيغة المبني للمجهول الصح',
    options: ['was built', 'builds', 'built', 'building'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'I enjoy ___ in the sea.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['swim', 'swimming', 'to swim', 'swims'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'She decided ___ a new car.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['buying', 'to buy', 'buy', 'bought'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'He ___ just finished his homework.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['have', 'is', 'has', 'does'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'Rice ___ in Egypt.',
    questionHintAr: 'اختار صيغة المبني للمجهول الصح',
    options: ['grows', 'growing', 'grow', 'is grown'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'I ___ my homework an hour ago.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['finished', 'have finished', 'finishes', 'finish'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'Unless it rains, we ___ to the beach tomorrow.',
    questionHintAr: 'اختار التكملة الصح',
    options: ['go yesterday', 'will go', 'went', 'going'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'The thief ___ by the police last night.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['arrested', 'arrests', 'was arrested', 'is arresting'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'He enjoys ___ football with his friends.',
    questionHintAr: 'اختار التكملة الصح',
    options: ['to play', 'play', 'plays', 'playing'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'Have you finished your homework ___?',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['yet', 'ago', 'yesterday', 'last night'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'You ___ bring your passport; your ID card is enough.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['must', 'have to', 'don\'t have to', 'mustn\'t'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'The book ___ I borrowed from the library is very interesting.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['who', 'whose', 'where', 'that'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'Ahmed ___ his leg, so he can\'t play football today.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['breaks', 'has broken', 'breaking', 'breaked'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'B1',
    question: 'This exercise is ___ than the last one.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['more easy', 'easiest', 'most easy', 'easier'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'At 9 PM tonight, I ___ my favourite programme.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['watch', 'will be watching', 'watched', 'watches'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'She told me that she ___ busy the day before.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['is', 'will be', 'had been', 'be'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'If we ___ the earlier train, we wouldn\'t have missed the meeting.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['catch', 'caught', 'would catch', 'had caught'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'She ___ a brilliant idea during the brainstorming session.',
    questionHintAr: 'اختار التكملة الصح',
    options: ['came up with', 'came down with', 'came out with', 'came across with'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'The company plans to ___ advantage of the new tax rules.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['make', 'take', 'do', 'get'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'How long ___ learning English?',
    questionHintAr: 'اختار التكملة الصح',
    options: ['have you been', 'you have been', 'have you be', 'did you been'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'I need to ___ my car repaired before the trip.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['make', 'let', 'do', 'have'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'Never ___ such a beautiful sunset before.',
    questionHintAr: 'اختار التكملة الصح',
    options: ['I have seen', 'have I seen', 'did I saw', 'I see'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'If I had saved more money, I ___ a house now.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['buy', 'would bought', 'could buy', 'will buy'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'He stopped ___ coffee because the doctor advised him to quit.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['to drink', 'drink', 'drinks', 'drinking'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'The instructions were so ___ that everyone made mistakes.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['ambiguous', 'precise', 'clear', 'obvious'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'Please ___ attention to the safety instructions.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['give', 'make', 'do', 'pay'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'The teacher asked us ___ we had finished our essays.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['that', 'whether', 'which', 'what'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'If only I ___ her advice at the time.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['take', 'takes', 'will take', 'had taken'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'Sales have ___ since the new manager took over.',
    questionHintAr: 'اختار التكملة الصح',
    options: ['picked up', 'picked on', 'picked at', 'picked out'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'When I got home, my family ___ dinner already.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['finishes', 'finish', 'had finished', 'will finish'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'The new policy will come ___ effect next January.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['in', 'into', 'under', 'to'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'B2',
    question: 'What is the meaning of "essential"?',
    questionHintAr: 'اختار معنى الكلمة',
    options: ['very old', 'not needed', 'very important', 'very expensive'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'Not until the bell rang ___ the classroom.',
    questionHintAr: 'اختار التكملة الصح',
    options: ['the students left', 'did the students leave', 'the students leave', 'students did leave'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'Under no circumstances ___ your password with anyone.',
    questionHintAr: 'اختار التكملة الصح',
    options: ['you should share', 'should share you', 'should you share', 'you share'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'It is essential that every applicant ___ the form in full.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['complete', 'completes', 'completed', 'completing'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'The scientist\'s theory was initially met with ___, but it later gained acceptance.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['enthusiasm', 'praise', 'support', 'scepticism'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'The new evidence casts ___ on the original theory.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['doubt', 'doubts', 'a doubt', 'the doubts'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'C1',
    question: '___ the report carefully, she noticed several errors.',
    questionHintAr: 'اختار التكملة الصح',
    options: ['Read', 'Having read', 'Has read', 'Is reading'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'Had it not been for the rain, the ceremony ___ outdoors.',
    questionHintAr: 'اختار الشكل الصح للفعل',
    options: ['will be held', 'is held', 'would have been held', 'holds'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'It was the manager ___ made the final decision.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['which', 'whom', 'whose', 'who'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'She gave a ___ account of the accident, describing every detail.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['comprehensive', 'vague', 'brief', 'short'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'The two sides finally reached a ___ after months of negotiation.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['compromising', 'compromise', 'compromised', 'compromises'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'Little ___ that his decision would change everything.',
    questionHintAr: 'اختار التكملة الصح',
    options: ['he knew', 'he knows', 'did he know', 'does he knew'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'C1',
    question: '___ you need any further information, do not hesitate to contact us.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['Would', 'Should', 'Did', 'Will'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'What is the meaning of "subtle"?',
    questionHintAr: 'اختار معنى الكلمة',
    options: ['very loud', 'very simple', 'very strong', 'not obvious or direct'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'The verdict was ___ unanimous; every juror agreed.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['virtual', 'virtually', 'virtue', 'virtuous'],
    correctIndex: 1,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'So tired ___ that she fell asleep on the train.',
    questionHintAr: 'اختار التكملة الصح',
    options: ['she was', 'is she', 'was she', 'she is'],
    correctIndex: 2,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'The novel provides a fascinating ___ into life in the 19th century.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['inside', 'sight', 'insightful', 'insight'],
    correctIndex: 3,
  ),
  PlacementQuestion(
    level: 'C1',
    question: 'His argument was undermined by a number of ___ in the data.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['inconsistencies', 'consistency', 'consistent', 'consistently'],
    correctIndex: 0,
  ),
  PlacementQuestion(
    level: 'C1',
    question: '___ the evidence suggests otherwise, the defendant maintains his innocence.',
    questionHintAr: 'اختار الكلمة الصح',
    options: ['Despite', 'In spite', 'Although', 'However'],
    correctIndex: 2,
  ),
];

/// مرجع ثابت: أول أسئلة اختيار من متعدد من كل مستوى في البنك
/// بنفس حصص المحاولة (٤/٤/٥/٥/٦ = ٢٤ سؤال) من غير خلط —
/// بيُستخدم كمرجع ثابت للاختبارات، مش كمحاولة حقيقية.
final List<PlacementQuestion> placementQuestions = [
  for (final level in placementLevels)
    ...placementQuestionBank
        .where((q) => q.level == level)
        .take(placementCountPerLevel[level]!),
];

/// المستويات اللي بييجي فيها سؤال استماع في كل محاولة.
const Set<String> _listenLevels = {'A1', 'B1', 'C1'};

/// سؤال كتابة (إنتاج) من كلمة في بنك الكلمات: بنعرض الشرح
/// الإنجليزي بس (من غير المعنى العربي فوق السؤال)، والمستخدم
/// بيكتب الكلمة بنفسه.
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

/// درجة قرب مشتت استماع من الكلمة الهدف: بنفضّل نفس نوع
/// الكلمة (POS) ونفس التصنيف، وقرب صوتي بسيط (نفس أول/آخر
/// حرف، بادئة مشتركة، طول قريب، مسافة تحرير صغيرة) عشان
/// السؤال يقيس السمع فعلًا مش استبعاد الاختيارات البعيدة.
/// الدرجة الأعلى = مشتت أنسب. مكشوفة للاختبارات.
int listenDistractorScore(WordEntry target, WordEntry candidate) {
  var score = 0;
  if (candidate.partOfSpeech == target.partOfSpeech) score += 100;
  if (candidate.category == target.category) score += 20;
  final a = target.word.toLowerCase();
  final b = candidate.word.toLowerCase();
  if (a.isNotEmpty && b.isNotEmpty && a[0] == b[0]) score += 30;
  if (a.isNotEmpty && b.isNotEmpty && a[a.length - 1] == b[b.length - 1]) {
    score += 10;
  }
  var prefix = 0;
  while (prefix < a.length && prefix < b.length && a[prefix] == b[prefix]) {
    prefix++;
  }
  score += prefix * 8;
  score -= (a.length - b.length).abs() * 5;
  if (_editDistance(a, b) <= 2) score += 25;
  return score;
}

/// مسافة تحرير (Levenshtein) بسيطة لكلمات قصيرة.
int _editDistance(String a, String b) {
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      cur[j] = [cur[j - 1] + 1, prev[j] + 1, prev[j - 1] + cost]
          .reduce((x, y) => x < y ? x : y);
    }
    prev = cur;
  }
  return prev[b.length];
}

/// سؤال استماع من كلمة في بنك الكلمات: الكلمة بتتنطق، والاختيارات
/// هي الكلمة نفسها + ٣ مشتتات من نفس المستوى مفضّلة بنفس نوع
/// الكلمة والقرب الصوتي (انظر [listenDistractorScore])، مخلوطين.
/// بنستبعد أي كلمة بنفس المعنى العربي عشان ميبقاش في إجابتين
/// صح دلاليًا. هامش عشوائي صغير بيمنع نفس المشتتات كل مرة.
PlacementQuestion listenQuestion(
    WordEntry entry, List<WordEntry> levelPool, Random rng) {
  final scored = <(int, WordEntry)>[
    for (final e in levelPool)
      if (e.word != entry.word && e.meaningAr != entry.meaningAr)
        (listenDistractorScore(entry, e) + rng.nextInt(10), e),
  ]..sort((x, y) => y.$1.compareTo(x.$1));
  return PlacementQuestion(
    level: entry.level,
    type: PlacementQuestionType.listen,
    question: '',
    options: [entry.word, ...scored.take(3).map((e) => e.$2.word)],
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

/// بيحسب التقدير الداخلي للمستوى من إجابات محاولة معيّنة.
/// النتيجة تقدير داخل التطبيق لضبط المحتوى، مش شهادة CEFR.
///
/// المنطق: بنعدّ الإجابات الصح لكل مستوى. المستخدم "بيعدّي" المستوى
/// لو جاوب صح على أغلب أسئلته (٦٠٪+)، ومستواه هو أعلى مستوى عدّاه بالتسلسل.
/// إجابة «مش عارف» ([PlacementAnswer.unknown]) مبتاخدش نقاط
/// وبتتحسب في المقام زي الغلط بالظبط — من غير عقوبة إضافية.
String scorePlacementAnswers(
    List<PlacementQuestion> questions, List<PlacementAnswer> answers) {
  final correctPerLevel = <String, int>{};
  final totalPerLevel = <String, int>{};
  for (var i = 0; i < questions.length; i++) {
    final lvl = questions[i].level;
    totalPerLevel[lvl] = (totalPerLevel[lvl] ?? 0) + 1;
    if (i < answers.length && answers[i] == PlacementAnswer.correct) {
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

/// نفس حساب [scorePlacementAnswers] من نتائج صح/غلط بس
/// (توافق مع الاستدعاءات والاختبارات القديمة).
String scorePlacementAttempt(
    List<PlacementQuestion> questions, List<bool> results) {
  return scorePlacementAnswers(questions, [
    for (final r in results)
      r ? PlacementAnswer.correct : PlacementAnswer.wrong,
  ]);
}

/// بيحسب المستوى من إجابات المحاولة المرجعية الثابتة.
String scorePlacementTest(List<bool> results) {
  return scorePlacementAttempt(placementQuestions, results);
}
