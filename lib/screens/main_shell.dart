import 'package:flutter/material.dart';

import '../l10n/app_language.dart';
import '../models/user_progress.dart';
import '../services/dictionary_service.dart';
import '../services/srs_store.dart';
import '../services/tts_service.dart';
import 'games_screen.dart';
import 'home_screen.dart';
import 'learn_screen.dart';
import 'stats_screen.dart';

/// الهيكل الرئيسي بعد تحديد المستوى: شريط تنقّل سفلي بأربعة
/// تبويبات — الرئيسية، اتعلّم، الألعاب، تقدّمي — وكل تبويب
/// محتفظ بحالته بـ IndexedStack.
class MainShell extends StatefulWidget {
  final UserProgress progress;
  final DictionaryService dictService;
  final TtsService ttsService;
  final SrsStore srsStore;
  final VoidCallback onProgressChanged;
  final VoidCallback onRetakePlacement;
  final VoidCallback onImported;

  const MainShell({
    super.key,
    required this.progress,
    required this.dictService,
    required this.ttsService,
    required this.srsStore,
    required this.onProgressChanged,
    required this.onRetakePlacement,
    required this.onImported,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  // التبويبات بتتبني أول مرة تتفتح بس (أداء بدء أخف)،
  // وبعدها حالتها بتفضل محفوظة في IndexedStack.
  final Set<int> _visited = {0};

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final tabs = [
      HomeScreen(
        progress: widget.progress,
        dictService: widget.dictService,
        ttsService: widget.ttsService,
        srsStore: widget.srsStore,
        onProgressChanged: widget.onProgressChanged,
        onRetakePlacement: widget.onRetakePlacement,
        onImported: widget.onImported,
      ),
      LearnScreen(
        progress: widget.progress,
        dictService: widget.dictService,
        ttsService: widget.ttsService,
        srsStore: widget.srsStore,
        onProgressChanged: widget.onProgressChanged,
      ),
      GamesScreen(
        progress: widget.progress,
        dictService: widget.dictService,
        ttsService: widget.ttsService,
        onProgressChanged: widget.onProgressChanged,
      ),
      StatsScreen(progress: widget.progress),
    ];
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          for (var i = 0; i < tabs.length; i++)
            if (_visited.contains(i))
              // أنيميشن التبويبات المخفية (لينجو مثلًا) بتقف.
              TickerMode(enabled: i == _index, child: tabs[i])
            else
              const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) {
          setState(() {
            _index = i;
            _visited.add(i);
          });
          widget.onProgressChanged();
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: s.navHome,
            tooltip: s.navHome,
          ),
          NavigationDestination(
            icon: const Icon(Icons.menu_book_outlined),
            selectedIcon: const Icon(Icons.menu_book),
            label: s.navLearn,
            tooltip: s.navLearn,
          ),
          NavigationDestination(
            icon: const Icon(Icons.sports_esports_outlined),
            selectedIcon: const Icon(Icons.sports_esports),
            label: s.navGames,
            tooltip: s.navGames,
          ),
          NavigationDestination(
            icon: const Icon(Icons.bar_chart_outlined),
            selectedIcon: const Icon(Icons.bar_chart),
            label: s.navProgress,
            tooltip: s.navProgress,
          ),
        ],
      ),
    );
  }
}
