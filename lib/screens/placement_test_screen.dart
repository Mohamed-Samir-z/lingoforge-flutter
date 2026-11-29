import 'dart:async';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../app_theme.dart';
import '../data/placement_test.dart';
import '../data/word_bank.dart';
import '../l10n/app_language.dart';
import '../models/user_progress.dart';
import '../services/tts_service.dart';
import '../widgets/app_background.dart';
import '../services/sound_service.dart';
import '../widgets/motion.dart';
import '../widgets/confetti.dart';
import '../widgets/mascot.dart';
import '../widgets/mascot_reaction.dart';

/// اختبار تحديد المستوى: ١٨ سؤال بيتم اختيارهم عشوائيًا من بنك
/// أسئلة أكبر في كل محاولة (واختيارات كل سؤال بتتخلط)، من الأسهل
/// للأصعب حسب المستوى.
///
/// الوضعان:
/// - أول مرة (isRetake = false): إجباري، مفيش زر إلغاء.
/// - إعادة من الرئيسية (isRetake = true): في زر إلغاء (X) فوق،
///   وبيخرج بعد تأكيد من غير ما يغيّر المستوى المحفوظ.
///
/// أسئلة الاختبار نفسها إنجليزية دائمًا (محتوى تعلّم)، وكروم
/// الواجهة بيتبع لغة الواجهة المختارة (إنجليزي افتراضيًا).
class PlacementTestScreen extends StatefulWidget {
  final UserProgress progress;
  final VoidCallback onFinished;

  /// خدمة النطق — لأسئلة الاستماع (نطق الجهاز، شغال من غير نت).
  final TtsService ttsService;

  /// هل دي إعادة للاختبار من الشاشة الرئيسية؟
  final bool isRetake;

  /// بيتنادى لما المستخدم يلغي الإعادة (الوضع الإجباري ملوش إلغاء).
  final VoidCallback? onCancel;

  const PlacementTestScreen({
    super.key,
    required this.progress,
    required this.onFinished,
    required this.ttsService,
    this.isRetake = false,
    this.onCancel,
  });

  @override
  State<PlacementTestScreen> createState() => _PlacementTestScreenState();
}

class _PlacementTestScreenState extends State<PlacementTestScreen> {
  late final List<PlacementQuestion> _questions;
  final TextEditingController _typedController = TextEditingController();
  int _index = 0;
  final List<bool> _results = [];
  String? _finalLevel;
  bool _started = false;

  // نتيجة السؤال الحالي أثناء عرض التغذية الراجعة (null = لسه مجاوبش)
  bool? _feedbackCorrect;
  bool _exited = false;

  @override
  void initState() {
    super.initState();
    _questions = buildPlacementTest();
  }

  @override
  void dispose() {
    _typedController.dispose();
    super.dispose();
  }

  /// لو السؤال الحالي سؤال استماع، انطق الكلمة الهدف.
  void _speakIfListen() {
    final q = _questions[_index];
    if (q.type == PlacementQuestionType.listen && q.targetWord != null) {
      widget.ttsService.speak(q.targetWord!);
    }
  }

  Future<void> _answer(int optionIndex) async {
    final q = _questions[_index];
    await _recordResult(q.isCorrectOption(optionIndex));
  }

  Future<void> _answerTyped() async {
    final q = _questions[_index];
    await _recordResult(q.checkTyped(_typedController.text));
  }

  Future<void> _recordResult(bool correct) async {
    if (_feedbackCorrect != null || _exited) return;
    _results.add(correct);
    setState(() => _feedbackCorrect = correct);
    if (correct) {
      SoundService.instance.correct();
    } else {
      SoundService.instance.wrong();
    }
    // نسيب التغذية الراجعة ورد فعل لينجو يظهروا لحظة قبل ما نكمل
    await Future.delayed(const Duration(milliseconds: 1100));
    if (!mounted || _exited) return;
    if (_index + 1 < _questions.length) {
      setState(() {
        _index++;
        _feedbackCorrect = null;
        _typedController.clear();
      });
      _speakIfListen();
    } else {
      final level = scorePlacementAttempt(_questions, _results);
      // لو المستخدم لغى أثناء الحفظ، منغيّرش المستوى المحفوظ
      if (!mounted || _exited) return;
      await widget.progress.setLevel(level);
      await widget.progress.addReward(xpGain: 20, pointsGain: 10);
      if (!mounted || _exited) return;
      setState(() {
        _feedbackCorrect = null;
        _finalLevel = level;
      });
      SoundService.instance.levelUp();
    }
  }

