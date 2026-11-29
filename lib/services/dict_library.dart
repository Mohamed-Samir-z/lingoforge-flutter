import 'package:shared_preferences/shared_preferences.dart';

/// مكتبة القاموس الشخصية: كلمات مفضلة + سجل آخر عمليات بحث،
/// محفوظة محليًا في shared_preferences.
class DictLibrary {
  static const _favKey = 'lf_dict_favs';
  static const _historyKey = 'lf_dict_history';
  static const _historyMax = 12;

  final List<String> favorites;
  final List<String> history;

  DictLibrary(this.favorites, this.history);

  static Future<DictLibrary> load() async {
    final prefs = await SharedPreferences.getInstance();
    return DictLibrary(
      prefs.getStringList(_favKey) ?? <String>[],
      prefs.getStringList(_historyKey) ?? <String>[],
    );
  }

  bool isFavorite(String word) =>
      favorites.contains(word.trim().toLowerCase());

  Future<void> toggleFavorite(String word) async {
    final w = word.trim().toLowerCase();
    if (w.isEmpty) return;
    if (favorites.contains(w)) {
      favorites.remove(w);
    } else {
      favorites.insert(0, w);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_favKey, favorites);
  }

  Future<void> recordSearch(String word) async {
    final w = word.trim().toLowerCase();
    if (w.isEmpty) return;
    history.remove(w);
    history.insert(0, w);
    if (history.length > _historyMax) {
      history.removeRange(_historyMax, history.length);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_historyKey, history);
  }
}

/// الهدف الأسبوعي من XP (بيتظبط من شاشة الإعدادات).
class WeeklyGoal {
  static const _key = 'lf_weekly_goal';
  static const int defaultGoal = 100;
  static const List<int> options = [50, 100, 200, 350, 500];

  static Future<int> load() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_key) ?? defaultGoal;
  }

  static Future<void> save(int goal) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_key, goal);
  }
}
