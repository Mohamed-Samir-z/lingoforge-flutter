import 'package:flutter/material.dart';

import '../data/phrases.dart';
import '../l10n/app_language.dart';
import '../services/tts_service.dart';
import '../widgets/app_background.dart';

/// شاشة العبارات اليومية: عبارات محادثة جاهزة مصنّفة (تحية،
/// سفر، أكل، تسوّق، شغل، حياة يومية) مع زر نطق لكل عبارة.
class PhrasesScreen extends StatefulWidget {
  final TtsService ttsService;

  const PhrasesScreen({super.key, required this.ttsService});

  @override
  State<PhrasesScreen> createState() => _PhrasesScreenState();
}

class _PhrasesScreenState extends State<PhrasesScreen> {
  String _category = phraseCategoryOrder.first;

  @override
  void dispose() {
    widget.ttsService.stop();
    super.dispose();
  }

  String _categoryLabel(AppStrings s, String cat) {
    switch (cat) {
      case 'greetings':
        return s.catGreetings;
      case 'travel':
        return s.catTravel;
      case 'food':
        return s.catFood;
      case 'shopping':
        return s.catShopping;
      case 'work':
        return s.catWork;
      case 'health':
        return s.catHealth;
      case 'phone':
        return s.catPhone;
      default:
        return s.catDaily;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = LanguageScope.of(context).strings;
    final items = phrases.where((p) => p.category == _category).toList();
    return Scaffold(
      appBar: AppBar(title: Text(s.phrasesTitle)),
      body: AppBackground(
        child: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  for (final cat in phraseCategoryOrder)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(
                        label: Text(_categoryLabel(s, cat)),
                        selected: _category == cat,
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        onSelected: (_) => setState(() => _category = cat),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          LanguageScope.of(context).isArabic
                              ? 'مفيش عبارات في القسم ده لسه.'
                              : 'No phrases in this section yet.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: items.length,
                      itemBuilder: (context, i) {
                        final p = items[i];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => widget.ttsService.speak(p.en),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Directionality(
                                          textDirection: TextDirection.ltr,
                                          child: Text(
                                            p.en,
                                            style: const TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          p.ar,
                                          style: TextStyle(
                                            fontSize: 15,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.volume_up),
                                    tooltip: '${s.listen}: ${p.en}',
                                    constraints: const BoxConstraints(
                                        minWidth: 48, minHeight: 48),
                                    onPressed: () =>
                                        widget.ttsService.speak(p.en),
                                  ),
                                ],
                              ),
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
