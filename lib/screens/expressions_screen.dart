import 'package:flutter/material.dart';

import '../data/expressions.dart';
import '../l10n/app_language.dart';
import '../services/tts_service.dart';
import '../widgets/app_background.dart';

/// شاشة التعبيرات: أفعال مركبة (phrasal verbs) وأمثال إنجليزية
/// شائعة، بمعناها بالمصري ومثال ونطق — في تبويبين.
class ExpressionsScreen extends StatefulWidget {
  final TtsService ttsService;

  const ExpressionsScreen({super.key, required this.ttsService});

  @override
  State<ExpressionsScreen> createState() => _ExpressionsScreenState();
}

class _ExpressionsScreenState extends State<ExpressionsScreen> {
  String _type = 'phrasal';

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final items = expressions.where((e) => e.type == _type).toList();
    return Scaffold(
      appBar: AppBar(title: Text(s.expressionsTitle)),
      body: AppBackground(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: SegmentedButton<String>(
                segments: [
                  ButtonSegment(
                      value: 'phrasal',
                      icon: const Icon(Icons.link),
                      label: Text(s.tabPhrasal)),
                  ButtonSegment(
                      value: 'idiom',
                      icon: const Icon(Icons.format_quote),
                      label: Text(s.tabIdioms)),
                ],
                selected: {_type},
                onSelectionChanged: (v) => setState(() => _type = v.first),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                itemCount: items.length,
                itemBuilder: (context, i) {
                  final e = items[i];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    e.expr,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    e.definitionEn,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  e.meaningAr,
                                  style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 6),
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    e.exampleEn,
                                    style: const TextStyle(
                                        fontStyle: FontStyle.italic),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.volume_up),
                            tooltip: s.listen,
                            onPressed: () =>
                                widget.ttsService.speak(e.exampleEn),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
