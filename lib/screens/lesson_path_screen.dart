import 'dart:convert';

import 'package:flutter/material.dart';

import '../l10n/app_language.dart';
import '../services/progress_repository.dart';
import '../services/srs_store.dart';
import '../services/tts_service.dart';
import '../widgets/app_background.dart';
import '../widgets/mascot.dart';

String _text(BuildContext c, String en, String ar) =>
    LanguageScope.of(c).isArabic ? ar : en;

class LessonUnit {
  const LessonUnit(
      this.id,
      this.title,
      this.titleAr,
      this.goal,
      this.goalAr,
      this.lines,
      this.prompt,
      this.promptAr,
      this.options,
      this.answer,
      this.tip,
      this.tipAr);
  final String id, title, titleAr, goal, goalAr, prompt, promptAr, tip, tipAr;
  final List<(String, String)> lines;
  final List<String> options;
  final int answer;
  String get audio => lines.map((f) => f.$1).join(' ');
}

const lessonUnits = [
  LessonUnit(
      'intro',
      'Introduce yourself',
      'عرّف نفسك',
      'Say your name and where you are from.',
      'قول اسمك وإنت منين.',
      [
        (
          'Hi! My name is Layla. What’s your name?',
          'أهلًا! أنا اسمي ليلى. اسمك إيه؟'
        ),
        ('I’m Adam. Nice to meet you!', 'أنا آدم. اتشرفت بمعرفتك!'),
        ('Nice to meet you too. I’m from Cairo.', 'وأنا كمان. أنا من القاهرة.')
      ],
      'A new classmate asks where you’re from. What could you say?',
      'زميل جديد بيسألك إنت منين. تقول إيه؟',
      ['My name is Adam.', 'I’m from Cairo.', 'Nice to meet you.'],
      1,
      '“I’m from” tells someone where you come from. Try it with your own city.',
      'استخدم I’m from عشان تقول إنت منين. جرّبها مع اسم مدينتك.'),
  LessonUnit(
      'directions',
      'Ask for directions',
      'اسأل عن الطريق',
      'Ask where a place is and follow a simple direction.',
      'اسأل عن مكان وافهم اتجاه بسيط.',
      [
        ('Excuse me, where is the train station?', 'لو سمحت، محطة القطر فين؟'),
        (
          'Go straight and turn left at the pharmacy.',
          'امشي على طول وخد شمال عند الصيدلية.'
        ),
        ('Thanks for your help!', 'شكرًا على مساعدتك!')
      ],
      'You need to ask where the pharmacy is. Which sentence works?',
      'محتاج تسأل الصيدلية فين. أنهي جملة مناسبة؟',
      [
        'Turn left at the station.',
        'I’m at the pharmacy.',
        'Excuse me, where is the pharmacy?'
      ],
      2,
      '“Excuse me” gets someone’s attention politely. Use “Where is …?” to ask for the place.',
      'ابدأ بـ Excuse me بأدب. وبعدها استخدم Where is…? عشان تسأل عن المكان.'),
  LessonUnit(
      'food',
      'Order food',
      'اطلب أكل',
      'Order something politely and say if you want anything else.',
      'اطلب حاجة بأدب وقول لو عايز حاجة تانية.',
      [
        ('Hi! What would you like?', 'أهلًا! تحب تطلب إيه؟'),
        ('I’d like a cheese sandwich, please.', 'عايز ساندوتش جبنة لو سمحت.'),
        ('Anything else?', 'حاجة تانية؟'),
        ('Just water, please. Thank you!', 'مية بس لو سمحت. شكرًا!')
      ],
      'You want to order water politely. What could you say?',
      'عايز تطلب مية بأدب. تقول إيه؟',
      ['I’d like some water, please.', 'Anything else?', 'Here is your water.'],
      0,
      '“I’d like …, please” is a polite way to order. Try it with a different drink.',
      'استخدم I’d like …, please عشان تطلب بأدب. جرّبها مع مشروب تاني.'),
];

class LessonReviewStore {
  static const key = 'lf_lesson_reviews';

  static DateTime _date(DateTime now, int days) =>
      DateTime(now.year, now.month, now.day + days);

  static Future<Map<String, dynamic>> load() async {
    final raw = await ProgressRepository.read(key);
    if (raw is! String) return {};
    final decoded = jsonDecode(raw);
    return decoded is Map<String, dynamic> ? decoded : {};
  }

