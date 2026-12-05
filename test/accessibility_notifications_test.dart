import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingoforge_flutter/data/phrases.dart';
import 'package:lingoforge_flutter/l10n/app_language.dart';
import 'package:lingoforge_flutter/screens/onboarding_screen.dart';
import 'package:lingoforge_flutter/screens/phrases_screen.dart';
import 'package:lingoforge_flutter/services/notification_service.dart';
import 'package:lingoforge_flutter/services/sound_service.dart';
import 'package:lingoforge_flutter/services/tts_service.dart';
import 'package:lingoforge_flutter/widgets/confetti.dart';
import 'package:lingoforge_flutter/widgets/feature_tiles.dart';
import 'package:lingoforge_flutter/widgets/hangman_figure.dart';
import 'package:lingoforge_flutter/widgets/mascot.dart';
import 'package:lingoforge_flutter/widgets/motion.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget child, {bool reduceMotion = false, double textScale = 1}) {
  return LanguageScope(
    controller: LanguageController(),
    child: MaterialApp(
      builder: (context, inner) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduceMotion,
          textScaler: TextScaler.linear(textScale),
        ),
        child: inner!,
      ),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  group('Notification scheduling/status logic', () {
    test('next reminder is today 19:00 before, tomorrow after', () {
      expect(
        NotificationService.nextReminderTime(DateTime(2026, 12, 5, 18, 59)),
        DateTime(2026, 12, 5, 19),
      );
      expect(
        NotificationService.nextReminderTime(DateTime(2026, 12, 5, 19)),
        DateTime(2026, 12, 6, 19),
      );
      expect(
        NotificationService.nextReminderTime(DateTime(2026, 12, 31, 20)),
        DateTime(2027, 1, 1, 19),
      );
    });

    test('zone inference: Egypt abbreviation, fractional, whole hours', () {
      expect(
        NotificationService.zoneNameFor(
            offset: const Duration(hours: 2), abbreviation: 'EET'),
        'Africa/Cairo',
      );
      expect(
        NotificationService.zoneNameFor(
            offset: const Duration(hours: 3), abbreviation: 'EEST'),
        'Africa/Cairo',
      );
      expect(
        NotificationService.zoneNameFor(
            offset: const Duration(hours: 5, minutes: 30)),
        'Asia/Kolkata',
      );
      expect(
        NotificationService.zoneNameFor(
            offset: const Duration(hours: 5, minutes: 45)),
        'Asia/Kathmandu',
      );
      expect(
        NotificationService.zoneNameFor(offset: const Duration(hours: -5)),
        'Etc/GMT+5',
      );
      expect(
        NotificationService.zoneNameFor(offset: Duration.zero),
        'UTC',
      );
      // IST ملتبسة: لا تُربط بالهند إلا مع +5:30.
      expect(
        NotificationService.zoneNameFor(
            offset: const Duration(hours: 1), abbreviation: 'IST'),
        'Etc/GMT-1',
      );
    });

    test('status distinguishes denied vs schedule failure vs off', () {
      expect(
        NotificationService.statusFor(
            preferenceOn: false, permissionGranted: false, scheduled: false),
        ReminderStatus.disabled,
      );
      expect(
        NotificationService.statusFor(
            preferenceOn: true, permissionGranted: false, scheduled: true),
        ReminderStatus.permissionDenied,
      );
      expect(
        NotificationService.statusFor(
            preferenceOn: true, permissionGranted: true, scheduled: false),
        ReminderStatus.scheduleFailed,
      );
      expect(
        NotificationService.statusFor(
            preferenceOn: true, permissionGranted: true, scheduled: true),
        ReminderStatus.enabled,
      );
    });
  });

  group('TTS result logic', () {
    test('platform return values map to explicit results', () {
      expect(TtsService.resultForSpeakReturn(1), TtsResult.spoken);
      expect(TtsService.resultForSpeakReturn(true), TtsResult.spoken);
      expect(TtsService.resultForSpeakReturn(0), TtsResult.failed);
      expect(TtsService.resultForSpeakReturn(null), TtsResult.failed);
    });

    test('voice selection prefers en-US, then any English', () {
      expect(
        TtsService.selectVoice([
          {'name': 'British', 'locale': 'en-GB'},
          {'name': 'American', 'locale': 'en_US'},
        ]),
        {'name': 'American', 'locale': 'en_US'},
      );
      expect(
        TtsService.selectVoice([
          {'name': 'French', 'locale': 'fr-FR'},
        ]),
        isNull,
      );
      expect(TtsService.selectVoice('garbage'), isNull);
    });

    test('empty text and disposed service return explicit results', () async {
      final tts = TtsService();
      expect(await tts.speak('   '), TtsResult.emptyText);
      expect(await tts.pronounce(''), TtsResult.emptyText);
      tts.dispose();
      expect(await tts.speak('hello'), TtsResult.disposed);
      expect(tts.lastResult, TtsResult.disposed);
    });
  });

  test('sound preference loads and dispose is safe', () async {
    SharedPreferences.setMockInitialValues({'lf_sound_on': false});
    await SoundService.instance.loadPref();
    expect(SoundService.instance.enabled, isFalse);
    await SoundService.instance.dispose();
    await SoundService.instance.setEnabled(false);
    expect(SoundService.instance.enabled, isFalse);
  });

  testWidgets('reduced motion: no repeating animations, content visible',
      (tester) async {
    await tester.pumpWidget(_app(
      const SingleChildScrollView(
        child: Column(
          children: [
            EntranceFade(child: Text('entrance')),
            FloatingMascot(child: LingoMascot(mood: MascotMood.happy)),
            ConfettiCelebration(child: Text('celebration')),
            HangmanFigure(wrongGuesses: 2),
            FeedbackBadge(correct: true),
          ],
        ),
      ),
      reduceMotion: true,
    ));
    // لو فيه أنيميشن متكرر شغال، pumpAndSettle هيعلّق/يفشل.
    await tester.pumpAndSettle();
    expect(find.text('entrance'), findsOneWidget);
    expect(find.text('celebration'), findsOneWidget);
    final opacity = tester.widget<Opacity>(
      find.descendant(
          of: find.byType(EntranceFade), matching: find.byType(Opacity)),
    );
    expect(opacity.opacity, 1);
  });

  testWidgets('semantics labels for mascot, hangman and feature tile',
      (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(_app(
      Column(
        children: [
          const LingoMascot(mood: MascotMood.happy),
          const HangmanFigure(wrongGuesses: 3, maxGuesses: 6),
          FeatureTile(
            icon: Icons.games,
            title: 'Games',
            subtitle: 'Eight games',
            onTap: () => taps++,
          ),
        ],
      ),
    ));
    expect(find.bySemanticsLabel('Lingo the owl, happy'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Hangman figure: 3 of 6 wrong guesses'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Games. Eight games'), findsOneWidget);
    // الكارت كله قابل للضغط وهدف لمسه >= 48dp.
    expect(tester.getSize(find.byType(FeatureTile)).height,
        greaterThanOrEqualTo(48));
    await tester.tap(find.byType(FeatureTile));
    expect(taps, 1);
    handle.dispose();
  });

  testWidgets('RTL labels and large text scaling without overflow',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          children: [
            LingoMascot(mood: MascotMood.sleepy),
            SectionTitle(title: 'اتعلّم'),
          ],
        ),
      ),
      reduceMotion: true,
      textScale: 2,
    ));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('لينجو البومة، نعسان'), findsOneWidget);
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('onboarding: eight games, slide semantics, text scaling',
      (tester) async {
    final handle = tester.ensureSemantics();
    var done = false;
    await tester.pumpWidget(LanguageScope(
      controller: LanguageController(),
      child: MaterialApp(
        builder: (context, inner) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: true,
            textScaler: const TextScaler.linear(1.6),
          ),
          child: inner!,
        ),
        home: OnboardingScreen(onDone: () => done = true),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Slide 1 of 3'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Eight games'), findsOneWidget);
    expect(find.textContaining('Five games'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text("Let's go"));
    expect(done, isTrue);
    handle.dispose();
  });

  testWidgets('phrases: listen tooltip names the phrase, 48dp target',
      (tester) async {
    await tester.pumpWidget(_app(PhrasesScreen(ttsService: TtsService())));
    await tester.pumpAndSettle();
    final first =
        phrases.firstWhere((p) => p.category == phraseCategoryOrder.first);
    final button = find.byTooltip('Listen: ${first.en}');
    expect(button, findsWidgets);
    final iconButton =
        find.ancestor(of: button.first, matching: find.byType(IconButton));
    expect(tester.getSize(iconButton).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(iconButton).width, greaterThanOrEqualTo(48));
    // تفكيك الشاشة بيوقف النطق من غير انهيار.
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}
