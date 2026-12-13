import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'l10n/app_language.dart';
import 'models/user_progress.dart';
import 'screens/main_shell.dart';
import 'screens/placement_test_screen.dart';
import 'widgets/mascot.dart';
import 'services/dictionary_service.dart';
import 'services/notification_service.dart';
import 'services/progress_backup.dart';
import 'services/sound_service.dart';
import 'services/srs_store.dart';
import 'services/tts_service.dart';
import 'services/progress_repository.dart';
import 'screens/lesson_path_screen.dart';

/// بنحمّل تفضيلات اللغة والمظهر قبل runApp، عشان اختيار محفوظ
/// (عربي/غامق) ميعملش وميض إنجليزي/فاتح في أول فريم.
/// قيمة فاسدة لأي تفضيل لا تمنع بدء التطبيق: بنكمل بالافتراضي
/// (إنجليزي / مظهر النظام) من غير مسح القيمة المخزنة.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final language = LanguageController();
  final theme = ThemeController();
  Future<void> safeLoad(Future<void> Function() load) async {
    try {
      await load();
    } catch (_) {
      // الافتراضي الآمن يفضل شغال؛ لا reset تلقائي لأي بيانات.
    }
  }

  await Future.wait([
    safeLoad(language.load),
    safeLoad(theme.load),
  ]);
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

  final DictionaryService _dictService = DictionaryService();
  final TtsService _ttsService = TtsService();
  UserProgress? _progress;
  SrsStore? _srs;
  bool _showPlacement = false;
  bool _placementIsRetake = false;
  bool _loadFailed = false;
  bool _showOnboarding = false;
  bool _hasRecovery = false;

  /// نصوص محلية مؤقتة ثنائية اللغة لشاشة الاسترجاع، لحد ما
  /// تتنقل لـ app_language.dart (ملكية عامل آخر).
  String _t(String en, String ar) =>
      LanguageScope.of(context).isArabic ? ar : en;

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
    try {
      final service = NotificationService();
      if (await service.isEnabled()) {
        if (!mounted) return;
        final s = LanguageScope.of(context).strings;
        await service.setEnabled(
            true, s.reminderNotifTitle, s.reminderNotifBody);
      }
    } catch (_) {
      // قيمة تذكير فاسدة أو فشل جدولة لا يكسر بدء التطبيق.
    }
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loadFailed = false);
    try {
      // كل قراءة دفاعية لوحدها؛ فساد قيمة واحدة لا يُسقط الباقي.
      final p = await UserProgress.load();
      await SoundService.instance.loadPref();
      final srs = await SrsStore.load();
      await srs.syncWithLearned(p.learnedWords);
      var onboarded = false;
      try {
        final raw = await ProgressRepository.read('lf_onboarded');
        onboarded = raw is bool ? raw : false;
      } catch (_) {
        onboarded = false;
      }
      if (!mounted) return;
      setState(() {
        _progress = p;
        _srs = srs;
        _showPlacement = false;
        _placementIsRetake = false;
        _showOnboarding = p.level == null && !onboarded;
      });
    } catch (_) {
      if (!mounted) return;
      var hasRecovery = false;
      try {
        hasRecovery = await ProgressBackup.hasRecovery();
      } catch (_) {
        hasRecovery = false;
      }
      if (!mounted) return;
      setState(() {
        _loadFailed = true;
        _hasRecovery = hasRecovery;
      });
    }
  }

  /// مسار استرجاع آمن عند فشل التحميل: استرجاع نسخة ما قبل
  /// آخر استيراد لو موجودة، من غير أي reset تلقائي.
  Future<void> _restoreRecoveryAndReload() async {
    final ok = await ProgressBackup.restoreRecovery();
    if (!mounted) return;
    if (ok) {
      await _load();
    } else {
      setState(() => _hasRecovery = false);
    }
  }

  /// An explicit fresh start preserves the previous raw record for support.
  Future<void> _continueWithDefaults() async {
    final s = LanguageScope.of(context).strings;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t('Continue with a fresh start?', 'تكمل ببداية جديدة؟')),
        content: Text(_t(
            'This starts with empty progress. A copy of the previous stored record stays on this device.',
            'ده هيبدأ بتقدّم فاضي. نسخة من السجل السابق هتفضل محفوظة على الجهاز.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.cancelAction),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(_t('Continue', 'كمّل')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (!await ProgressRepository.freshStart() || !mounted) return;
    setState(() {
      _progress = UserProgress();
      _srs = SrsStore({});
      _loadFailed = false;
      _showPlacement = false;
      _placementIsRetake = false;
      _showOnboarding = true;
    });
  }

  Future<void> _finishOnboarding({bool tryLesson = false}) async {
    final saved = await ProgressRepository.write({'lf_onboarded': true});
    if (!mounted) return;
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                _t('Could not save. Try again.', 'الحفظ ما تمّش. جرّب تاني.'))),
      );
      return;
    }
    setState(() => _showOnboarding = false);
    if (tryLesson) {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) =>
            LessonPathScreen(ttsService: _ttsService, openFirst: true),
      ));
      _refresh();
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _langController?.removeListener(_refreshReminderLanguage);
    _dictService.dispose();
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
                if (_hasRecovery) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _restoreRecoveryAndReload,
                    icon: const Icon(Icons.restore),
                    label: Text(
                        _t('Restore recovery copy', 'استرجاع نسخة الاسترجاع')),
                  ),
                ],
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _continueWithDefaults,
                  child: Text(_t(
                      'Continue with a fresh start', 'المتابعة ببداية جديدة')),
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
      return LessonWelcomeScreen(
        onTry: () => _finishOnboarding(tryLesson: true),
        onContinue: _finishOnboarding,
      );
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
    return MainShell(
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