  static bool isDue(Object? card, DateTime now) {
    if (card is! Map || card['d'] is! String) return false;
    return (card['d'] as String).compareTo(SrsStore.dayString(now)) <= 0;
  }

  static Future<bool> complete(LessonUnit unit, {DateTime? now}) async {
    final clock = now ?? DateTime.now();
    try {
      final cards = await load();
      final card = cards[unit.id];
      if (card != null && !isDue(card, clock)) return true;
      final box = (card is Map && card['b'] is int ? card['b'] as int : 0)
          .clamp(0, SrsStore.maxBox);
      final next = (box + 1).clamp(1, SrsStore.maxBox);
      cards[unit.id] = {
        'b': next,
        'd': SrsStore.dayString(_date(clock, SrsStore.intervalsDays[next]))
      };
      return ProgressRepository.write({key: jsonEncode(cards)});
    } catch (_) {
      return false;
    }
  }
}

class LessonWelcomeScreen extends StatelessWidget {
  const LessonWelcomeScreen(
      {super.key, required this.onTry, required this.onContinue});
  final VoidCallback onTry, onContinue;

  @override
  Widget build(BuildContext context) {
    final language = LanguageScope.of(context);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('LingoForge')),
      body: AppBackground(
          child: SafeArea(
              child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(
              child: Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(
                label: const Text('عربي'),
                selected: language.isArabic,
                onSelected: (_) => language.setLanguage(AppLanguage.ar)),
            ChoiceChip(
                label: const Text('English'),
                selected: !language.isArabic,
                onSelected: (_) => language.setLanguage(AppLanguage.en)),
          ])),
          const SizedBox(height: 25),
          const Center(child: LingoMascot(size: 92, mood: MascotMood.happy)),
          const SizedBox(height: 18),
          Text(
              _text(context, 'Start with a real conversation',
                  'ابدأ بمحادثة تستخدمها بجد'),
              textAlign: TextAlign.center,
              style: t.headlineSmall),
          const SizedBox(height: 10),
          Text(
              _text(
                  context,
                  'Try a short lesson now. You can take the placement test later from Home.',
                  'جرّب درس قصير دلوقتي. تقدر تعمل اختبار المستوى بعدين من الرئيسية.'),
              textAlign: TextAlign.center),
          const SizedBox(height: 24),
          FilledButton(
              onPressed: onTry,
              child: Text(_text(context, 'Try a lesson', 'جرّب درس'))),
          TextButton(
              onPressed: onContinue,
              child: Text(_text(context, 'Go to Home', 'روح للرئيسية'))),
        ],
      ))),
    );
  }
}

class LessonPathScreen extends StatefulWidget {
  const LessonPathScreen(
      {super.key, required this.ttsService, this.openFirst = false});
  final TtsService ttsService;
  final bool openFirst;
  @override
  State<LessonPathScreen> createState() => _LessonPathScreenState();
}

class _LessonPathScreenState extends State<LessonPathScreen> {
  late Future<Map<String, dynamic>> _cards = LessonReviewStore.load();
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    if (widget.openFirst) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _open(lessonUnits.first, review: false);
      });
    }
  }

  Future<void> _open(LessonUnit unit, {required bool review}) async {
    if (_opening) return;
    _opening = true;
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => _LessonScreen(
            unit: unit, service: widget.ttsService, review: review)));
    _opening = false;
    if (mounted) setState(() => _cards = LessonReviewStore.load());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(
                _text(context, 'Everyday English', 'إنجليزي للمواقف اليومية'))),
        body: AppBackground(
            child: FutureBuilder<Map<String, dynamic>>(
          future: _cards,
          builder: (context, state) {
            final cards = state.data ?? {};
            final due = lessonUnits.where(
                (u) => LessonReviewStore.isDue(cards[u.id], DateTime.now()));
            return ListView(padding: const EdgeInsets.all(16), children: [
              Text(
                  _text(context, 'Short A1/A2 lessons', 'دروس قصيرة للمبتدئين'),
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              if (due.isNotEmpty)
                FilledButton.icon(
                    onPressed: () => _open(due.first, review: true),
                    icon: const Icon(Icons.replay),
                    label: Text(
                        _text(context, 'Review a lesson', 'راجع درس مستحق'))),
              for (final unit in lessonUnits)
                Card(
                    child: ListTile(
                  onTap: () => _open(unit, review: false),
                  title: Text(_text(context, unit.title, unit.titleAr)),
                  subtitle: Text(_text(context, unit.goal, unit.goalAr)),
                  trailing: Icon(cards.containsKey(unit.id)
                      ? Icons.check_circle_outline
                      : Icons.play_arrow),
                )),
              if (state.hasError)
                Text(_text(context, 'Review status could not be loaded.',
                    'مش قادر أحمّل مواعيد المراجعة.')),
            ]);
          },
        )),
      );
}

