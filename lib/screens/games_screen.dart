import 'package:flutter/material.dart';

import '../l10n/app_language.dart';
import '../models/user_progress.dart';
import '../services/dictionary_service.dart';
import '../services/tts_service.dart';
import '../widgets/app_background.dart';
import '../widgets/feature_tiles.dart';
import 'guess_game_screen.dart';
import 'hangman_screen.dart';
import 'listen_type_game_screen.dart';
import 'meaning_match_screen.dart';
import 'scramble_game_screen.dart';
import 'sentence_game_screen.dart';
import 'speed_game_screen.dart';
import 'true_false_game_screen.dart';

/// تبويب «الألعاب»: كل الألعاب الثمانية في مكان واحد.
class GamesScreen extends StatelessWidget {
  final UserProgress progress;
  final DictionaryService dictService;
  final TtsService ttsService;
  final VoidCallback onProgressChanged;

  const GamesScreen({
    super.key,
    required this.progress,
    required this.dictService,
    required this.ttsService,
    required this.onProgressChanged,
  });

  Future<void> _open(BuildContext context, Widget screen) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => screen));
    onProgressChanged();
  }

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    return Scaffold(
      appBar: AppBar(title: Text(s.gamesSection)),
      body: AppBackground(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FeatureTile(
              icon: Icons.psychology,
              title: s.guessGameTitle,
              subtitle: s.guessGameSubtitle,
              onTap: () => _open(
                context,
                GuessGameScreen(
                  progress: progress,
                  dictService: dictService,
                  ttsService: ttsService,
                  onProgressChanged: onProgressChanged,
                ),
              ),
            ),
            FeatureTile(
              icon: Icons.sports_esports,
              title: s.hangmanTitle,
              subtitle: s.hangmanSubtitle,
              onTap: () => _open(
                context,
                HangmanScreen(
                  progress: progress,
                  ttsService: ttsService,
                  onProgressChanged: onProgressChanged,
                ),
              ),
            ),
            FeatureTile(
              icon: Icons.shuffle,
              title: s.scrambleTitle,
              subtitle: s.scrambleSubtitle,
              onTap: () => _open(
                context,
                WordScrambleScreen(
                  progress: progress,
                  ttsService: ttsService,
                  onProgressChanged: onProgressChanged,
                ),
              ),
            ),
            FeatureTile(
              icon: Icons.translate,
              title: s.meaningMatchTitle,
              subtitle: s.meaningMatchSubtitle,
              onTap: () => _open(
                context,
                MeaningMatchScreen(
                  progress: progress,
                  ttsService: ttsService,
                  onProgressChanged: onProgressChanged,
                ),
              ),
            ),
            FeatureTile(
              icon: Icons.hearing,
              title: s.listenTypeTitle,
              subtitle: s.listenTypeSubtitle,
              onTap: () => _open(
                context,
                ListenTypeGameScreen(
                  progress: progress,
                  ttsService: ttsService,
                  onProgressChanged: onProgressChanged,
                ),
              ),
            ),
            FeatureTile(
              icon: Icons.fact_check,
              title: s.trueFalseTitle,
              subtitle: s.trueFalseSubtitle,
              onTap: () => _open(
                context,
                TrueFalseGameScreen(
                  progress: progress,
                  ttsService: ttsService,
                  onProgressChanged: onProgressChanged,
                ),
              ),
            ),
            FeatureTile(
              icon: Icons.edit_note,
              title: s.sentenceTitle,
              subtitle: s.sentenceSubtitle,
              onTap: () => _open(
                context,
                SentenceGameScreen(
                  progress: progress,
                  ttsService: ttsService,
                  onProgressChanged: onProgressChanged,
                ),
              ),
            ),
            FeatureTile(
              icon: Icons.timer,
              title: s.speedTitle,
              subtitle: s.speedSubtitle,
              onTap: () => _open(
                context,
                SpeedGameScreen(
                  progress: progress,
                  ttsService: ttsService,
                  onProgressChanged: onProgressChanged,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
