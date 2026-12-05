import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lingoforge_flutter/app_theme.dart';
import 'package:lingoforge_flutter/data/expressions.dart';
import 'package:lingoforge_flutter/data/phrases.dart';
import 'package:lingoforge_flutter/data/placement_test.dart';
import 'package:lingoforge_flutter/data/word_bank.dart';
import 'package:lingoforge_flutter/services/badges.dart';
import 'package:lingoforge_flutter/services/progress_backup.dart';
import 'package:lingoforge_flutter/services/srs_store.dart';
import 'package:lingoforge_flutter/l10n/app_language.dart';
import 'package:lingoforge_flutter/models/user_progress.dart';
import 'package:lingoforge_flutter/models/word_entry.dart';
import 'package:lingoforge_flutter/screens/placement_test_screen.dart';
import 'package:lingoforge_flutter/services/tts_service.dart';
import 'package:lingoforge_flutter/utils/pronunciation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('word bank has at least 40 words per CEFR level', () {
    for (final level in cefrLevels) {
      expect(wordsForLevel(level).length, greaterThanOrEqualTo(40),
          reason: 'Level $level should have 40+ words');
    }
  });

  test('placement question bank has at least 6 questions per level', () {
    for (final level in placementLevels) {
      final count = placementQuestionBank.where((q) => q.level == level).length;
      expect(count, greaterThanOrEqualTo(6),
          reason: 'Level $level should have 6+ bank questions');
    }
  });

  test('placement scoring maps answers to a level', () {
    final allWrong = List<bool>.filled(placementQuestions.length, false);
    expect(scorePlacementTest(allWrong), 'A1');
    final allRight = List<bool>.filled(placementQuestions.length, true);
    expect(scorePlacementTest(allRight), 'C1');
  });

  test('built placement attempt samples per level and keeps answers', () {
    final attempt = buildPlacementTest(random: Random(42));
    expect(attempt.length, 24);
    for (final level in placementLevels) {
      expect(attempt.where((q) => q.level == level).length,
          placementCountPerLevel[level],
          reason: 'Attempt should sample the fixed count for $level');
    }
    // خلط الاختيارات مبيضيّعش الإجابة الصح (لأسئلة الاختيار بس)
    for (final q
        in attempt.where((q) => q.type == PlacementQuestionType.choice)) {
      expect(
          q.options[q.correctIndex],
          placementQuestionBank
                  .firstWhere((b) => b.question == q.question && b.level == q.level)
                  .options[
              placementQuestionBank
                  .firstWhere(
                      (b) => b.question == q.question && b.level == q.level)
                  .correctIndex],
          reason: 'Correct answer text must survive option shuffling');
    }
    // أطراف التصحيح على محاولة مبنية عشوائيًا
    expect(
        scorePlacementAttempt(attempt, List<bool>.filled(attempt.length, true)),
        'C1');
    expect(
        scorePlacementAttempt(
            attempt, List<bool>.filled(attempt.length, false)),
        'A1');
  });

  test('built attempt mixes question types within the same totals', () {
    final attempt = buildPlacementTest(random: Random(7));
    expect(attempt.length, 24);
    // نفس توزيع المستويات بالظبط
    for (final level in placementLevels) {
      expect(attempt.where((q) => q.level == level).length,
          placementCountPerLevel[level],
          reason: 'Level $level total must stay unchanged');
    }
    final typeWords =
        attempt.where((q) => q.type == PlacementQuestionType.typeWord);
    final listens =
        attempt.where((q) => q.type == PlacementQuestionType.listen);
    // سؤال كتابة لكل مستوى، واستماع في ٣ مستويات على الأقل
    expect(typeWords.length, placementLevels.length);
    expect(listens.length, greaterThanOrEqualTo(3));
    for (final level in placementLevels) {
      expect(typeWords.where((q) => q.level == level).length, 1,
          reason: 'Exactly one typeWord question for $level');
    }
    // سؤال الاستماع: الاختيارات فيها الكلمة الهدف والمؤشر عليها
    for (final q in listens) {
      expect(q.options.length, 4);
      expect(q.options[q.correctIndex], q.targetWord);
      expect(q.isCorrectOption(q.correctIndex), isTrue);
    }
    // التصحيح بأطرافه شغال على المحاولة المخلوطة الأنواع
    expect(
        scorePlacementAttempt(attempt, List<bool>.filled(attempt.length, true)),
        'C1');
    expect(
        scorePlacementAttempt(
            attempt, List<bool>.filled(attempt.length, false)),
        'A1');
  });

  test('typed answer checking is case/space insensitive', () {
    const entry = WordEntry(
      word: 'Apple',
      level: 'A1',
      partOfSpeech: 'noun',
      definitionEn: 'A round fruit.',
      meaningAr: 'تفاحة',
      exampleEn: 'I eat an apple.',
      category: 'food',
      clues: [],
    );
    final q = typeWordQuestion(entry);
    expect(q.checkTyped('apple'), isTrue);
    expect(q.checkTyped('APPLE'), isTrue);
    expect(q.checkTyped('  Apple  '), isTrue);
    expect(q.checkTyped('banana'), isFalse);
    expect(q.checkTyped(''), isFalse);
    // سؤال اختيار من متعدد مبيقبلش إجابة مكتوبة
    expect(placementQuestions.first.checkTyped('is'), isFalse);
  });

  test('theme controller defaults to system and cycles', () async {
    final controller = ThemeController();
    await controller.load();
    expect(controller.mode, ThemeMode.system);
    await controller.cycle();
    expect(controller.mode, ThemeMode.light);
    await controller.cycle();
    expect(controller.mode, ThemeMode.dark);
    await controller.cycle();
    expect(controller.mode, ThemeMode.system);
  });

  testWidgets(
      'placement intro shows in English by default and switches to Arabic',
      (tester) async {
    final controller = LanguageController();
    await controller.load();
    expect(controller.isArabic, isFalse); // الافتراضي إنجليزي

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

    // الواجهة إنجليزية افتراضيًا
    expect(find.text('Start the test'), findsOneWidget);

    // أول مرة الاختبار إجباري: مفيش زر إلغاء
    expect(find.byIcon(Icons.close), findsNothing);

    // التبديل للعربي بيقلب نصوص الواجهة
    await controller.setLanguage(AppLanguage.ar);
    await tester.pump();
    expect(find.text('ابدأ الاختبار'), findsOneWidget);

    // بدء الاختبار بيعرض أول سؤال (محتواه إنجليزي دائمًا،
    // والأسئلة بتتختار عشوائيًا من البنك فمش بنفترض سؤال بعينه)
    await tester.tap(find.text('ابدأ الاختبار'));
    await tester.pump();
    expect(find.text('سؤال 1 من 24'), findsOneWidget);
  });

  testWidgets('retake mode shows a cancel button', (tester) async {
    final controller = LanguageController();
    await controller.load();

    var cancelled = false;
    await tester.pumpWidget(
      LanguageScope(
        controller: controller,
        child: MaterialApp(
          home: PlacementTestScreen(
            progress: UserProgress(level: 'B1'),
            onFinished: () {},
            ttsService: TtsService(),
            isRetake: true,
            onCancel: () => cancelled = true,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byIcon(Icons.close), findsOneWidget);

    // الإلغاء بيطلب تأكيد الأول
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('Cancel the test?'), findsOneWidget);
    await tester.tap(find.text('Yes, cancel'));
    await tester.pumpAndSettle();
    expect(cancelled, isTrue);
  });

  testWidgets('second question of an attempt is a type-the-word question',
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
    await tester.pump();

    // أول سؤال A1 اختيار من متعدد — نجاوب أي اختيار
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.byType(OutlinedButton).first);
    await tester.pump();
    // بنعدّي زمن التغذية الراجعة عشان نروح للسؤال اللي بعده
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump();

    // السؤال التاني (A1 برضه) سؤال كتابة: حقل نص وزر تحقق
    expect(find.text('Question 2 of 24'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Check'), findsOneWidget);
  });

  group('pronunciation matching', () {
    test('exact and case/punctuation-insensitive matches pass', () {
      expect(pronunciationMatches('Apple', 'apple'), isTrue);
      expect(pronunciationMatches(' apple! ', 'Apple'), isTrue);
      expect(pronunciationMatches('Journey.', 'journey'), isTrue);
    });

    test('target word inside a spoken phrase passes', () {
      expect(pronunciationMatches('the word is journey', 'journey'), isTrue);
    });

    test('one-letter recognizer slip passes for words of length >= 5', () {
      expect(pronunciationMatches('jorney', 'journey'), isTrue);
      expect(pronunciationMatches('apples', 'apple'), isTrue);
    });

    test('short words need an exact match', () {
      expect(pronunciationMatches('cat', 'cat'), isTrue);
      expect(pronunciationMatches('cut', 'cat'), isFalse);
    });

    test('different words and empty input fail', () {
      expect(pronunciationMatches('banana', 'journey'), isFalse);
      expect(pronunciationMatches('', 'journey'), isFalse);
      expect(pronunciationMatches('journey', ''), isFalse);
    });

    test('levenshtein basics', () {
      expect(levenshtein('abc', 'abc'), 0);
      expect(levenshtein('abc', 'abd'), 1);
      expect(levenshtein('abc', 'a'), 2);
      expect(levenshtein('', 'abc'), 3);
    });
  });

  group('word bank integrity', () {
    test('no duplicate words in the bank', () {
      final words = wordBank.map((e) => e.word).toList();
      expect(words.toSet().length, words.length);
    });

    test('all categories are from the valid set', () {
      const valid = {
        'thing',
        'place',
        'person',
        'job',
        'animal',
        'food',
        'nature',
        'feeling',
        'action',
        'body',
        'time',
        'money',
        'idea',
        'quality',
      };
      for (final e in wordBank) {
        expect(valid.contains(e.category), isTrue,
            reason: '${e.word} has invalid category ${e.category}');
      }
    });

    test('guess clues never leak the word root', () {
      // القاعدة بتاعة المراجعة: ممنوع التلميح يحتوي أصل الكلمة أو
      // مشتق مباشر منها — بنفحص الكلمات الطويلة (6+) بأصلها من غير
      // آخر حرفين (acknowledge → acknowledg...).
      for (final e in wordBank) {
        if (e.word.length < 6) continue;
        final root = e.word.substring(0, e.word.length - 2);
        for (final clue in e.clues) {
          expect(clue.toLowerCase().contains(root), isFalse,
              reason: 'clue for ${e.word} leaks its root: $clue');
        }
      }
    });

    test('bankWord finds local entries for the offline dictionary', () {
      expect(bankWord('journey')?.level, 'B1');
      expect(bankWord(' Journey ')?.word, 'journey');
      expect(bankWord('notawordatall'), isNull);
    });
  });

  group('v1.2 expanded content', () {
    test('word bank grew past 1550 with no duplicate words', () {
      expect(wordBank.length, greaterThanOrEqualTo(1550));
      final seen = <String>{};
      for (final e in wordBank) {
        expect(seen.add(e.word.toLowerCase()), isTrue,
            reason: 'duplicate word in bank: ${e.word}');
        expect(e.definitionEn.trim(), isNotEmpty);
        expect(e.meaningAr.trim(), isNotEmpty);
        expect(e.exampleEn.trim(), isNotEmpty);
        expect(e.clues, isNotEmpty);
      }
      for (final level in cefrLevels) {
        expect(wordsForLevel(level).length, greaterThanOrEqualTo(80),
            reason: 'Level $level should have 80+ words after expansion');
      }
    });

    test('placement bank has 195+ choice questions with valid answers', () {
      expect(placementQuestionBank.length, greaterThanOrEqualTo(195));
      for (final q in placementQuestionBank) {
        expect(q.options.length, 4, reason: q.question);
        expect(q.correctIndex, inInclusiveRange(0, 3));
        expect(q.options[q.correctIndex].trim(), isNotEmpty);
      }
    });

    test('phrases: 120 entries, 15 per category', () {
      expect(phrases.length, 120);
      for (final cat in phraseCategoryOrder) {
        expect(phrases.where((p) => p.category == cat).length, 15, reason: cat);
      }
    });
  });

  group('SRS store (Leitner)', () {
    test('new learned words are due immediately, review moves boxes', () async {
      final srs = SrsStore({});
      final today = DateTime(2026, 1, 10);
      await srs.syncWithLearned({'apple', 'zebra'}, now: today);
      expect(srs.dueWords({'apple', 'zebra'}, now: today),
          containsAll(['apple', 'zebra']));
      // فاكرها: صندوق 1 → مستحقة بكرة، مش النهاردة
      await srs.review('apple', true, now: today);
      expect(srs.boxOf('apple'), 1);
      expect(srs.dueWords({'apple', 'zebra'}, now: today), ['zebra']);
      expect(
          srs.dueWords({'apple', 'zebra'},
              now: today.add(const Duration(days: 1))),
          contains('apple'));
      // ناسيها: ترجع صندوق 0 ومستحقة بكرة
      await srs.review('apple', false, now: today);
      expect(srs.boxOf('apple'), 0);
      expect(srs.dueWords({'apple'}, now: today.add(const Duration(days: 1))),
          ['apple']);
    });
  });

  group('v1.4 additions', () {
    test('todaysWord is stable for a date and level all day', () {
      final d = DateTime(2026, 3, 15);
      final a = todaysWord('A1', <String>{}, date: d);
      final b = todaysWord('A1', <String>{}, date: d);
      expect(a, isNotNull);
      expect(a!.word, b!.word);
      // تعلّم كلمة النهاردة لا يغيّرها في اليوم نفسه.
      final c = todaysWord('A1', {a.word}, date: d);
      expect(c, isNotNull);
      expect(c!.word, a.word);
    });

    test('expressions: 90 entries, 60 phrasal + 30 idioms, no dupes', () {
      expect(expressions.length, 90);
      expect(expressions.where((e) => e.type == 'phrasal').length, 60);
      expect(expressions.where((e) => e.type == 'idiom').length, 30);
      final seen = <String>{};
      for (final e in expressions) {
        expect(seen.add(e.expr.toLowerCase()), isTrue,
            reason: 'duplicate expression ${e.expr}');
        expect(e.meaningAr.trim(), isNotEmpty);
        expect(e.exampleEn.trim(), isNotEmpty);
      }
    });

    test('phrases grew to 120 with health and phone categories', () {
      expect(phrases.length, 120);
      expect(phrases.where((e) => e.category == 'health').length, 15);
      expect(phrases.where((e) => e.category == 'phone').length, 15);
      expect(phraseCategoryOrder, containsAll(['health', 'phone']));
    });

    test('xpThisWeek sums only the current week', () {
      final wed = DateTime(2026, 3, 18); // أربعاء
      String key(DateTime d) =>
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      final p = UserProgress(xpLog: {
        key(DateTime(2026, 3, 16)): 30, // الاتنين — جوه الأسبوع
        key(DateTime(2026, 3, 18)): 20, // النهاردة
        key(DateTime(2026, 3, 15)): 99, // الأحد اللي فات — بره
      });
      expect(p.xpThisWeek(nowOverride: wed), 50);
    });

    test('streak increments on consecutive days, resets after a gap', () async {
      SharedPreferences.setMockInitialValues({});
      final p = UserProgress();
      final day1 = DateTime(2026, 3, 16, 10);
      await p.addReward(xpGain: 5, nowOverride: day1);
      expect(p.streak, 1);
      await p.addReward(
          xpGain: 5, nowOverride: day1.add(const Duration(hours: 3)));
      expect(p.streak, 1, reason: 'same day does not double-count');
      await p.addReward(
          xpGain: 5, nowOverride: day1.add(const Duration(days: 1)));
      expect(p.streak, 2);
      await p.addReward(
          xpGain: 5, nowOverride: day1.add(const Duration(days: 3)));
      expect(p.streak, 1, reason: 'gap resets the streak');
    });

    test('achievements unlock from progress milestones', () {
      final fresh = UserProgress();
      expect(allAchievements.where((b) => b.unlocked(fresh)), isEmpty);
      final active = UserProgress(
        xp: 600,
        learnedWords: {for (var i = 0; i < 60; i++) 'w$i'},
        streak: 5,
        bestScores: {'guess': 80},
        lastChallengeDay: '2026-03-18',
      );
      final ids =
          allAchievements.where((b) => b.unlocked(active)).map((b) => b.id);
      expect(
          ids,
          containsAll([
            'xp100',
            'xp500',
            'words10',
            'words50',
            'streak3',
            'gamer',
            'challenge1'
          ]));
      expect(ids, isNot(contains('xp1500')));
    });

    test('progress backup parse validates the envelope', () {
      expect(ProgressBackup.parse('not json'), isNull);
      expect(ProgressBackup.parse('{"app":"Other","data":{}}'), isNull);
      expect(
          ProgressBackup.parse(
              '{"app":"LingoForge","version":1,"data":{"lf_xp":42}}'),
          isNotNull);
      expect(ProgressBackup.parse('{"app":"LingoForge","data":{"unknown":1}}'),
          isNull);
    });
  });
}