  Future<void> _askCancel() async {
    final s = LanguageScope.of(context).strings;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.cancelTestTitle),
        content: Text(s.cancelTestBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(s.keepAnswering),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(s.cancelTestConfirm),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      _exited = true;
      widget.onCancel?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    return Scaffold(
      appBar: AppBar(
        title: Text(s.placementTitle),
        actions: [
          // زر الإلغاء في وضع الإعادة بس — أول مرة الاختبار إجباري
          if (widget.isRetake)
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: s.cancelTestTooltip,
              onPressed: _askCancel,
            ),
        ],
      ),
      body: AppBackground(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: _finalLevel != null
                    ? ConfettiCelebration(child: _resultView(context))
                    : !_started
                        ? _introView(context)
                        : _questionView(context),
              ),
            ),
          ),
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
          onPressed: () {
            setState(() => _started = true);
            _speakIfListen();
          },
          child: Text(s.startTest),
        ),
      ],
    );
  }

  Widget _questionView(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final q = _questions[_index];
    final total = _questions.length;
    final feedback = _feedbackCorrect;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s.questionOf(_index + 1, total)),
        const SizedBox(height: 8),
        // شريط تقدّم بيتحرك بنعومة مع كل إجابة
        TweenAnimationBuilder<double>(
          tween: Tween<double>(end: _results.length / total),
          duration: const Duration(milliseconds: 350),
          builder: (context, value, _) =>
              LinearProgressIndicator(value: value),
        ),
        const SizedBox(height: 12),
        // لينجو واقف جنب السؤال وبيتفاعل مع كل إجابة
        Center(
          child: MascotReaction(
            mood: feedback == null
                ? MascotMood.normal
                : feedback
                    ? MascotMood.happy
                    : MascotMood.sad,
            trigger: _results.length,
            size: 84,
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.06, 0),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
          child: Column(
            key: ValueKey(_index),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _questionBody(context, q, feedback),
          ),
        ),
        const SizedBox(height: 4),
        // بانر التغذية الراجعة بيظهر وبيختفي بحركة خفيفة
        SizedBox(
          height: 52,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            transitionBuilder: (child, animation) => SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.4),
                end: Offset.zero,
              ).animate(animation),
              child: FadeTransition(opacity: animation, child: child),
            ),
            child: feedback == null
                ? const SizedBox.shrink(key: ValueKey('no-feedback'))
                : _feedbackBanner(context, feedback),
          ),
        ),
      ],
    );
  }

  /// جسم السؤال حسب نوعه: اختيار من متعدد، كتابة، أو استماع.
  List<Widget> _questionBody(
      BuildContext context, PlacementQuestion q, bool? feedback) {
    final s = LanguageScope.of(context).strings;
    switch (q.type) {
      case PlacementQuestionType.typeWord:
        return [
          Text(s.typeWordInstruction,
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),
          // الوصف الإنجليزي بس — من غير المعنى العربي، عشان السؤال
          // يقيس فهم الوصف واستدعاء الكلمة، مش ترجمة جاهزة قدامه
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              q.definitionEn ?? '',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: TextField(
                    controller: _typedController,
                    enabled: feedback == null,
                    decoration: InputDecoration(
                      hintText: s.typeAnswerHint,
                      border: const OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _answerTyped(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: feedback == null ? _answerTyped : null,
                child: Text(s.checkAnswer),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ];
      case PlacementQuestionType.listen:
        return [
          Text(s.listenInstruction,
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          // زرار سماعة كبير — والكلمة نفسها مش مكتوبة في أي حتة
          Center(
            child: IconButton.filled(
              iconSize: 44,
              padding: const EdgeInsets.all(18),
              icon: const Icon(Icons.volume_up),
              tooltip: s.listen,
              onPressed: _speakIfListen,
            ),
          ),
          const SizedBox(height: 20),
          ..._optionsList(q, feedback),
        ];
      case PlacementQuestionType.choice:
        return [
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
          ..._optionsList(q, feedback),
        ];
    }
  }

  List<Widget> _optionsList(PlacementQuestion q, bool? feedback) {
    return List.generate(q.options.length, (i) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: OutlinedButton(
          onPressed: feedback == null ? () => _answer(i) : null,
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            alignment: Alignment.centerLeft,
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(q.options[i], style: const TextStyle(fontSize: 16)),
          ),
        ),
      );
    });
  }

  Widget _feedbackBanner(BuildContext context, bool correct) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    final bg = correct
        ? theme.feedback.successContainer
        : theme.colorScheme.errorContainer;
    final fg = correct
        ? theme.feedback.onSuccessContainer
        : theme.colorScheme.onErrorContainer;
    return Container(
      key: ValueKey('feedback-$_index-$correct'),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FeedbackBadge(correct: correct),
          const SizedBox(width: 8),
          Text(
            correct ? s.correctMsg : s.wrongFeedback,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: fg,
            ),
          ),
        ],
      ),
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
          '${s.correctCount(correct, _questions.length)}\n'
          '$desc\n\n'
          '${s.resultBodyExtra}',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: widget.onFinished,
          child: Text(s.startLearning),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => Share.share(s.shareText(level)),
          icon: const Icon(Icons.share),
          label: Text(s.shareResult),
        ),
        ..._wrongReview(context),
      ],
    );
  }

  /// مراجعة بعد الاختبار: الأسئلة اللي اتجاوبت غلط مع إجاباتها
  /// الصح — الاختبار نفسه بيبقى فرصة تعلّم.
  List<Widget> _wrongReview(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final theme = Theme.of(context);
    final wrong = <int>[
      for (var i = 0; i < _questions.length; i++)
        if (i < _results.length && !_results[i]) i,
    ];
    if (wrong.isEmpty) return const [];
    return [
      const SizedBox(height: 28),
      Text(
        s.wrongReviewTitle,
        style: theme.textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 10),
      ...wrong.map((i) {
        final q = _questions[i];
        final String prompt;
        final String answer;
        switch (q.type) {
          case PlacementQuestionType.typeWord:
            prompt = '${q.meaningAr ?? ''} — ${q.definitionEn ?? ''}';
            answer = q.targetWord ?? '';
          case PlacementQuestionType.listen:
            prompt = q.targetWord ?? '';
            answer = q.targetWord ?? '';
          case PlacementQuestionType.choice:
            prompt = q.question;
            answer = q.options[q.correctIndex];
        }
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(prompt,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: 4),
                Text(
                  s.correctAnswerIs(answer),
                  style: TextStyle(color: theme.feedback.success),
                ),
              ],
            ),
          ),
        );
      }),
    ];
  }
}
