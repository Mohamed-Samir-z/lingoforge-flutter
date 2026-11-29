/// كلمة من بنك الكلمات المدمج في التطبيق.
///
/// البنك ده هو أساس ضبط المستوى: كل كلمة موسومة بمستوى CEFR
/// (A1..C1) وعليها معنى عربي وجملة مثال وتلميحات للعبة التخمين،
/// فالتجربة الأساسية شغالة من غير إنترنت خالص.
class WordEntry {
  final String word;
  final String level; // A1 | A2 | B1 | B2 | C1
  final String partOfSpeech; // noun | verb | adjective | adverb ...
  final String definitionEn; // شرح إنجليزي بسيط
  final String meaningAr; // المعنى بالعربي
  final String exampleEn; // جملة مثال بالإنجليزية
  final String category; // thing | place | person | job | animal | food | nature | action | feeling | object ...
  final List<String> clues; // تلميحات لعبة "خمّن الكلمة" — من غير ما تقول الكلمة نفسها

  const WordEntry({
    required this.word,
    required this.level,
    required this.partOfSpeech,
    required this.definitionEn,
    required this.meaningAr,
    required this.exampleEn,
    required this.category,
    required this.clues,
  });

  /// اسم التصنيف حسب لغة الواجهة، لعرضه كتلميح في الألعاب.
  String categoryLabel(bool arabicUi) => arabicUi ? categoryAr : categoryEn;

  String get categoryEn {
    switch (category) {
      case 'person':
        return 'a person';
      case 'place':
        return 'a place';
      case 'job':
        return 'a job';
      case 'animal':
        return 'an animal';
      case 'food':
        return 'food or drink';
      case 'nature':
        return 'something in nature';
      case 'feeling':
        return 'a feeling';
      case 'action':
        return 'an action';
      case 'body':
        return 'a body part';
      case 'time':
        return 'something about time';
      case 'money':
        return 'something about money';
      case 'idea':
        return 'an idea / abstract thing';
      case 'quality':
        return 'a quality (adjective)';
      default:
        return 'a thing';
    }
  }

  /// اسم التصنيف بالعربي لعرضه كتلميح في لعبة التخمين.
  String get categoryAr {
    switch (category) {
      case 'person':
        return 'شخص';
      case 'place':
        return 'مكان';
      case 'job':
        return 'مهنة';
      case 'animal':
        return 'حيوان';
      case 'food':
        return 'أكل أو شرب';
      case 'nature':
        return 'حاجة من الطبيعة';
      case 'feeling':
        return 'إحساس أو شعور';
      case 'action':
        return 'فعل / حركة';
      case 'body':
        return 'جزء من الجسم';
      case 'time':
        return 'حاجة ليها علاقة بالوقت';
      case 'money':
        return 'حاجة ليها علاقة بالفلوس';
      case 'idea':
        return 'فكرة أو معنى مجرد';
      case 'quality':
        return 'صفة';
      default:
        return 'شيء';
    }
  }
}
