/// سؤال في اختبار تحديد المستوى.
class PlacementQuestion {
  final String level; // مستوى السؤال A1..C1
  final String question; // نص السؤال بالإنجليزية
  final String? questionHintAr; // توضيح عربي اختياري
  final List<String> options;
  final int correctIndex;

  const PlacementQuestion({
    required this.level,
    required this.question,
    this.questionHintAr,
    required this.options,
    required this.correctIndex,
  });
}

/// ١٨ سؤال مرتبين من الأسهل للأصعب، مفردات وقواعد.
const List<PlacementQuestion> placementQuestions = [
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
];

/// بيحسب مستوى CEFR من إجابات الاختبار.
///
/// المنطق: بنعدّ الإجابات الصح لكل مستوى. المستخدم "بيعدّي" المستوى
/// لو جاوب صح على أغلب أسئلته، ومستواه هو أعلى مستوى عدّاه بالتسلسل.
String scorePlacementTest(List<bool> results) {
  const levels = ['A1', 'A2', 'B1', 'B2', 'C1'];
  final correctPerLevel = <String, int>{};
  final totalPerLevel = <String, int>{};
  for (var i = 0; i < placementQuestions.length; i++) {
    final lvl = placementQuestions[i].level;
    totalPerLevel[lvl] = (totalPerLevel[lvl] ?? 0) + 1;
    if (i < results.length && results[i]) {
      correctPerLevel[lvl] = (correctPerLevel[lvl] ?? 0) + 1;
    }
  }

  String achieved = 'A1';
  for (final lvl in levels) {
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
