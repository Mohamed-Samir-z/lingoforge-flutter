import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// مراجعة متباعدة بنظام الصناديق (Leitner): كل كلمة متعلمة ليها
/// صندوق من 0 لـ 6، وكل ما المستخدم يفتكرها في المراجعة تطلع
/// صندوق وتتأجل، ولو نسيها ترجع للصندوق 0 وتتراجع تاني بسرعة.
///
/// الفواصل بالأيام لكل صندوق: 0، 1، 2، 4، 7، 15، 30.
class SrsStore {
  static const _prefsKey = 'lf_srs_v1';
  static const List<int> intervalsDays = [0, 1, 2, 4, 7, 15, 30];
  static const int maxBox = 6;

  /// word -> {box, due} حيث due بصيغة yyyy-MM-dd.
  final Map<String, Map<String, dynamic>> _cards;

  SrsStore(this._cards);

  static String dayString(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static Future<SrsStore> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) return SrsStore({});
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return SrsStore(decoded.map(
          (k, v) => MapEntry(k, Map<String, dynamic>.from(v as Map))));
    } catch (_) {
      return SrsStore({});
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(_cards));
  }

  int boxOf(String word) => (_cards[word]?['b'] as int?) ?? 0;

  /// يضمن إن كل كلمة متعلمة ليها كارت (كلمة جديدة: صندوق 0، مستحقة فورًا).
  Future<void> syncWithLearned(Set<String> learned, {DateTime? now}) async {
    final today = dayString(now ?? DateTime.now());
    var changed = false;
    for (final word in learned) {
      if (!_cards.containsKey(word)) {
        _cards[word] = {'b': 0, 'd': today};
        changed = true;
      }
    }
    if (changed) await _save();
  }

  /// الكلمات المستحقة للمراجعة النهاردة (تاريخ استحقاقها جه أو فات).
  List<String> dueWords(Set<String> learned, {DateTime? now}) {
    final today = dayString(now ?? DateTime.now());
    final due = learned.where((w) {
      final d = _cards[w]?['d'] as String?;
      return d == null || d.compareTo(today) <= 0;
    }).toList();
    // الأقدم استحقاقًا الأول، وبعده الأضعف حفظًا.
    due.sort((a, b) {
      final da = _cards[a]?['d'] as String? ?? '';
      final db = _cards[b]?['d'] as String? ?? '';
      final byDate = da.compareTo(db);
      return byDate != 0 ? byDate : boxOf(a).compareTo(boxOf(b));
    });
    return due;
  }

  /// نتيجة مراجعة كلمة: فاكرها → صندوق أعلى وتأجيل أطول،
  /// ناسيها → ترجع صندوق 0 وتتراجع في نفس اليوم.
  Future<void> review(String word, bool remembered, {DateTime? now}) async {
    final today = now ?? DateTime.now();
    final nextBox = remembered
        ? (boxOf(word) + 1).clamp(0, maxBox)
        : 0;
    final dueDay = today.add(Duration(days: intervalsDays[nextBox]));
    _cards[word] = {'b': nextBox, 'd': dayString(dueDay)};
    await _save();
  }
}
