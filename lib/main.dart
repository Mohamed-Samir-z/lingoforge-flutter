import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'l10n/app_language.dart';
import 'data/word_bank.dart';
import 'models/user_progress.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/placement_test_screen.dart';
import 'widgets/mascot.dart';
import 'services/badges.dart';
import 'services/dictionary_service.dart';
import 'services/notification_service.dart';
import 'services/sound_service.dart';
import 'services/srs_store.dart';
import 'services/tts_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// بنحمّل تفضيلات اللغة والمظهر قبل runApp، عشان اختيار محفوظ
/// (عربي/غامق) ميعملش وميض إنجليزي/فاتح في أول فريم.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final language = LanguageController();
  final theme = ThemeController();
  await Future.wait([language.load(), theme.load()]);
  runApp(LingoForgeApp(language: language, theme: theme));
}

class LingoForgeApp extends StatefulWidget {
  final LanguageController language;
  final ThemeController theme;

  const LingoForgeApp({
    super.key,
    required this.language,
    required this.theme,
  });

  @override
  State<LingoForgeApp> createState() => _LingoForgeAppState();
}

class _LingoForgeAppState extends State<LingoForgeApp> {
  late final LanguageController _language = widget.language;
  late final ThemeController _theme = widget.theme;

  @override
  void dispose() {
    _language.dispose();
    _theme.dispose();
    super.dispose();
  }

  ThemeData _buildTheme(Brightness brightness) {
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: 'Cairo',
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF6C4CF1),
        brightness: brightness,
      ),
    );
    return base.copyWith(
      extensions: <ThemeExtension<dynamic>>[
        brightness == Brightness.dark
            ? FeedbackColors.dark
            : FeedbackColors.light,
      ],
      appBarTheme: const AppBarTheme(centerTitle: true),
      cardTheme: CardTheme(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ThemeScope(
      controller: _theme,
      child: LanguageScope(
        controller: _language,
        child: AnimatedBuilder(
          animation: Listenable.merge([_language, _theme]),
          builder: (context, _) {
            return MaterialApp(
              title: 'LingoForge',
              debugShowCheckedModeBanner: false,
              theme: _buildTheme(Brightness.light),
              darkTheme: _buildTheme(Brightness.dark),
              themeMode: _theme.mode,
              // اتجاه الواجهة بيتبع لغة الواجهة: عربي = RTL، إنجليزي = LTR.
              // محتوى التعلّم (الكلمات والأسئلة) بيتلبس اتجاهه جوه شاشاته.
              builder: (context, child) {
                return Directionality(
                  textDirection: _language.isArabic
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  child: child ?? const SizedBox.shrink(),
                );
              },
              home: const RootScreen(),
            );
          },
        ),
      ),
    );
  }
}

/// الشاشة الجذر: بتحمّل تقدّم المستخدم، ولو لسه معملش اختبار
/// تحديد المستوى بتوديه للاختبار الأول (إجباري، من غير إلغاء)،
/// وبعدين للرئيسية. إعادة الاختبار من الرئيسية اختيارية وليها إلغاء.
class RootScreen extends StatefulWidget {
  const RootScreen({super.key});

  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> {
  LanguageController? _langController;
  bool _badgeChecked = false;

  final DictionaryService _dictService = DictionaryService();
  final TtsService _ttsService = TtsService();
  UserProgress? _progress;
  SrsStore? _srs;
  bool _showPlacement = false;
  bool _placementIsRetake = false;
  bool _loadFailed = false;
  bool _showOnboarding = false;

  @override
  void initState() {
    super.initState();
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _langController = LanguageScope.of(context);
      _langController!.addListener(_refreshReminderLanguage);
      _refreshReminderLanguage();
    });
  }

  /// الإشعار اليومي بيتجدول من جديد بلغة الواجهة الحالية لو
  /// التذكير مفعّل — عشان تغيير اللغة ميخلّيش الإشعار بلغة قديمة.
  Future<void> _refreshReminderLanguage() async {
    final service = NotificationService();
    if (await service.isEnabled()) {
      if (!mounted) return;
      final s = LanguageScope.of(context).strings;
      await service.setEnabled(true, s.reminderNotifTitle, s.reminderNotifBody);
    }
  }

  /// احتفال بسيط بأي شارة إنجاز اتفتحت من آخر مرة.
  Future<void> _checkBadges(UserProgress p) async {
    if (_badgeChecked) return;
    _badgeChecked = true;
    final fresh = await BadgeTracker.newlyUnlocked(p);
    if (fresh.isEmpty || !mounted) return;
    SoundService.instance.levelUp();
    final lang = LanguageScope.of(context);
    final s = lang.strings;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.badgesTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final b in fresh)
              ListTile(
                leading: Icon(b.icon,
                    color: Theme.of(ctx).colorScheme.primary, size: 32),
                title: Text(b.title(lang.isArabic),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(b.desc(lang.isArabic)),
              ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(s.gotIt),
          ),
        ],
      ),
    );
  }

  Future<void> _load() async {
    setState(() => _loadFailed = false);
    try {
      final p = await UserProgress.load();
      await SoundService.instance.loadPref();
      final srs = await SrsStore.load();
      await srs.syncWithLearned(p.learnedWords);
      final prefs = await SharedPreferences.getInstance();
      final onboarded = prefs.getBool('lf_onboarded') ?? false;
      if (!mounted) return;
      _syncWidgetWord(p);
      _checkBadges(p);
      setState(() {
        _progress = p;
        _srs = srs;
        _showPlacement = p.level == null;
        _placementIsRetake = false;
        _showOnboarding = p.level == null && !onboarded;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadFailed = true);
    }
  }

  Future<void> _finishOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('lf_onboarded', true);
    if (!mounted) return;
    setState(() => _showOnboarding = false);
  }

/// بيحفظ كلمة النهاردة في تفضيلات مشتركة بيقراها ويدجت
  /// الشاشة الرئيسية (أندرويد) عشان يعرضها بره التطبيق.
  Future<void> _syncWidgetWord(UserProgress p) async {
    try {
      final level = p.level;
      if (level == null) return;
      final entry = todaysWord(level, p.learnedWords);
      if (entry == null) return;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          'lf_widget_word', '${entry.word} — ${entry.meaningAr}');
    } catch (_) {
      // الودجت اختياري — أي فشل بيعدي بصمت
    }
  }

  void _refresh() {
    final p = _progress;
    if (p != null) _syncWidgetWord(p);
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _langController?.removeListener(_refreshReminderLanguage);
    _ttsService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    if (_loadFailed) {
      final s = LanguageScope.of(context).strings;
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LingoMascot(mood: MascotMood.sad, size: 90),
                const SizedBox(height: 16),
                Text(s.loadError, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                  label: Text(s.retry),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (progress == null || _srs == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_showOnboarding) {
      return OnboardingScreen(onDone: _finishOnboarding);
    }
    if (_showPlacement) {
      return PlacementTestScreen(
        progress: progress,
        ttsService: _ttsService,
        isRetake: _placementIsRetake,
        onFinished: () {
          setState(() => _showPlacement = false);
        },
        onCancel: () {
          // إلغاء الإعادة: بنرجع للرئيسية والمستوى المحفوظ زي ما هو
          setState(() => _showPlacement = false);
        },
      );
    }
    return HomeScreen(
      progress: progress,
      dictService: _dictService,
      ttsService: _ttsService,
      srsStore: _srs!,
      onProgressChanged: _refresh,
      onImported: _load,
      onRetakePlacement: () => setState(() {
        _placementIsRetake = true;
        _showPlacement = true;
      }),
    );
  }
}
