import 'package:flutter/material.dart';

import '../l10n/app_language.dart';
import '../models/user_progress.dart';
import '../services/dictionary_service.dart';
import '../services/srs_store.dart';
import '../services/tts_service.dart';
import '../widgets/app_background.dart';
import '../widgets/feature_tiles.dart';
import 'daily_challenge_screen.dart';
import 'lesson_path_screen.dart';
import 'dictionary_screen.dart';
import 'expressions_screen.dart';
import 'my_words_screen.dart';
import 'phrases_screen.dart';
import 'word_of_day_screen.dart';

/// تبويب «اتعلّم»: كلمة على مستواك، كلماتي والمراجعة، التحدي
/// اليومي، العبارات، التعبيرات، والقاموس.
class LearnScreen extends StatelessWidget {
  final UserProgress progress;
  final DictionaryService dictService;
  final TtsService ttsService;
  final SrsStore srsStore;
  final VoidCallback onProgressChanged;

  const LearnScreen({
    super.key,
    required this.progress,
    required this.dictService,
    required this.ttsService,
    required this.srsStore,
    required this.onProgressChanged,
  });

  Future<void> _open(BuildContext context, Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    onProgressChanged();
  }

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final tiles = _tiles(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.learnSection)),
      body: AppBackground(
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: tiles.length,
          itemBuilder: (context, i) => tiles[i],
        ),
      ),
    );
  }

  List<Widget> _tiles(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    return [
      FeatureTile(
          icon: Icons.chat_bubble_outline,
          title: LanguageScope.of(context).isArabic
              ? 'إنجليزي للمواقف اليومية'
              : 'Everyday English',
          subtitle: LanguageScope.of(context).isArabic
              ? '٣ دروس ومراجعة'
              : 'Three lessons and review',
          onTap: () =>
              _open(context, LessonPathScreen(ttsService: ttsService))),
      FeatureTile(
        icon: Icons.lightbulb,
        title: s.wordOfDayTitle,
        subtitle: s.wordOfDaySubtitle,
        onTap: () => _open(
          context,
          WordOfDayScreen(
            progress: progress,
            dictService: dictService,
            ttsService: ttsService,
            onProgressChanged: onProgressChanged,
          ),
        ),
      ),
      FeatureTile(
        icon: Icons.library_books,
        title: s.myWordsTitle,
        subtitle: s.myWordsSubtitle,
        onTap: () => _open(
          context,
          MyWordsScreen(
            progress: progress,
            srs: srsStore,
            ttsService: ttsService,
          ),
        ),
      ),
      FeatureTile(
        icon: Icons.bolt,
        title: s.dailyChallengeTitle,
        subtitle: progress.challengeDoneToday
            ? s.challengeDoneToday
            : s.dailyChallengeSubtitle,
        onTap: () => _open(
          context,
          DailyChallengeScreen(
            progress: progress,
            ttsService: ttsService,
            onProgressChanged: onProgressChanged,
          ),
        ),
      ),
      FeatureTile(
        icon: Icons.chat_bubble_outline,
        title: s.phrasesTitle,
        subtitle: s.phrasesSubtitle,
        onTap: () => _open(
          context,
          PhrasesScreen(ttsService: ttsService),
        ),
      ),
      FeatureTile(
        icon: Icons.forum,
        title: s.expressionsTitle,
        subtitle: s.expressionsSubtitle,
        onTap: () => _open(
          context,
          ExpressionsScreen(ttsService: ttsService),
        ),
      ),
      FeatureTile(
        icon: Icons.search,
        title: s.dictionaryTitle,
        subtitle: s.dictionarySubtitle,
        onTap: () => _open(
          context,
          DictionaryScreen(
            dictService: dictService,
            ttsService: ttsService,
          ),
        ),
      ),
    ];
  }
}
