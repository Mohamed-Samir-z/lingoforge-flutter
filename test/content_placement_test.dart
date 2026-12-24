import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lingoforge_flutter/app_theme.dart';
import 'package:lingoforge_flutter/data/expressions.dart';
import 'package:lingoforge_flutter/data/phrases.dart';
import 'package:lingoforge_flutter/data/placement_test.dart';
import 'package:lingoforge_flutter/data/word_bank.dart';
import 'package:lingoforge_flutter/l10n/app_language.dart';
import 'package:lingoforge_flutter/models/user_progress.dart';
import 'package:lingoforge_flutter/models/word_entry.dart';
import 'package:lingoforge_flutter/screens/home_screen.dart';
import 'package:lingoforge_flutter/screens/placement_test_screen.dart';
import 'package:lingoforge_flutter/screens/stats_screen.dart';
import 'package:lingoforge_flutter/services/dictionary_service.dart';
import 'package:lingoforge_flutter/services/srs_store.dart';
import 'package:lingoforge_flutter/services/tts_service.dart';

WordEntry _entry(
  String word, {
  String pos = 'noun',
  String category = 'thing',
  String meaning = 'معنى',
}) {
  return WordEntry(
    word: word,
    level: 'A1',
    partOfSpeech: pos,
    definitionEn: 'A simple definition.',
    meaningAr: meaning,
    exampleEn: 'An example.',
    category: category,
    clues: const ['A clue.', 'Another clue.'],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('content counts are preserved', () {
    test('1557 words, 120 phrases, 90 expressions, 200 bank questions', () {
      expect(wordBank.length, 1557);
      expect(phrases.length, 120);
      expect(expressions.length, 90);
      expect(placementQuestionBank.length, 200);
      expect(wordsForLevel('A1').length, 271);
      expect(wordsForLevel('A2').length, 304);
      expect(wordsForLevel('B1').length, 306);
      expect(wordsForLevel('B2').length, 357);
      expect(wordsForLevel('C1').length, 319);
      expect(expressions.where((e) => e.type == 'phrasal').length, 60);
      expect(expressions.where((e) => e.type == 'idiom').length, 30);
      for (final category in phraseCategoryOrder) {
        expect(phrases.where((e) => e.category == category).length, 15,
            reason: '15 phrases in $category');
      }
    });

    test('no duplicate words, phrases, or expressions', () {
      expect(wordBank.map((e) => e.word).toSet().length, wordBank.length);
      expect(phrases.map((e) => e.en).toSet().length, phrases.length);
      expect(expressions.map((e) => e.expr).toSet().length, expressions.length);
    });
  });

  group('vocabulary meanings', () {
    test('no two words share the exact same Arabic meaning', () {
      final byMeaning = <String, List<String>>{};
      for (final e in wordBank) {
        byMeaning.putIfAbsent(e.meaningAr.trim(), () => []).add(e.word);
      }
      final duplicates =
          byMeaning.entries.where((e) => e.value.length > 1).toList();
      expect(duplicates, isEmpty,
          reason:
              'Duplicate meanings: ${duplicates.map((e) => '${e.key}: ${e.value}').join('; ')}');
    });

    test('targeted pairs are distinguished by context, not merged', () {
      String meaning(String word) => bankWord(word)!.meaningAr;
      // تهجئتان لنفس الكلمة: مدخلان محفوظان مع توضيح الإملاء
      expect(meaning('apologise'), contains('بريطاني'));
      expect(meaning('apologize'), contains('أمريكي'));
      expect(bankWord('apologise')!.definitionEn, contains('British'));
      expect(bankWord('apologize')!.definitionEn, contains('American'));
      // تعبان: صفة التعب مقابل الثعبان بالمصري
      expect(meaning('tired'), isNot(meaning('snake')));
      expect(meaning('snake'), contains('ثعبان'));
      expect(meaning('cup'), isNot(meaning('glass')));
      expect(meaning('office'), contains('مكان الشغل'));
      expect(meaning('desk'), contains('ترابيزة'));
      expect(meaning('bicycle'), isNot(meaning('bike')));
      expect(meaning('wheel'), contains('الدائري'));
      expect(meaning('hardly'), isNot(meaning('scarcely')));
      expect(bankWord('hardly')!.definitionEn,
          isNot(bankWord('scarcely')!.definitionEn));
    });

    test('every word has exactly two clues, including bed', () {
      for (final e in wordBank) {
        expect(e.clues.length, 2, reason: '${e.word} should have 2 clues');
        expect(e.clues.every((c) => c.trim().isNotEmpty), isTrue);
      }
      expect(bankWord('bed')!.clues.length, 2);
    });

    test('clues and definitions do not leak the target word or its root', () {
      for (final e in wordBank) {
        final word = e.word.toLowerCase();
        final token = RegExp(r'\b' + RegExp.escape(word) + r'\b');
        expect(token.hasMatch(e.definitionEn.toLowerCase()), isFalse,
            reason: 'Definition of ${e.word} contains the word itself');
        for (final clue in e.clues) {
          expect(token.hasMatch(clue.toLowerCase()), isFalse,
              reason: 'Clue of ${e.word} contains the word itself: $clue');
          if (word.length >= 6) {
            final root = word.substring(0, word.length - 2);
            expect(clue.toLowerCase().contains(root), isFalse,
                reason: 'Clue of ${e.word} leaks its root: $clue');
          }
        }
      }
    });
  });

  group('placement composition and scoring', () {
    test('attempt is 24 questions: 16 choice, 5 type, 3 listen', () {
      for (final seed in [1, 7, 42, 99]) {
        final attempt = buildPlacementTest(random: Random(seed));
        expect(attempt.length, 24);
        expect(
            attempt.where((q) => q.type == PlacementQuestionType.choice).length,
            16);
        expect(
            attempt
                .where((q) => q.type == PlacementQuestionType.typeWord)
                .length,
            5);
        expect(
            attempt.where((q) => q.type == PlacementQuestionType.listen).length,
            3);
        for (final level in placementLevels) {
          expect(attempt.where((q) => q.level == level).length,
              placementCountPerLevel[level]);
        }
      }
    });

    test('unknown scores no points and no more penalty than wrong', () {
      final attempt = buildPlacementTest(random: Random(3));
      final allUnknown =
          List<PlacementAnswer>.filled(24, PlacementAnswer.unknown);
      final allWrong = List<PlacementAnswer>.filled(24, PlacementAnswer.wrong);
      expect(scorePlacementAnswers(attempt, allUnknown), 'A1');
      expect(scorePlacementAnswers(attempt, allUnknown),
          scorePlacementAnswers(attempt, allWrong));

      // A1: 3 صح + 1 مش عارف = تعدّي A1 (75%)، وA2 كلها مش عارف
      // فتقف عند A1 — «مش عارف» مبيطلعش بالمستوى زي التخمين.
      final answers = <PlacementAnswer>[
        for (final q in attempt)
          if (q.level == 'A1')
            PlacementAnswer.correct
          else
            PlacementAnswer.unknown,
      ];
      // خلّي واحدة من A1 مش عارف بدل صح
      final firstA1 = attempt.indexWhere((q) => q.level == 'A1');
      answers[firstA1] = PlacementAnswer.unknown;
      expect(scorePlacementAnswers(attempt, answers), 'A1');

      final allCorrect =
          List<PlacementAnswer>.filled(24, PlacementAnswer.correct);
      expect(scorePlacementAnswers(attempt, allCorrect), 'C1');
    });

    test('listen distractors prefer same part of speech', () {
      final target = _entry('table', meaning: 'ترابيزة');
      final pool = <WordEntry>[
        target,
        _entry('chair', meaning: 'كرسي'),
        _entry('window', meaning: 'شباك'),
        _entry('garden', meaning: 'جنينة'),
        for (var i = 0; i < 10; i++)
          _entry('verb$i', pos: 'verb', category: 'action', meaning: 'فعل $i'),
      ];
      final q = listenQuestion(target, pool, Random(5));
      expect(q.options.length, 4);
      expect(q.options[q.correctIndex], 'table');
      final byWord = {for (final e in pool) e.word: e};
      for (final option in q.options) {
        expect(byWord[option]!.partOfSpeech, 'noun',
            reason: 'Distractor $option should share the target POS');
      }
    });

    test('listen distractors exclude same-meaning words', () {
      final target = _entry('cup', meaning: 'كوباية');
      final pool = <WordEntry>[
        target,
        _entry('mug', meaning: 'كوباية'),
        _entry('plate', meaning: 'طبق'),
        _entry('spoon', meaning: 'معلقة'),
        _entry('fork', meaning: 'شوكة'),
      ];
      final q = listenQuestion(target, pool, Random(5));
      expect(q.options, isNot(contains('mug')));
    });
  });

  group('localization', () {
    test('version and game count are current in both languages', () {
      const en = AppStrings(AppLanguage.en);
      const ar = AppStrings(AppLanguage.ar);
      expect(en.aboutVersion, contains('v1.5.1'));
      expect(ar.aboutVersion, contains('v1.5.1'));
      expect(en.ob3Body, contains('Eight games'));
      expect(ar.ob3Body, contains('ثماني ألعاب'));
      expect(en.iDontKnow, "I don't know");
      expect(ar.iDontKnow, 'مش عارف');
      expect(en.resultLevel('B1'), contains('estimated'));
      expect(en.placementEstimateNote, contains('not an official'));
      expect(en.xpPointsNote, contains('XP'));
      expect(ar.xpPointsNote, contains('XP'));
      expect(en.dictionaryNetworkNote, isNotEmpty);
      expect(ar.backupPrivacyNote, isNotEmpty);
      expect(en.notificationPermissionNote, isNotEmpty);
    });
  });

  group('streak display', () {
    test('expired streak is not shown as alive', () {
      final now = DateTime(2026, 12, 5);
      expect(
          displayStreak(UserProgress(streak: 9, lastPlayedDay: '2026-12-05'),
              now: now),
          9);
      expect(
          displayStreak(UserProgress(streak: 9, lastPlayedDay: '2026-12-04'),
              now: now),
          9);
      expect(
          displayStreak(UserProgress(streak: 9, lastPlayedDay: '2026-12-01'),
              now: now),
          0);
      // بيانات قديمة من غير تاريخ: القيمة زي ما هي
      expect(displayStreak(UserProgress(streak: 9), now: now), 9);
    });
  });

  Future<LanguageController> pumpHome(
    WidgetTester tester, {
    required UserProgress progress,
    required SrsStore srs,
  }) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = LanguageController();
    await controller.load();
    await tester.pumpWidget(
      LanguageScope(
        controller: controller,
        child: ThemeScope(
          controller: ThemeController(),
          child: MaterialApp(
            home: HomeScreen(
              progress: progress,
              dictService: DictionaryService(),
              ttsService: TtsService(),
              srsStore: srs,
              onProgressChanged: () {},
              onRetakePlacement: () {},
              onImported: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return controller;
  }

  testWidgets('home cards are fully tappable and Settings has its own section',
      (tester) async {
    final today = SrsStore.dayString(DateTime.now());
    await pumpHome(
      tester,
      progress: UserProgress(
        level: 'A1',
        streak: 5,
        lastPlayedDay: '2020-01-01',
        learnedWords: {'apple'},
      ),
      srs: SrsStore({
        'apple': {'b': 1, 'd': today},
      }),
    );

    // كلمة النهاردة وبانر المراجعة: البلاطة كلها onTap
    final tiles = tester.widgetList<ListTile>(find.byType(ListTile));
    expect(tiles.where((t) => t.onTap != null).length, greaterThanOrEqualTo(4));
    expect(find.text("Today's word"), findsOneWidget);
    expect(find.textContaining('to review today'), findsOneWidget);

    // Settings تحت قسم App مش تحت Learn
    expect(find.text('Learn'), findsOneWidget);
    expect(find.text('App'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Settings')).dy,
        greaterThan(tester.getTopLeft(find.text('App')).dy));
    expect(tester.getTopLeft(find.text('App')).dy,
        greaterThan(tester.getTopLeft(find.text('Learn')).dy));

    // سلسلة منتهية بتتعرض صفر
    expect(find.text('5'), findsNothing);
    expect(find.text('0'), findsWidgets);

    // الضغط على بانر المراجعة نفسه بيفتح كلماتي
    await tester.tap(find.textContaining('to review today'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('My Words'), findsWidgets);
  });

  testWidgets('stats weekly goal refreshes when the widget rebuilds',
      (tester) async {
    SharedPreferences.setMockInitialValues({'lf_weekly_goal': 50});
    final controller = LanguageController();
    await controller.load();
    Widget app() => LanguageScope(
          controller: controller,
          child: MaterialApp(
            home: StatsScreen(progress: UserProgress(xp: 10)),
          ),
        );
    await tester.pumpWidget(app());
    await tester.pump();
    await tester.pump();
    expect(find.text('0 of 50 XP this week'), findsOneWidget);

    // تغيير الهدف من الإعدادات ثم الرجوع للتبويب (إعادة بناء)
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('lf_weekly_goal', 200);
    await tester.pumpWidget(app());
    await tester.pump();
    await tester.pump();
    expect(find.text('0 of 200 XP this week'), findsOneWidget);
  });

  testWidgets('stats renders in Arabic RTL with large text scaling',
      (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = LanguageController();
    await controller.load();
    await controller.setLanguage(AppLanguage.ar);
    await tester.pumpWidget(
      LanguageScope(
        controller: controller,
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: const MediaQueryData(
                textScaler: TextScaler.linear(2),
              ),
              child: StatsScreen(
                progress: UserProgress(
                  xp: 120,
                  points: 40,
                  streak: 3,
                  lastPlayedDay: SrsStore.dayString(DateTime.now()),
                  learnedWords: {'apple', 'book'},
                  bestScores: {'speed': 12, 'hangman': 30, 'guess': 80},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('تقدّمي'), findsWidgets);
    // أفضل النتائج بوحداتها ومن غير ترتيب بالأرقام: guess قبل hangman
    // رغم إن أرقامهم مختلفة الترتيب.
    final guessY = tester.getTopLeft(find.textContaining('خمّن الكلمة')).dy;
    final hangmanY = tester.getTopLeft(find.textContaining('مرات فوز')).dy;
    expect(guessY, lessThan(hangmanY));
    // جولة السرعة مخفية، فمفيش صف ليها في التقدّم حتى لو فيه
    // نتيجة قديمة محفوظة من نسخة سابقة.
    expect(find.textContaining('إجابة صح في 60'), findsNothing);
  });

  testWidgets('placement I don\'t know advances without revealing answer',
      (tester) async {
    final controller = LanguageController();
    await controller.load();
    await tester.pumpWidget(
      LanguageScope(
        controller: controller,
        child: MaterialApp(
          home: PlacementTestScreen(
            progress: UserProgress(),
            onFinished: () {},
            ttsService: TtsService(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Start the test'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text("I don't know"), findsOneWidget);
    await tester.tap(find.text("I don't know"));
    await tester.pump();
    expect(find.text("No problem — that's useful too!"), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Question 2 of 24'), findsOneWidget);
    // السؤال التاني كتابة كلمة: مفيش ترجمة عربية فوقه
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text("I don't know"), findsOneWidget);
  });

  testWidgets('placement double tap records only one answer', (tester) async {
    final controller = LanguageController();
    await controller.load();
    await tester.pumpWidget(
      LanguageScope(
        controller: controller,
        child: MaterialApp(
          home: PlacementTestScreen(
            progress: UserProgress(),
            onFinished: () {},
            ttsService: TtsService(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Start the test'));
    await tester.pump();
    final option = find.byType(OutlinedButton).first;
    await tester.tap(option);
    await tester.tap(option, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Question 2 of 24'), findsOneWidget);
  });
}