class _LessonScreen extends StatefulWidget {
  const _LessonScreen(
      {required this.unit, required this.service, required this.review});
  final LessonUnit unit;
  final TtsService service;
  final bool review;
  @override
  State<_LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<_LessonScreen> {
  int? _selected;
  bool _saving = false;
  bool _saved = false;
  bool _showDialogue = false;
  bool _audioBusy = false;
  bool _audioFailed = false;
  bool _saveFailed = false;

  Future<void> _speak() async {
    if (_audioBusy) return;
    setState(() {
      _audioBusy = true;
      _audioFailed = false;
    });
    final result = await widget.service.speak(widget.unit.audio);
    if (mounted) {
      setState(() {
        _audioBusy = false;
        _audioFailed = result != TtsResult.spoken;
      });
    }
  }

  Future<void> _finish() async {
    if (_saving || _saved || _selected != widget.unit.answer) return;
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    final ok = await LessonReviewStore.complete(widget.unit);
    if (mounted) {
      setState(() {
        _saving = false;
        _saved = ok;
        _saveFailed = !ok;
      });
    }
  }

  @override
  void dispose() {
    widget.service.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.unit;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(_text(context, u.title, u.titleAr))),
      body: AppBackground(
          child: ListView(padding: const EdgeInsets.all(16), children: [
        Text(_text(context, 'Goal', 'الهدف'), style: t.titleLarge),
        Text(_text(context, u.goal, u.goalAr)),
        const SizedBox(height: 16),
        if (widget.review && !_showDialogue)
          TextButton(
              onPressed: () => setState(() => _showDialogue = true),
              child: Text(_text(context, 'Show dialogue', 'اعرض المحادثة'))),
        if (!widget.review || _showDialogue) ...[
          Text(_text(context, 'Dialogue', 'المحادثة'), style: t.titleLarge),
          for (final (line, ar) in u.lines)
            Card(
                child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(line,
                            textDirection: TextDirection.ltr,
                            style: t.titleMedium),
                        Text(ar, textDirection: TextDirection.rtl),
                      ],
                    ))),
          OutlinedButton.icon(
              onPressed: _audioBusy ? null : _speak,
              icon: const Icon(Icons.volume_up),
              label: Text(
                  _text(context, 'Listen to the dialogue', 'اسمع المحادثة'))),
          if (_audioFailed)
            Text(_text(
                context,
                'Audio is unavailable. You can still read the dialogue.',
                'الصوت مش متاح. تقدر تكمل من النص.')),
          const SizedBox(height: 16),
        ],
        Text(_text(context, 'Your turn', 'دورك'), style: t.titleLarge),
        Text(_text(context, u.prompt, u.promptAr)),
        const SizedBox(height: 8),
        for (var i = 0; i < u.options.length; i++)
          OutlinedButton(
              onPressed: _saving || _saved
                  ? null
                  : () => setState(() => _selected = i),
              child: Text(u.options[i], textDirection: TextDirection.ltr)),
        if (_selected != null)
          Semantics(
              liveRegion: true,
              child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(_selected == u.answer
                      ? _text(context, u.tip, u.tipAr)
                      : _text(
                          context,
                          'Not quite. Pick the response that fits the situation.',
                          'مش دي. اختار الرد اللي يناسب الموقف.')))),
        if (_selected == u.answer && !_saved)
          FilledButton(
              onPressed: _saving ? null : _finish,
              child: Text(_text(context, 'Finish and schedule review',
                  'خلّص واحفظ للمراجعة'))),
        if (_saveFailed)
          Text(_text(context, 'Could not save your review. Try again.',
              'المراجعة ما اتحفظتش. جرّب تاني.')),
        if (_saved) ...[
          Text(_text(context, 'Saved for review.', 'اتحفظ للمراجعة.')),
          FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text(_text(context, 'Back to lessons', 'ارجع للدروس'))),
        ],
      ])),
    );
  }
}
