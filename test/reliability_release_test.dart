import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingoforge_flutter/app_theme.dart';
import 'package:lingoforge_flutter/l10n/app_language.dart';
import 'package:lingoforge_flutter/main.dart';
import 'package:lingoforge_flutter/models/user_progress.dart';
import 'package:lingoforge_flutter/screens/daily_challenge_screen.dart';
import 'package:lingoforge_flutter/screens/lesson_path_screen.dart';
import 'package:lingoforge_flutter/screens/speed_game_screen.dart';
import 'package:lingoforge_flutter/services/progress_backup.dart';
import 'package:lingoforge_flutter/services/progress_repository.dart';
import 'package:lingoforge_flutter/services/tts_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TrackedProgress extends UserProgress {
  _TrackedProgress() : super(level: 'A1');
  int finishes = 0;
  @override
  Future<bool> recordBestScore(String game, int score) {
    finishes++;
    return super.recordBestScore(game, score);
  }
}

Widget framed(Widget screen, {double scale = 1, LanguageController? lang}) =>
    LanguageScope(
        controller: lang ?? LanguageController(),
        child: MaterialApp(
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                    disableAnimations: true,
                    textScaler: TextScaler.linear(scale)),
                child: child!),
            home: screen));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets('Speed keeps ticking across a question then finishes once',
      (t) async {
    final p = _TrackedProgress();
    await t.pumpWidget(framed(SpeedGameScreen(
        progress: p, ttsService: TtsService(), onProgressChanged: () {})));
    final buttons = find.byWidgetPredicate((w) => w is FilledButton);
    await t.tap(buttons.first);
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    expect(find.text('58 sec'), findsOneWidget);
    final first = t
        .widgetList<Text>(
            find.descendant(of: buttons, matching: find.byType(Text)))
        .map((w) => w.data)
        .toList();
    await t.tap(buttons.first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 450));
    await t.pump(const Duration(milliseconds: 650));
    final second = t
        .widgetList<Text>(
            find.descendant(of: buttons, matching: find.byType(Text)))
        .map((w) => w.data)
        .toList();
    expect(second, isNot(equals(first)));
    expect(find.text('57 sec'), findsOneWidget);
    await t.pump(const Duration(seconds: 58));
    await t.pump();
    expect(p.finishes, 1);
    expect(find.textContaining('correctly in 60 seconds'), findsOneWidget);
    await t.pump(const Duration(seconds: 10));
    expect(p.finishes, 1);
  });

  for (final ar in [false, true]) {
    testWidgets(
        'Daily options and next scroll into view at 320x568 150%, ar=$ar',
        (t) async {
      await t.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final lang = LanguageController();
      if (ar) await lang.setLanguage(AppLanguage.ar);
      await t.pumpWidget(framed(
          DailyChallengeScreen(
              progress: UserProgress(level: 'A1'),
              ttsService: TtsService(),
              onProgressChanged: () {}),
          scale: 1.5,
          lang: lang));
      final option = find.byType(OutlinedButton).first;
      await t.ensureVisible(option);
      await t.tap(option);
      await t.pump();
      final next = find.byType(FilledButton).last;
      await t.drag(find.byType(ListView), const Offset(0, -260));
      await t.pumpAndSettle();
      await t.tap(next.hitTestable());
      await t.pump();
      await t.drag(find.byType(ListView), const Offset(0, 360));
      await t.pumpAndSettle();
      expect(find.text(lang.strings.challengeQ(2)), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets(
      'First launch switches to Arabic and opens the first lesson without a test',
      (t) async {
    await t.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final lang = LanguageController();
    await t.pumpWidget(LingoForgeApp(language: lang, theme: ThemeController()));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('عربي'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('جرّب درس'), findsOneWidget);
    await t.ensureVisible(find.text('جرّب درس'));
    await t.tap(find.text('جرّب درس'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 180));
    }
    expect(find.text('عرّف نفسك'), findsOneWidget);
    expect(find.text('الهدف'), findsOneWidget);
    expect(find.text('اختبار تحديد المستوى'), findsNothing);
    expect((await ProgressRepository.readAll())['lf_level'], isNull);
    expect(t.takeException(), isNull);
  });

  test('Three lessons have a unique correct answer and durable review dates',
      () async {
    final start = DateTime(2026, 12, 13);
    for (final unit in lessonUnits) {
      expect(unit.options.toSet().length, unit.options.length);
      expect(unit.options[unit.answer], isNotEmpty);
      expect(unit.audio, isNotEmpty);
      expect(await LessonReviewStore.complete(unit, now: start), isTrue);
    }
    var cards = await LessonReviewStore.load();
    expect(cards.keys.toSet(), {'intro', 'directions', 'food'});
    expect(LessonReviewStore.isDue(cards['food'], start), isFalse);
    expect(
        LessonReviewStore.isDue(cards['food'], DateTime(2026, 12, 14)), isTrue);
    expect(
        await LessonReviewStore.complete(lessonUnits.last,
            now: DateTime(2026, 12, 14)),
        isTrue);
    cards = await LessonReviewStore.load();
    expect(cards['food'], {'b': 2, 'd': '2026-12-16'});
    expect(ProgressBackup.validate(await ProgressBackup.exportJson()).isValid,
        isTrue);
  });

  test('Serialized repository migration has a single committed record',
      () async {
    SharedPreferences.setMockInitialValues({'lf_level': 'B1', 'lf_xp': 42});
    await Future.wait([
      ProgressRepository.write({'lf_xp': 100}),
      ProgressRepository.write({'lf_ui_language': 'ar'})
    ]);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('lf_xp'), 42,
        reason: 'Legacy key must not be overwritten.');
    expect(prefs.getString(ProgressRepository.storageKey), isNotNull);
    expect((await UserProgress.load()).xp, 100);
    expect(await ProgressRepository.read('lf_ui_language'), 'ar');
  });

  test('A corrupt record is not silently replaced by legacy progress',
      () async {
    SharedPreferences.setMockInitialValues(
        {ProgressRepository.storageKey: 'bad', 'lf_xp': 42});
    await expectLater(UserProgress.load(), throwsFormatException);
    expect(await ProgressRepository.write({'lf_xp': 2}), isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(ProgressRepository.storageKey), 'bad');
    expect(await ProgressRepository.freshStart(), isTrue);
    expect((await UserProgress.load()).xp, 0);
    expect(prefs.getString(ProgressRepository.storageKey),
        contains('previousRaw'));
  });
}
