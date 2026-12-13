import 'package:flutter/widgets.dart';
import '../services/progress_repository.dart';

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
    final saved = (await ProgressRepository.read(_prefsKey)) as String?;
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
    await ProgressRepository.write(
        {_prefsKey: lang == AppLanguage.ar ? 'ar' : 'en'});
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
    final scope = context.dependOnInheritedWidgetOfExactType<LanguageScope>();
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
  String levelLabel(String level) => _p('Your level: $level', 'مستواك: $level');
  String get xpLabel => 'XP';
  String get pointsLabel => _p('Points', 'نقاط');
  String get streakLabel => _p('Day streak', 'أيام متتالية');
  String learnedCount(int n) =>
      _p('You have learned $n words so far 💪', 'اتعلمت $n كلمة لحد دلوقتي 💪');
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
      'Read the description and type the English word it describes',
      'اقرأ الوصف واكتب الكلمة الإنجليزية اللي بيوصفها');
  String get listenInstruction => _p('Listen, then choose the word you heard',
      'اسمع، وبعدين اختار الكلمة اللي سمعتها');
  String get welcomeTitle =>
      _p('Welcome to LingoForge 👋', 'أهلاً بيك في LingoForge 👋');
  String get welcomeBody => _p(
      'A quick test of 24 questions (vocabulary and grammar), from easy to hard, '
          'so we can find your English level and tune the words and games exactly to it. '
          'Answer as best you can — if you do not know an answer, tap "I don\'t know" instead of guessing. '
          'The result is an in-app estimate to tune your content, not an official certificate.',
      'هنعمل اختبار سريع من ٢٤ سؤال (مفردات وقواعد) من الأسهل للأصعب، '
          'عشان نعرف مستواك في الإنجليزي ونظبط الكلمات والألعاب على مستواك بالظبط. '
          'جاوب على قد ما تقدر، ولو مش عارف سؤال دوس «مش عارف» بدل ما تخمّن. '
          'النتيجة تقدير داخل التطبيق لضبط المحتوى، مش شهادة رسمية.');
  String get startTest => _p('Start the test', 'ابدأ الاختبار');
  String questionOf(int current, int total) =>
      _p('Question $current of $total', 'سؤال $current من $total');
  String resultLevel(String level) =>
      _p('Your estimated level is $level 🎉', 'مستواك التقديري $level 🎉');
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
  String categoryHint(String cat) => _p('Category: $cat', 'التصنيف: $cat');
  String lengthHint(int n) =>
      _p('The word has $n letters', 'الكلمة من $n حروف');
  String roundLabel(int r) => _p('Round $r', 'جولة $r');
  String livesLabel(int n) => _p('Lives: $n', 'محاولات: $n');
  String get typeMode => _p('Type the answer', 'اكتب الإجابة');
  String get optionsMode => _p('Choose from options', 'اختار من الاختيارات');
  String get typeAnswerHint =>
      _p('Type the word in English…', 'اكتب الكلمة بالإنجليزي…');
  String get checkAnswer => _p('Check', 'تحقق');
  String get correctMsg => _p('Correct! 🎉', 'صح! 🎉');
  String wrongMsg(String word) =>
      _p('It was: $word', 'الإجابة الصح كانت: $word');
  String get gameOverTitle => _p('Game over!', 'اللعبة خلصت!');
  String finalScore(int s) => _p('Your score: $s', 'نتيجتك: $s');
  String get nextRound => _p('Next round', 'الجولة الجاية');

  // ---------- القاموس ----------
  String get searchHint => _p('Type an English word…', 'اكتب كلمة بالإنجليزي…');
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
      'Hint (Arabic meaning): $meaningAr',
      'تلميح (المعنى بالعربي): $meaningAr');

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
  String get loadError =>
      _p('Could not load your progress.', 'معرفناش نحمّل تقدّمك.');
  String get wrongReviewTitle => _p('Review your mistakes', 'راجع غلطاتك');
  String correctAnswerIs(String answer) =>
      _p('Correct answer: $answer', 'الإجابة الصح: $answer');
  String get offlineBankNote => _p('From your built-in word bank (offline)',
      'من بنك الكلمات المدمج (أوفلاين)');
  String get sayItYourself => _p('Say it yourself', 'انطقها بنفسك');
  String get listeningNow => _p('Listening… speak now', 'بسمعك… اتكلم دلوقتي');
  String heardYou(String heard) => _p('I heard: $heard', 'سمعت: $heard');
  String get pronSuccess => _p('Great pronunciation! 🎉', 'نطق جميل! 🎉');
  String get pronUnavailable => _p(
      'Speech recognition is not available on this device.',
      'التعرّف على الصوت مش متاح على الجهاز ده.');
  String get pronNoSpeech => _p(
      "I couldn't hear you — please try again.", 'مسمعتكش كويس — حاول تاني.');
  String get pronPermission => _p(
      'Microphone permission is needed for pronunciation practice.',
      'محتاجين إذن الميكروفون عشان التدريب على النطق.');

  // ---------- إضافات v1.2.0 ----------
  // الترحيب
  String get obSkip => _p('Skip', 'تخطّي');
  String get obNext => _p('Next', 'اللي بعده');
  String get obStart => _p("Let's go", 'يلا بينا');
  String get ob1Title => _p('Learn at YOUR level', 'اتعلّم على مستواك انت');
  String get ob1Body => _p(
      'A quick placement test finds your level, then every word and game is tuned exactly to it.',
      'اختبار تحديد مستوى سريع يعرف مستواك، وبعدها كل كلمة ولعبة تتظبط على مستواك بالظبط.');
  String get ob2Title => _p('Words that stick', 'كلمات تثبت في دماغك');
  String get ob2Body => _p(
      'Smart review brings back words just before you forget them — plus a daily word, phrases, and pronunciation practice.',
      'مراجعة ذكية بترجّعلك الكلمات قبل ما تنساها — وكلمة يومية وعبارات وتدريب نطق.');
  String get ob3Title => _p('Play and earn', 'العب واكسب');
  String get ob3Body => _p(
      'Eight games, a daily challenge, XP and streaks. A few minutes a day is all it takes.',
      'ثماني ألعاب وتحدي يومي ونقاط XP وأيام التزام. دقايق كل يوم وخلاص.');

  // الرئيسية
  String get todaysWord => _p("Today's word", 'كلمة النهاردة');
  String get seeWord => _p('See the word', 'شوف الكلمة');
  String get myWordsTitle => _p('My Words', 'كلماتي');
  String get myWordsSubtitle => _p('Your learned words and smart review',
      'الكلمات اللي اتعلمتها والمراجعة الذكية');
  String get dailyChallengeTitle => _p('Daily Challenge', 'التحدي اليومي');
  String get dailyChallengeSubtitle => _p(
      '5 quick questions — a new set every day',
      '٥ أسئلة سريعة — مجموعة جديدة كل يوم');
  String get challengeDoneToday => _p(
      'Done for today ✓ Come back tomorrow', 'خلصت تحدي النهاردة ✓ تعالى بكرة');
  String get phrasesTitle => _p('Everyday Phrases', 'عبارات يومية');
  String get phrasesSubtitle => _p(
      'Useful phrases for greetings, travel, food and more',
      'عبارات مفيدة للتحية والسفر والأكل وحاجات تانية');
  String get statsTitle => _p('My Progress', 'تقدّمي');
  String get statsSubtitle =>
      _p('Your XP, words and best scores', 'نقاطك وكلماتك وأفضل نتايجك');
  String get reviewDue => _p('Review due', 'مراجعة مستحقة');
  String reviewDueCount(int n) =>
      _p('$n words to review today', '$n كلمة للمراجعة النهاردة');
  String get gamesSection => _p('Games', 'الألعاب');
  String get learnSection => _p('Learn', 'اتعلّم');
  String levelProgressNote(String next) =>
      _p('Keep going — next level: $next', 'كمّل كده — المستوى الجاي: $next');
  String get topLevelNote => _p(
      'You are at the top level — amazing! 🏆', 'انت في أعلى مستوى — عاش! 🏆');

  // كلماتي والمراجعة الذكية
  String get noWordsYet => _p(
      'No learned words yet. Learn words from "Word at Your Level" and they will appear here.',
      'لسه معندكش كلمات متعلمة. اتعلّم كلمات من "كلمة على مستواك" وهتظهر هنا.');
  String get startReview => _p('Start review', 'ابدأ المراجعة');
  String get allReviewed => _p('All caught up! No reviews due now 🎉',
      'كله تمام! مفيش مراجعة مستحقة دلوقتي 🎉');
  String get tapToRevealMeaning =>
      _p('Tap to see the meaning', 'دوس عشان تشوف المعنى');
  String get iRemember => _p('I remember it ✓', 'فاكرها ✓');
  String get iForgot => _p('I forgot it', 'نسيتها');
  String reviewProgress(int i, int total) =>
      _p('Card $i of $total', 'كارت $i من $total');
  String get reviewDone => _p('Review complete! 🎉', 'المراجعة خلصت! 🎉');
  String get boxLabel => _p('Memory level', 'قوة الحفظ');

  // التحدي اليومي
  String get challengeIntro => _p(
      '5 quick questions from your level. Finish them all to earn bonus XP!',
      '٥ أسئلة سريعة من مستواك. خلّصهم كلهم عشان تكسب XP زيادة!');
  String get startChallenge => _p('Start', 'ابدأ');
  String challengeQ(int i) => _p('Question $i of 5', 'سؤال $i من ٥');
  String get challengeDone => _p('Challenge complete! 🎉', 'التحدي خلص! 🎉');
  String challengeScore(int n) => _p('You got $n of 5 right', 'جبت $n من ٥ صح');

  // عبارات
  String get catGreetings => _p('Greetings', 'تحية وتعريف');
  String get catTravel => _p('Travel', 'سفر ومواصلات');
  String get catFood => _p('Food & Restaurants', 'أكل ومطاعم');
  String get catShopping => _p('Shopping', 'تسوّق');
  String get catWork => _p('Work', 'شغل');
  String get catDaily => _p('Daily Life', 'حياة يومية');

  // إحصائيات
  String get xpThisWeek => _p('XP in the last 7 days', 'XP آخر ٧ أيام');
  String get totalXp => _p('Total XP', 'إجمالي XP');
  String get wordsByLevel =>
      _p('Learned words by level', 'كلمات متعلمة حسب المستوى');
  String get bestScores => _p('Best scores', 'أفضل النتائج');
  String get noScoresYet => _p(
      'Play a game and your best score will show here.',
      'العب أي لعبة وأفضل نتيجة ليك هتظهر هنا.');
  String bestScoreLine(String game, int score) =>
      _p('$game: $score', '$game: $score');

  // مشاركة وتذكير
  String get shareResult => _p('Share my result', 'شارك نتيجتي');
  String shareText(String level) => _p(
      'My estimated English level on LingoForge is $level! 🎉 Learn English at your level too.',
      'مستواي التقديري في الإنجليزي على LingoForge هو $level! 🎉 اتعلّم إنجليزي على مستواك انت كمان.');
  String get reminderTitle => _p('Daily reminder', 'تذكير يومي');
  String get reminderOn => _p(
      'We will remind you every day at 7 PM', 'هنفكّرك كل يوم الساعة ٧ بالليل');
  String get reminderOff => _p('Reminder is off', 'التذكير مقفول');
  String get soundEffects => _p('Sound effects', 'المؤثرات الصوتية');
  String get soundEffectsOn => _p('Sounds play for answers, games and wins',
      'الأصوات شغالة للإجابات والألعاب والفوز');
  String get soundEffectsOff => _p('Sounds are off', 'الأصوات مقفولة');
  String get listenTypeTitle => _p('Listen & Type', 'اسمع واكتب');
  String get listenTypeSubtitle =>
      _p('Hear the word and spell it', 'اسمع الكلمة واكتبها صح');
  String get listenTypeInstruction => _p('Listen carefully, then type the word',
      'اسمع كويس، وبعدين اكتب الكلمة اللي سمعتها');
  String get typeHeardHint =>
      _p('Type the word you heard…', 'اكتب الكلمة اللي سمعتها…');
  String get trueFalseTitle => _p('True or False', 'صح ولا غلط');
  String get trueFalseSubtitle =>
      _p('Is this meaning correct?', 'المعنى ده صح ولا غلط؟');
  String get trueLabel => _p('True', 'صح');
  String get falseLabel => _p('False', 'غلط');
  String get sentenceTitle => _p('Complete the Sentence', 'كمّل الجملة');
  String get sentenceSubtitle =>
      _p('Choose the missing word', 'اختار الكلمة الناقصة في الجملة');
  String get reminderNotifTitle => _p('Time to learn! 🦉', 'وقت التعلّم! 🦉');
  String get reminderNotifBody => _p(
      'A few minutes with LingoForge keeps your streak alive.',
      'دقايق مع LingoForge تحافظ على سلسلة أيامك.');

  // ---------- إضافات v1.4.0 ----------
  String get navHome => _p('Home', 'الرئيسية');
  String get navLearn => _p('Learn', 'اتعلّم');
  String get navGames => _p('Games', 'الألعاب');
  String get navProgress => _p('Progress', 'تقدّمي');
  String get settingsTitle => _p('Settings', 'الإعدادات');
  String get settingsSubtitle => _p(
      'Language, theme, sounds, reminder and backup',
      'اللغة والمظهر والأصوات والتذكير والنسخة الاحتياطية');
  String get languageLabel => _p('App language', 'لغة التطبيق');
  String get themeLabel => _p('Theme', 'المظهر');
  String get themeSystem => _p('System', 'حسب الجهاز');
  String get themeLight => _p('Light', 'فاتح');
  String get themeDark => _p('Dark', 'غامق');
  String get weeklyGoalLabel => _p('Weekly XP goal', 'هدف XP الأسبوعي');
  String weeklyGoalProgress(int done, int goal) =>
      _p('$done of $goal XP this week', '$done من $goal XP الأسبوع ده');
  String get weeklyGoalDone =>
      _p('Weekly goal reached! 🎉', 'هدف الأسبوع اتحقق! 🎉');
  String get backupTitle => _p('Progress backup', 'نسخة احتياطية من التقدم');
  String get exportProgress => _p('Export my progress', 'صدّر تقدمي');
  String get exportHint => _p('Share a backup code and keep it somewhere safe',
      'شارك كود النسخة الاحتياطية واحفظه في مكان أمان');
  String get importProgress => _p('Import progress', 'استورد تقدم');
  String get importHint => _p('Paste a backup code to restore your progress',
      'الصق كود نسخة احتياطية عشان ترجّع تقدمك');
  String get pasteBackupTitle =>
      _p('Paste your backup code', 'الصق كود النسخة الاحتياطية');
  String get pasteBackupHint =>
      _p('Paste the whole code here…', 'الصق الكود كله هنا…');
  String get importAction => _p('Import', 'استيراد');
  String get cancelAction => _p('Cancel', 'إلغاء');
  String get importSuccess => _p(
      'Progress restored! Restart the app to see everything.',
      'التقدم رجع! اقفل التطبيق وافتحه عشان تشوف كل حاجة.');
  String get importFailed => _p('That code is not a valid LingoForge backup.',
      'الكود ده مش نسخة LingoForge سليمة.');
  String get badgesTitle => _p('Achievements', 'الإنجازات');
  String badgeUnlocked(String name) =>
      _p('Badge unlocked: $name! 🏆', 'فتحت شارة: $name! 🏆');
  String get gotIt => _p('Got it', 'تمام');
  String get speedTitle => _p('Speed Round', 'جولة السرعة');
  String get speedSubtitle => _p('How many can you get right in 60 seconds?',
      'تقدر تجيب كام صح في 60 ثانية؟');
  String get speedInstruction =>
      _p('Pick the right meaning — fast!', 'اختار المعنى الصح — بسرعة!');
  String secondsLeft(int n) => _p('$n sec', '$n ثانية');
  String get timeUp => _p("Time's up! ⏰", 'الوقت خلص! ⏰');
  String speedResult(int n) => _p(
      'You answered $n correctly in 60 seconds!', 'جاوبت $n صح في 60 ثانية!');
  String get expressionsTitle => _p('Expressions', 'تعبيرات وأفعال مركبة');
  String get expressionsSubtitle => _p(
      'Phrasal verbs and idioms people actually use',
      'أفعال مركبة وأمثال الناس بتستخدمها فعلًا');
  String get tabPhrasal => _p('Phrasal verbs', 'أفعال مركبة');
  String get tabIdioms => _p('Idioms', 'أمثال وتعبيرات');
  String get searchWordsHint => _p('Search your words…', 'دوّر في كلماتك…');
  String get noSearchResults =>
      _p('No words match your search.', 'مفيش كلمات مطابقة لبحثك.');
  String get favoriteAdd => _p('Add to favorites', 'ضيف للمفضلة');
  String get favoriteRemove => _p('Remove from favorites', 'شيل من المفضلة');
  String get favoritesLabel => _p('Favorites', 'المفضلة');
  String get recentSearches => _p('Recent searches', 'عمليات بحث أخيرة');
  String get catHealth => _p('Health', 'صحة ودكاترة');
  String get catPhone => _p('Phone & Internet', 'موبايل ونت');
  String get aboutVersion =>
      _p('LingoForge v1.5.1 — made with 🦉', 'LingoForge v1.5.1 — اتعمل بـ 🦉');

  // ---------- إضافات v1.5.0 ----------
  // اختبار تحديد المستوى: «مش عارف» والتقدير الداخلي
  String get iDontKnow => _p("I don't know", 'مش عارف');
  String get iDontKnowHint => _p(
      'No points for this question, and no extra penalty — it just keeps the estimate honest.',
      'مفيش نقاط على السؤال ده، ومفيش عقوبة زيادة — بس بيخلي التقدير أدق.');
  String get unknownFeedback =>
      _p("No problem — that's useful too!", 'ولا يهمك — دي معلومة مفيدة برضه!');
  String get placementEstimateNote => _p(
      'This is an in-app estimate to tune your words and games, not an official CEFR certificate.',
      'ده تقدير داخل التطبيق عشان نظبط الكلمات والألعاب على مستواك، مش شهادة CEFR رسمية.');
  String get unknownReviewLabel =>
      _p('You skipped this one', 'دي عدّيتها بـ«مش عارف»');

  // XP مقابل Points
  String get xpPointsNote => _p(
      'XP shows your learning progress and counts toward your weekly goal. Points are a reward balance you collect as you play; they do not change your level.',
      'الـ XP بيبيّن تقدّمك في التعلم وبيتحسب في هدفك الأسبوعي. النقاط رصيد مكافآت بتجمعه وانت بتلعب، ومبتغيّرش مستواك.');

  // أقسام الرئيسية وأفضل النتائج
  String get appSection => _p('App', 'التطبيق');
  String get bestScoresNote => _p(
      'Each game is scored in its own way, so these are listed per game — not ranked against each other.',
      'كل لعبة ليها طريقة حساب مختلفة، فالنتائج معروضة لكل لعبة لوحدها — مش مترتبة ضد بعض.');
  String bestScoreUnit(String gameKey) {
    switch (gameKey) {
      case 'hangman':
        return _p('wins in total', 'مرات فوز إجمالًا');
      case 'speed':
        return _p('correct in 60 seconds', 'إجابة صح في 60 ثانية');
      default:
        return _p('points', 'نقطة');
    }
  }

  // خصوصية الشبكة والنسخة الاحتياطية والإشعارات
  String get dictionaryNetworkNote => _p(
      'Dictionary search sends the word you type to online dictionary and translation services. The built-in word bank works offline.',
      'بحث القاموس بيبعت الكلمة اللي بتكتبها لخدمات قاموس وترجمة على النت. بنك الكلمات المدمج بيشتغل أوفلاين.');
  String get backupPrivacyNote => _p(
      'Your backup code contains your progress. Keep it private and only restore it on your own device.',
      'كود النسخة الاحتياطية فيه تقدّمك. احفظه في مكان خاص ومتستوردوش غير على جهازك انت.');
  String get notificationPermissionNote => _p(
      'If notifications are blocked in your system settings, reminders will not arrive even when this is on.',
      'لو الإشعارات مقفولة من إعدادات الجهاز، التذكير مش هيوصلك حتى لو المفتاح ده شغال.');
}
