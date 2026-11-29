import 'package:flutter/material.dart';

import 'l10n/app_language.dart';
import 'models/user_progress.dart';
import 'screens/home_screen.dart';
import 'screens/placement_test_screen.dart';
import 'services/dictionary_service.dart';
import 'services/tts_service.dart';

void main() {
  runApp(const LingoForgeApp());
}

class LingoForgeApp extends StatefulWidget {
  const LingoForgeApp({super.key});

  @override
  State<LingoForgeApp> createState() => _LingoForgeAppState();
}

class _LingoForgeAppState extends State<LingoForgeApp> {
  final LanguageController _language = LanguageController();

  @override
  void initState() {
    super.initState();
    _language.load();
  }

  @override
  void dispose() {
    _language.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF1565C0),
        brightness: Brightness.light,
      ),
    );
    return LanguageScope(
      controller: _language,
      child: AnimatedBuilder(
        animation: _language,
        builder: (context, _) {
          return MaterialApp(
            title: 'LingoForge',
            debugShowCheckedModeBanner: false,
            theme: base.copyWith(
              appBarTheme: const AppBarTheme(centerTitle: true),
              cardTheme: CardTheme(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              filledButtonTheme: FilledButtonThemeData(
                style: FilledButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            // اتجاه الواجهة بيتبع لغة الواجهة: عربي = RTL، إنجليزي = LTR.
            // محتوى التعلّم (الكلمات والأسئلة) بيتلبس اتجاهه جوه شاشاته.
            builder: (context, child) {
              return Directionality(
                textDirection:
                    _language.isArabic ? TextDirection.rtl : TextDirection.ltr,
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: const RootScreen(),
          );
        },
      ),
    );
  }
}

/// الشاشة الجذر: بتحمّل تقدّم المستخدم، ولو لسه معملش اختبار
/// تحديد المستوى بتوديه للاختبار الأول، وبعدين للرئيسية.
class RootScreen extends StatefulWidget {
  const RootScreen({super.key});

  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> {
  final DictionaryService _dictService = DictionaryService();
  final TtsService _ttsService = TtsService();
  UserProgress? _progress;
  bool _showPlacement = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await UserProgress.load();
    if (!mounted) return;
    setState(() {
      _progress = p;
      _showPlacement = p.level == null;
    });
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ttsService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    if (progress == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_showPlacement) {
      return PlacementTestScreen(
        progress: progress,
        onFinished: () {
          setState(() => _showPlacement = false);
        },
      );
    }
    return HomeScreen(
      progress: progress,
      dictService: _dictService,
      ttsService: _ttsService,
      onProgressChanged: _refresh,
      onRetakePlacement: () => setState(() => _showPlacement = true),
    );
  }
}
