import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// لغات واجهة التطبيق. الإنجليزية هي الافتراضية أول مرة،
/// والمستخدم يقدر يبدّل للعربي من الشاشة الرئيسية.
enum AppLanguage { en, ar }

/// متحكّم لغة الواجهة: بيحمّل الاختيار المحفوظ وبيحفظ أي تغيير
/// في نفس مخزن shared_preferences بتاع تقدّم المستخدم.
class LanguageController extends ChangeNotifier {
  static const _prefsKey = 'lf_ui_language';

  AppLanguage _language = AppLanguage.en; // الافتراضي: إنجليزي
  bool _loaded = false;

  AppLanguage get language => _language;
  bool get isArabic => _language == AppLanguage.ar;
  bool get loaded => _loaded;
  AppStrings get strings => AppStrings(_language);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefsKey);
    if (saved == 'ar') {
      _language = AppLanguage.ar;
    } else {
      _language = AppLanguage.en;
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> setLanguage(AppLanguage lang) async {
    if (_language == lang) return;
    _language = lang;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, lang == AppLanguage.ar ? 'ar' : 'en');
  }

  Future<void> toggle() {
    return setLanguage(isArabic ? AppLanguage.en : AppLanguage.ar);
  }
}

/// بيوفّر [LanguageController] لأي ودجت تحتها في الشجرة.
class LanguageScope extends InheritedNotifier<LanguageController> {
  const LanguageScope({
    super.key,
    required LanguageController controller,
    required super.child,
  }) : super(notifier: controller);

  static LanguageController of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<LanguageScope>();
    assert(scope != null, 'LanguageScope not found in widget tree');
    return scope!.notifier!;
  }
}

/// كل نصوص واجهة التطبيق بالإنجليزي والعربي (مصري).
/// محتوى التعلّم نفسه (الكلمات والتعريفات والأمثلة وأسئلة الاختبار)
/// إنجليزي دائمًا ومش جزء من هنا — المعاني العربية للكلمات مساعدات
/// تعليمية وبتظهر في الحالتين.
class AppStrings {
  final AppLanguage lang;
  const AppStrings(this.lang);

  bool get _ar => lang == AppLanguage.ar;
  String _p(String en, String ar) => _ar ? ar : en;

  // ---------- عام ----------
  String get appName => 'LingoForge';
  String get languageToggleTooltip =>
      _p('Switch to Arabic', 'التبديل للإنجليزية');
  String get retry => _p('Try again', 'حاول تاني');
  String get playAgain => _p('Play again', 'العب تاني');
  String get newWord => _p('New word', 'كلمة جديدة');
  String get listen => _p('Listen', 'اسمع النطق');
  String get definition => _p('Definition', 'الشرح');
  String get arabicMeaning => _p('Arabic meaning', 'المعنى بالعربي');
  String get example => _p('Example', 'مثال');
  String get score => _p('Score', 'النتيجة');

  // ---------- الرئيسية ----------
  String get retakeTestTooltip =>
      _p('Retake the placement test', 'إعادة اختبار تحديد المستوى');
  String levelLabel(String level) =>
      _p('Your level: $level', 'مستواك: $level');
  String get xpLabel => 'XP';
  String get pointsLabel => _p('Points', 'نقاط');
  String get streakLabel => _p('Day streak', 'أيام متتالية');
  String learnedCount(int n) => _p(
      'You have learned $n words so far 💪', 'اتعلمت $n كلمة لحد دلوقتي 💪');
  String get wordOfDayTitle => _p('Word at Your Level', 'كلمة على مستواك');
  String get wordOfDaySubtitle => _p(
      'A random word that fits your level, with meaning and pronunciation',
      'كلمة عشوائية مناسبة لمستواك، بشرحها ونطقها');
  String get guessGameTitle => _p('Guess the Word', 'خمّن الكلمة');
  String get guessGameSubtitle => _p(
      'Read the description and guess the word — a game at your level',
      'اقرأ الوصف وخمّن الكلمة — لعبة على مستواك');
  String get dictionaryTitle => _p('Dictionary', 'القاموس');
  String get dictionarySubtitle => _p(
      'Look up any word: meaning, pronunciation, and examples',
      'دور على أي كلمة: معناها ونطقها وأمثلة عليها');
  String get hangmanTitle => _p('Hangman', 'لعبة الرجل المشنوق');
  String get hangmanSubtitle => _p(
      'Guess the letters before the drawing is complete',
      'خمّن حروف الكلمة قبل ما الرسمة تكمّل');

