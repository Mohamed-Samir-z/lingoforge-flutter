import 'package:flutter/material.dart';

import '../data/placement_test.dart';
import '../data/word_bank.dart';
import '../l10n/app_language.dart';
import '../models/user_progress.dart';
import '../widgets/app_background.dart';
import '../widgets/mascot.dart';

/// اختبار تحديد المستوى: ١٨ سؤال من الأسهل للأصعب.
/// بيظهر أول مرة يفتح فيها التطبيق، وممكن يتعاد من الرئيسية.
/// أسئلة الاختبار نفسها إنجليزية دائمًا (محتوى تعلّم)، وكروم
/// الواجهة بيتبع لغة الواجهة المختارة (إنجليزي افتراضيًا).
class PlacementTestScreen extends StatefulWidget {
  final UserProgress progress;
  final VoidCallback onFinished;

  const PlacementTestScreen({
    super.key,
    required this.progress,
    required this.onFinished,
  });

  @override
  State<PlacementTestScreen> createState() => _PlacementTestScreenState();
}

class _PlacementTestScreenState extends State<PlacementTestScreen> {
  int _index = 0;
  final List<bool> _results = [];
  String? _finalLevel;
  bool _started = false;

  Future<void> _answer(int optionIndex) async {
    final q = placementQuestions[_index];
    _results.add(optionIndex == q.correctIndex);
    if (_index + 1 < placementQuestions.length) {
      setState(() => _index++);
    } else {
      final level = scorePlacementTest(_results);
      await widget.progress.setLevel(level);
      await widget.progress.addReward(xpGain: 20, pointsGain: 10);
      if (!mounted) return;
      setState(() => _finalLevel = level);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    return Scaffold(
      appBar: AppBar(title: Text(s.placementTitle)),
      body: AppBackground(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: _finalLevel != null
              ? _resultView(context)
              : !_started
                  ? _introView(context)
                  : _questionView(context),
        ),
      ),
    );
  }

  Widget _introView(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.assignment, size: 72, color: Colors.blue),
        const SizedBox(height: 16),
        Text(
          s.welcomeTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 12),
        Text(s.welcomeBody, textAlign: TextAlign.center),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => setState(() => _started = true),
          child: Text(s.startTest),
        ),
      ],
    );
  }

  Widget _questionView(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final q = placementQuestions[_index];
    final total = placementQuestions.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s.questionOf(_index + 1, total)),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: (_index + 1) / total),
        const SizedBox(height: 24),
        // نص السؤال والاختيارات محتوى إنجليزي — اتجاههم LTR دائمًا
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            q.question,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        if (q.questionHintAr != null) ...[
          const SizedBox(height: 6),
          Text(q.questionHintAr!,
              style: Theme.of(context).textTheme.bodySmall),
        ],
        const SizedBox(height: 20),
        ...List.generate(q.options.length, (i) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: OutlinedButton(
              onPressed: () => _answer(i),
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                alignment: Alignment.centerLeft,
              ),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Text(q.options[i], style: const TextStyle(fontSize: 16)),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _resultView(BuildContext context) {
    final lang = LanguageScope.of(context);
    final s = lang.strings;
    final level = _finalLevel!;
    final correct = _results.where((r) => r).length;
    final desc =
        lang.isArabic ? levelDescriptionAr(level) : levelDescriptionEn(level);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // لينجو بيحتفل بنتيجة الاختبار
        const LingoMascot(mood: MascotMood.celebrating, size: 120),
        const SizedBox(height: 16),
        Text(
          s.resultLevel(level),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 10),
        Text(
          '${s.correctCount(correct, placementQuestions.length)}\n'
          '$desc\n\n'
          '${s.resultBodyExtra}',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: widget.onFinished,
          child: Text(s.startLearning),
        ),
      ],
    );
  }
}
