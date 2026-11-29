import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lingoforge_flutter/data/placement_test.dart';
import 'package:lingoforge_flutter/data/word_bank.dart';
import 'package:lingoforge_flutter/l10n/app_language.dart';
import 'package:lingoforge_flutter/models/user_progress.dart';
import 'package:lingoforge_flutter/screens/placement_test_screen.dart';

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

  test('placement scoring maps answers to a level', () {
    final allWrong = List<bool>.filled(placementQuestions.length, false);
    expect(scorePlacementTest(allWrong), 'A1');
    final allRight = List<bool>.filled(placementQuestions.length, true);
    expect(scorePlacementTest(allRight), 'C1');
  });

  testWidgets('placement intro shows in English by default and switches to Arabic',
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
          ),
        ),
      ),
    );
    await tester.pump();

    // الواجهة إنجليزية افتراضيًا
    expect(find.text('Start the test'), findsOneWidget);

    // التبديل للعربي بيقلب نصوص الواجهة
    await controller.setLanguage(AppLanguage.ar);
    await tester.pump();
    expect(find.text('ابدأ الاختبار'), findsOneWidget);

    // بدء الاختبار بيعرض أول سؤال (محتواه إنجليزي دائمًا)
    await tester.tap(find.text('ابدأ الاختبار'));
    await tester.pump();
    expect(find.text('سؤال 1 من 18'), findsOneWidget);
    expect(find.text('She ___ a teacher.'), findsOneWidget);
  });
}