  String get themeToggleTooltip => _p('Change theme', 'تغيير المظهر');
  String get xpProgress => _p('XP progress', 'تقدّم الـ XP');

  // ---------- اختبار تحديد المستوى ----------
  String get placementTitle => _p('Placement Test', 'اختبار تحديد المستوى');
  String get cancelTestTooltip => _p('Cancel the test', 'إلغاء الاختبار');
  String get cancelTestTitle => _p('Cancel the test?', 'تلغي الاختبار؟');
  String get cancelTestBody => _p(
      'Your saved level will stay the same, and this attempt will not be saved.',
      'مستواك المحفوظ هيفضل زي ما هو، والمحاولة دي مش هتتحفظ.');
  String get cancelTestConfirm => _p('Yes, cancel', 'أيوه، إلغاء');
  String get keepAnswering => _p('Keep going', 'كمّل الاختبار');
  String get wrongFeedback =>
      _p('Not this one — keep going!', 'مش دي — كمّل، انت قدها!');
  String get typeWordInstruction => _p(
      'Type the English word that matches this meaning',
      'اكتب الكلمة الإنجليزية اللي معناها كده');
  String get listenInstruction => _p(
      'Listen, then choose the word you heard',
      'اسمع، وبعدين اختار الكلمة اللي سمعتها');
  String get welcomeTitle => _p('Welcome to LingoForge 👋', 'أهلاً بيك في LingoForge 👋');
  String get welcomeBody => _p(
      'A quick test of 18 questions (vocabulary and grammar), from easy to hard, '
      'so we can find your English level and tune the words and games exactly to it. '
      'Answer as best you can — if you are not sure, pick the closest answer.',
      'هنعمل اختبار سريع من ١٨ سؤال (مفردات وقواعد) من الأسهل للأصعب، '
      'عشان نعرف مستواك في الإنجليزي ونظبط الكلمات والألعاب على مستواك بالظبط. '
      'جاوب على قد ما تقدر، ولو مش عارف سؤال اختار الأقرب ليك.');
  String get startTest => _p('Start the test', 'ابدأ الاختبار');
  String questionOf(int current, int total) =>
      _p('Question $current of $total', 'سؤال $current من $total');
  String resultLevel(String level) =>
      _p('Your level is $level 🎉', 'مستواك $level 🎉');
  String correctCount(int correct, int total) => _p(
      'You answered $correct of $total questions correctly.',
      'جاوبت صح على $correct من $total سؤال.');
  String get resultBodyExtra => _p(
      'All words and games will be tuned to this level. As you learn and earn XP, '
      'you can retake the test and move up.',
      'كل الكلمات والألعاب هتتظبط على مستواك ده، وكل ما تتعلم وتكسب XP هتقدر تعيد الاختبار وتطلع لمستوى أعلى.');
  String get startLearning => _p('Start learning', 'يلا نبدأ التعلم');

  // ---------- كلمة على مستواك ----------
  String get tapToReveal =>
      _p('Tap the card to see the meaning', 'دوس على الكارت عشان تشوف المعنى');
  String get anotherWord => _p('Another word', 'كلمة تانية');
  String get markLearned => _p('I learned it ✓', 'اتعلمتها ✓');
  String get alreadyLearned => _p('Learned ✓', 'اتعلمتها ✓');
  String get category => _p('Category', 'التصنيف');

  // ---------- لعبة التخمين ----------
  String get whatAmI => _p('What am I?', 'أنا إيه؟');
  String get clue => _p('Clue', 'تلميح');
  String get anotherClue => _p('Another clue', 'تلميح تاني');
  String categoryHint(String cat) =>
      _p('Category: $cat', 'التصنيف: $cat');
  String lengthHint(int n) =>
      _p('The word has $n letters', 'الكلمة من $n حروف');
  String roundLabel(int r) => _p('Round $r', 'جولة $r');
  String livesLabel(int n) => _p('Lives: $n', 'محاولات: $n');
  String get typeMode => _p('Type the answer', 'اكتب الإجابة');
  String get optionsMode => _p('Choose from options', 'اختار من الاختيارات');
  String get typeAnswerHint => _p('Type the word in English…', 'اكتب الكلمة بالإنجليزي…');
  String get checkAnswer => _p('Check', 'تحقق');
  String get correctMsg => _p('Correct! 🎉', 'صح! 🎉');
  String wrongMsg(String word) =>
      _p('It was: $word', 'الإجابة الصح كانت: $word');
  String get gameOverTitle => _p('Game over!', 'اللعبة خلصت!');
  String finalScore(int s) => _p('Your score: $s', 'نتيجتك: $s');
  String get nextRound => _p('Next round', 'الجولة الجاية');

