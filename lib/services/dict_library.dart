import 'package:shared_preferences/shared_preferences.dart';

/// مكتبة القاموس الشخصية: كلمات مفضلة + سجل آخر عمليات بحث،
/// محفوظة محليًا في shared_preferences.
///
/// القراءة دفاعية: قيمة فاسدة أو من نوع غلط لأي مفتاح بترجع
/// قائمة فارغة للمفتاح ده بس، من غير ما تكسر التاني أو التطبيق،
/// ومن غير ما نمسح القيمة المخزنة أثناء التحميل.
class DictLibrary {
  static const favoritesKey = 'lf_dict_favs';
  static const historyKey = 'lf_dict_history';
  static const int historyMax = 12;
  static const int favoritesMax = 1000;

  final List<String> favorites;
  final List<String> history;

  DictLibrary(List<String> favorites, List<String> history)
      : favorites = _sanitize(favorites, favoritesMax),
        history = _sanitize(history, historyMax);

  static List<String> _sanitize(Iterable<Object?> raw, int max) {
    final seen = <String>{};
    final out = <String>[];
    for (final item in raw) {
      if (item is! String) continue;
      final word = item.trim().toLowerCase();
      if (word.isEmpty || word.length > 100) continue;
      if (!seen.add(word)) continue;
      out.add(word);
      if (out.length >= max) break;
    }
    return out;
  }

  static List<String> _readList(SharedPreferences prefs, String key, int max) {
    final raw = prefs.get(key);
    if (raw is! List) return <String>[];
    return _sanitize(raw, max);
  }

  static Future<DictLibrary> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return DictLibrary(
        _readList(prefs, favoritesKey, favoritesMax),
        _readList(prefs, historyKey, historyMax),
      );
    } catch (_) {
      return DictLibrary(<String>[], <String>[]);
    }
  }

  bool isFavorite(String word) => favorites.contains(word.trim().toLowerCase());

  Future<void> toggleFavorite(String word) async {
    final w = word.trim().toLowerCase();
    if (w.isEmpty || w.length > 100) return;
    final before = List<String>.of(favorites);
    if (favorites.contains(w)) {
      favorites.remove(w);
    } else {
      favorites.insert(0, w);
      if (favorites.length > favoritesMax) {
        favorites.removeRange(favoritesMax, favorites.length);
      }
    }
    if (!await _persist(favoritesKey, favorites)) {
      favorites
        ..clear()
        ..addAll(before);
    }
  }

  Future<void> recordSearch(String word) async {
    final w = word.trim().toLowerCase();
    if (w.isEmpty || w.length > 100) return;
    final before = List<String>.of(history);
    history.remove(w);
    history.insert(0, w);
    if (history.length > historyMax) {
      history.removeRange(historyMax, history.length);
    }
    if (!await _persist(historyKey, history)) {
      history
        ..clear()
        ..addAll(before);
    }
  }

  static Future<bool> _persist(String key, List<String> value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setStringList(key, List<String>.of(value));
    } catch (_) {
      return false;
    }
  }
}

/// الهدف الأسبوعي من XP (بيتظبط من شاشة الإعدادات).
class WeeklyGoal {
  static const _key = 'lf_weekly_goal';
  static const int defaultGoal = 100;
  static const List<int> options = [50, 100, 200, 350, 500];

  static Future<int> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.get(_key);
      if (raw is int && options.contains(raw)) return raw;
      return defaultGoal;
    } catch (_) {
      return defaultGoal;
    }
  }

  static Future<void> save(int goal) async {
    if (!options.contains(goal)) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_key, goal);
    } catch (_) {
      // الهدف تفضيل غير حرج؛ فشل حفظه لا يكسر الإعدادات.
    }
  }
}
