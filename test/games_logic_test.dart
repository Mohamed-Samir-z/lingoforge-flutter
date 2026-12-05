import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lingoforge_flutter/data/word_bank.dart';
import 'package:lingoforge_flutter/models/word_entry.dart';
import 'package:lingoforge_flutter/utils/game_logic.dart';
import 'package:lingoforge_flutter/utils/pronunciation.dart';

WordEntry entry(
  String word,
  String meaning, {
  String level = 'A1',
  String pos = 'noun',
  String category = 'thing',
  String example = '',
  String? definition,
}) {
  return WordEntry(
    word: word,
    level: level,
    partOfSpeech: pos,
    definitionEn: definition ?? 'Definition of $word.',
    meaningAr: meaning,
    exampleEn: example.isEmpty ? 'I see a $word.' : example,
    category: category,
    clues: const [],
  );
}

void main() {
  group('unique options', () {
    test('meaning options never repeat target meaning or alternatives', () {
      final target = entry('water', 'مية / ماء', category: 'food');
      final pool = [
        target,
        entry('sea', 'ماء', category: 'nature'),
        entry('juice', 'عصير', category: 'food'),
        entry('milk', 'لبن / حليب', category: 'food'),
        entry('bread', 'عيش / خبز', category: 'food'),
        entry('tea', 'شاي', category: 'food'),
      ];
      for (var seed = 0; seed < 30; seed++) {
        final options = buildMeaningOptions(target, pool, random: Random(seed));
        expect(options.length, 4);
        expect(options.toSet().length, 4, reason: 'seed $seed');
        expect(options.where((o) => o == target.meaningAr).length, 1);
        expect(options, isNot(contains('ماء')),
            reason: 'shared alternative is a semantic duplicate');
      }
    });

    test('word options are unique and exclude same meaning/definition', () {
      final target =
          entry('big', 'كبير', pos: 'adjective', category: 'quality');
      final pool = [
        target,
        entry('large', 'كبير', pos: 'adjective', category: 'quality'),
        entry('huge', 'ضخم',
            pos: 'adjective',
            category: 'quality',
            definition: target.definitionEn),
        entry('small', 'صغير', pos: 'adjective', category: 'quality'),
        entry('tall', 'طويل', pos: 'adjective', category: 'quality'),
        entry('fast', 'سريع', pos: 'adjective', category: 'quality'),
      ];
      final options = buildWordOptions(target, pool, random: Random(3));
      expect(options.map((e) => e.word).toSet().length, 4);
      expect(options.map((e) => e.word), contains('big'));
      expect(options.map((e) => e.word), isNot(contains('large')));
      expect(options.map((e) => e.word), isNot(contains('huge')));
    });

    test('distractors prefer same category/POS/level', () {
      final target = entry('cat', 'قطة', category: 'animal');
      final pool = [
        target,
        entry('dog', 'كلب', category: 'animal'),
        entry('bird', 'عصفور', category: 'animal'),
        entry('fish', 'سمكة', category: 'animal'),
        entry('idea', 'فكرة', level: 'C1', category: 'idea'),
        entry('run', 'يجري', level: 'C1', pos: 'verb', category: 'action'),
      ];
      final picked = pickDistractorEntries(target, pool, random: Random(1));
      expect(picked.map((e) => e.category).toSet(), {'animal'});
    });

    test('fallback pool is used when primary pool is too small', () {
      final target = entry('cat', 'قطة', category: 'animal');
      final options = buildMeaningOptions(
        target,
        [target],
        random: Random(1),
        fallbackPool: wordBank,
      );
      expect(options.length, 4);
      expect(options.toSet().length, 4);
    });

    test('real word bank: meaning options unique for sampled targets', () {
      final rnd = Random(42);
      for (var i = 0; i < 200; i++) {
        final target = wordBank[rnd.nextInt(wordBank.length)];
        final options = buildMeaningOptions(target, wordBank,
            random: Random(i), fallbackPool: wordBank);
        expect(options.length, 4);
        final normalized = options.map(normalizeOptionText).toSet();
        expect(normalized.length, 4, reason: target.word);
        expect(options.where((o) => o == target.meaningAr).length, 1,
            reason: target.word);
      }
    });
  });

  group('sentence blank', () {
    test('hides whole inflected token, never ______s', () {
      final eye =
          entry('eye', 'عين', category: 'body', example: 'She has brown eyes.');
      final blank = sentenceBlankFor(eye)!;
      expect(blank.blanked, 'She has brown ______.');
      expect(blank.answerForm, 'eyes');
      expect(blank.isAccepted('eyes', 'eye'), isTrue);
      expect(blank.isAccepted('eye', 'eye'), isTrue);
      expect(blank.isAccepted('ear', 'eye'), isFalse);
    });

    test('past and ing forms are hidden as whole tokens', () {
      final decide = entry('decide', 'يقرر',
          pos: 'verb', example: 'We decided to stay at home.');
      expect(sentenceBlankFor(decide)!.blanked, 'We ______ to stay at home.');
      final cheat = entry('cheat', 'يغش',
          pos: 'verb', example: 'He was caught cheating in the exam.');
      expect(sentenceBlankFor(cheat)!.answerForm, 'cheating');
    });

    test('substring inside another word is not hidden', () {
      final cat = entry('cat', 'قطة',
          category: 'animal', example: 'Please catch the ball.');
      expect(sentenceBlankFor(cat), isNull);
    });

    test('sentence options include displayed form and unique distractors', () {
      final eye =
          entry('eye', 'عين', category: 'body', example: 'She has brown eyes.');
      final pool = [
        eye,
        entry('ear', 'أذن', category: 'body'),
        entry('hand', 'إيد', category: 'body'),
        entry('leg', 'رجل', category: 'body'),
        entry('nose', 'مناخير', category: 'body'),
      ];
      final options = buildSentenceOptions(eye, sentenceBlankFor(eye)!, pool,
          random: Random(5));
      expect(options.length, 4);
      expect(options.toSet().length, 4);
      expect(options, contains('eyes'));
      // المشتتات مصروفة بنفس النوع (جمع) لاتساق نحوي.
      expect(options.where((o) => o.endsWith('s')).length, 4);
    });
  });

  group('scramble', () {
    test('visible scrambled text differs from word, incl. repeated letters',
        () {
      for (final word in ['letter', 'banana', 'book', 'apple', 'committee']) {
        for (var seed = 0; seed < 50; seed++) {
          final order = scrambleOrder(word, random: Random(seed));
          final visible = order.map((i) => word[i]).join();
          expect(visible, isNot(word), reason: '$word seed $seed');
          expect(visible.split('')..sort(), word.split('')..sort());
        }
      }
    });

    test('reward decreases with wrong attempts but never to zero', () {
      expect(scrambleReward(0).xp, 10);
      expect(scrambleReward(1).xp, 7);
      expect(scrambleReward(2).xp, 5);
      expect(scrambleReward(3).xp, 3);
      expect(scrambleReward(99).xp, 3);
      expect(scrambleReward(1).score, lessThan(scrambleReward(0).score));
    });
  });

  group('scoring fairness', () {
    test('true/false reward is small (50/50 guess)', () {
      final reward = trueFalseReward();
      expect(reward.xp, lessThanOrEqualTo(2));
      expect(reward.points, 1);
    });

    test('guess typed answer earns more than multiple choice', () {
      expect(guessReward(typed: true).xp,
          greaterThan(guessReward(typed: false).xp));
    });

    test('hangman best score is a session score, fewer mistakes is better', () {
      final perfect = hangmanSessionScore(
          won: true, mistakes: 0, maxMistakes: 6, wordLength: 5);
      final sloppy = hangmanSessionScore(
          won: true, mistakes: 5, maxMistakes: 6, wordLength: 5);
      expect(perfect, greaterThan(sloppy));
      // فوق مقياس عدّاد الفوز التراكمي القديم عادةً، فبيستبدله طبيعيًا.
      expect(sloppy, greaterThan(100));
      expect(
          hangmanSessionScore(
              won: false, mistakes: 6, maxMistakes: 6, wordLength: 5),
          0);
      expect(hangmanReward(0).xp, greaterThan(hangmanReward(5).xp));
      expect(hangmanReward(6).xp, greaterThanOrEqualTo(8));
    });
  });

  group('double-submit guard', () {
    test('second rapid acquire is rejected until cooldown passes', () {
      final guard = ActionGuard();
      final t0 = DateTime(2026, 12, 5, 12);
      expect(guard.tryAcquire(now: t0), isTrue);
      expect(guard.tryAcquire(now: t0.add(const Duration(milliseconds: 50))),
          isFalse);
      expect(guard.tryAcquire(now: t0.add(const Duration(milliseconds: 500))),
          isTrue);
    });
  });

  group('review session', () {
    test('daily review session is capped, rest stays due', () {
      final due = List<String>.generate(35, (i) => 'w$i');
      expect(reviewSessionWords(due).length, 20);
      expect(reviewSessionWords(due).first, 'w0');
      expect(reviewSessionWords(['a', 'b']).length, 2);
    });
  });

  group('pronunciation stale token', () {
    test('old attempt result is rejected after moving to a new word', () {
      final session = PronunciationSession();
      final oldToken = session.begin('apple');
      expect(session.isCurrent(oldToken, 'apple'), isTrue);
      final newToken = session.begin('banana');
      expect(session.isCurrent(oldToken, 'apple'), isFalse);
      expect(session.isCurrent(newToken, 'apple'), isFalse);
      expect(session.isCurrent(newToken, 'banana'), isTrue);
      session.invalidate();
      expect(session.isCurrent(newToken, 'banana'), isFalse);
    });
  });
}