  // ---------- القاموس ----------
  String get searchHint =>
      _p('Type an English word…', 'اكتب كلمة بالإنجليزي…');
  String get search => _p('Search', 'دوّر');
  String get searching => _p('Searching…', 'بندور…');
  String wordNotFound(String w) => _p(
      'We could not find "$w". Check the spelling and try again.',
      'ملقيناش "$w". اتأكد من الإملاء وحاول تاني.');
  String get connectionError => _p(
      'Something went wrong. Check your internet connection and try again.',
      'حصلت مشكلة. اتأكد من اتصال الإنترنت وحاول تاني.');
  String get searchIntro => _p(
      'Search for any English word to see its meaning, hear its pronunciation, '
      'and read examples.',
      'دور على أي كلمة إنجليزي عشان تشوف معناها وتسمع نطقها وتقرأ أمثلة عليها.');
  String get phonetic => _p('Pronunciation', 'النطق');
  String get translationUnavailable => _p(
      'Arabic translation is not available right now.',
      'الترجمة العربية مش متاحة دلوقتي.');
  String get relatedWords => _p('Related words', 'كلمات مرتبطة');

  // ---------- الرجل المشنوق ----------
  String livesLeft(int n) => _p('Mistakes left: $n', 'غلطات فاضلة: $n');
  String get youWin => _p('You win! 🎉', 'كسبت! 🎉');
  String get youLose => _p('You lose 😢', 'خسرت 😢');
  String theWordWas(String w) => _p('The word was: $w', 'الكلمة كانت: $w');
  String hangmanHint(String meaningAr) => _p(
      'Hint (Arabic meaning): $meaningAr', 'تلميح (المعنى بالعربي): $meaningAr');

  // ---------- لعبة ترتيب الحروف ----------
  String get scrambleTitle => _p('Word Scramble', 'رتّب الحروف');
  String get scrambleSubtitle => _p(
      'Put the mixed-up letters in the right order to make the word',
      'رتّب الحروف المتلخبطة صح عشان تطلع الكلمة');
  String get scrambleInstruction => _p(
      'Tap the letters in the right order to build the word',
      'دوس على الحروف بالترتيب الصح عشان تبني الكلمة');
  String get clearLetters => _p('Clear', 'امسح');
  String get skipRound => _p('Skip', 'تخطّي');

  // ---------- لعبة المعنى الصح ----------
  String get meaningMatchTitle => _p('Meaning Match', 'المعنى الصح');
  String get meaningMatchSubtitle => _p(
      'Choose the correct Arabic meaning of the English word',
      'اختار المعنى العربي الصح للكلمة الإنجليزية');
  String streakCount(int n) => _p('Streak: $n', 'سلسلة صح: $n');
  String correctMeaningWas(String meaning) =>
      _p('Correct meaning: $meaning', 'المعنى الصح: $meaning');

  // ---------- إضافات v1.1.0 (أخطاء/مراجعة/نطق/أوفلاين) ----------
  String get loadError => _p('Could not load your progress.', 'معرفناش نحمّل تقدّمك.');
  String get wrongReviewTitle => _p('Review your mistakes', 'راجع غلطاتك');
  String correctAnswerIs(String answer) =>
      _p('Correct answer: $answer', 'الإجابة الصح: $answer');
  String get offlineBankNote =>
      _p('From your built-in word bank (offline)', 'من بنك الكلمات المدمج (أوفلاين)');
  String get sayItYourself => _p('Say it yourself', 'انطقها بنفسك');
  String get listeningNow => _p('Listening… speak now', 'بسمعك… اتكلم دلوقتي');
  String heardYou(String heard) => _p('I heard: $heard', 'سمعت: $heard');
  String get pronSuccess => _p('Great pronunciation! 🎉', 'نطق جميل! 🎉');
  String get pronUnavailable => _p(
      'Speech recognition is not available on this device.',
      'التعرّف على الصوت مش متاح على الجهاز ده.');
  String get pronNoSpeech =>
      _p("I couldn't hear you — please try again.", 'مسمعتكش كويس — حاول تاني.');
  String get pronPermission => _p(
      'Microphone permission is needed for pronunciation practice.',
      'محتاجين إذن الميكروفون عشان التدريب على النطق.');
}
