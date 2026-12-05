import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_progress.dart';

/// مراجعة متباعدة بنظام الصناديق (Leitner): كل كلمة متعلمة ليها
/// صندوق من 0 لـ 6، وكل ما المستخدم يفتكرها في المراجعة تطلع
/// صندوق وتتأجل، ولو نسيها ترجع للصندوق 0 وتتراجع تاني بسرعة.
///
/// الفواصل بالأيام لكل صندوق: 0، 1، 2، 4، 7، 15، 30.
///
/// سلامة التخزين: لا all-or-nothing — كارت فاسد واحد يُصلَح
/// (صندوق 0، مستحق النهاردة) أو يُتخطى، وباقي الكروت وتاريخها
/// يفضل زي ما هو. التحميل لا يكتب ولا يمسح أي حاجة.
class SrsStore {
  static const _prefsKey = 'lf_srs_v1';
  static const List<int> intervalsDays = [0, 1, 2, 4, 7, 15, 30];
  static const int maxBox = 6;
  static const int _maxCards = 10000;

  /// word -> {'b': box, 'd': due yyyy-MM-dd}
  final Map<String, Map<String, dynamic>> _cards;

  SrsStore(Map<String, Map<String, dynamic>> cards, {DateTime? now})
      : _cards = _sanitizeCards(cards, now ?? DateTime.now());

  static String dayString(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static Map<String, Map<String, dynamic>> _sanitizeCards(
      Map<dynamic, dynamic> raw, DateTime now) {
    final today = dayString(now);
    final out = <String, Map<String, dynamic>>{};
    for (final entry in raw.entries) {
      final word = entry.key;
      if (word is! String) continue;
      final w = word.trim();
      if (w.isEmpty || w.length > 100) continue;
      out[w] = _sanitizeCard(entry.value, today);
      if (out.length >= _maxCards) break;
    }
    return out;
  }

  static Map<String, dynamic> _sanitizeCard(Object? raw, String today) {
    var box = 0;
    var due = today;
    if (raw is Map) {
      final rawBox = raw['b'];
      if (rawBox is int) {
        box = rawBox.clamp(0, maxBox);
      } else if (rawBox is double &&
          rawBox.isFinite &&
          rawBox == rawBox.roundToDouble()) {
        box = rawBox.toInt().clamp(0, maxBox);
      }
      final rawDue = raw['d'];
      if (rawDue is String && UserProgress.isValidDay(rawDue)) {
        due = rawDue;
      }
    }
    return {'b': box, 'd': due};
  }

  static Future<SrsStore> load({DateTime? now}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.get(_prefsKey);
      if (raw is! String || raw.isEmpty) return SrsStore({}, now: now);
      Object? decoded;
      try {
        decoded = jsonDecode(raw);
      } catch (_) {
        // JSON كله فاسد: نبدأ فاضي في الذاكرة من غير ما نمسح
        // القيمة المخزنة (ممكن تتصلح/تتسترجع)، والحفظ الجاي بس
        // هو اللي هيكتب فوقها بعد مزامنة الكلمات المتعلمة.
        return SrsStore({}, now: now);
      }
      if (decoded is! Map) return SrsStore({}, now: now);
      return SrsStore(
        decoded.map((k, v) => MapEntry(
            k.toString(), v is Map ? Map<String, dynamic>.from(v) : {})),
        now: now,
      );
    } catch (_) {
      return SrsStore({}, now: now);
    }
  }

  Future<bool> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setString(_prefsKey, jsonEncode(_cards));
    } catch (_) {
      return false;
    }
  }

  int get cardCount => _cards.length;

  bool hasCard(String word) => _cards.containsKey(word.trim());

  String? dueOf(String word) => _cards[word.trim()]?['d'] as String?;

  int boxOf(String word) {
    final box = _cards[word.trim()]?['b'];
    return box is int ? box.clamp(0, maxBox) : 0;
  }

  /// يضمن إن كل كلمة متعلمة ليها كارت (كلمة جديدة: صندوق 0، مستحقة فورًا).
  /// كروت كلمات لم تعد في [learned] لا تُحذف — التاريخ محفوظ.
  Future<void> syncWithLearned(Set<String> learned, {DateTime? now}) async {
    final today = dayString(now ?? DateTime.now());
    var changed = false;
    for (final word in learned) {
      final w = word.trim();
      if (w.isEmpty || w.length > 100) continue;
      if (!_cards.containsKey(w)) {
        _cards[w] = {'b': 0, 'd': today};
        changed = true;
      }
    }
    if (changed) await _save();
  }

  /// الكلمات المستحقة للمراجعة النهاردة (تاريخ استحقاقها جه أو فات).
  List<String> dueWords(Set<String> learned, {DateTime? now}) {
    final today = dayString(now ?? DateTime.now());
    final due = learned.where((w) {
      final d = _cards[w.trim()]?['d'];
      return d is! String || d.compareTo(today) <= 0;
    }).toList();
    // الأقدم استحقاقًا الأول، وبعده الأضعف حفظًا.
    due.sort((a, b) {
      final da = _cards[a.trim()]?['d'] as String? ?? '';
      final db = _cards[b.trim()]?['d'] as String? ?? '';
      final byDate = da.compareTo(db);
      return byDate != 0 ? byDate : boxOf(a).compareTo(boxOf(b));
    });
    return due;
  }

  /// نتيجة مراجعة كلمة: فاكرها → صندوق أعلى وتأجيل أطول،
  /// ناسيها → ترجع صندوق 0 وتتراجع في نفس اليوم.
  Future<void> review(String word, bool remembered, {DateTime? now}) async {
    final w = word.trim();
    if (w.isEmpty || w.length > 100) return;
    final today = now ?? DateTime.now();
    final nextBox = remembered ? (boxOf(w) + 1).clamp(0, maxBox) : 0;
    final dueDay = today.add(Duration(days: intervalsDays[nextBox]));
    _cards[w] = {'b': nextBox, 'd': dayString(dueDay)};
    await _save();
  }
}
