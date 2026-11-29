import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// متحكّم مظهر التطبيق (فاتح / غامق / حسب الجهاز): بيحمّل الاختيار
/// المحفوظ وبيحفظ أي تغيير في shared_preferences، بنفس نمط
/// [LanguageController] بتاع لغة الواجهة.
class ThemeController extends ChangeNotifier {
  static const _prefsKey = 'lf_theme_mode';

  ThemeMode _mode = ThemeMode.system; // الافتراضي: حسب الجهاز
  bool _loaded = false;

  ThemeMode get mode => _mode;
  bool get loaded => _loaded;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    switch (prefs.getString(_prefsKey)) {
      case 'light':
        _mode = ThemeMode.light;
      case 'dark':
        _mode = ThemeMode.dark;
      default:
        _mode = ThemeMode.system;
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> setMode(ThemeMode mode) async {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, mode.name);
  }

  /// بيلف بين الأوضاع: فاتح ← غامق ← حسب الجهاز ← فاتح...
  Future<void> cycle() {
    return setMode(switch (_mode) {
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
      ThemeMode.system => ThemeMode.light,
    });
  }

  /// أيقونة الوضع الحالي لزر التبديل في الشاشة الرئيسية.
  IconData get icon => switch (_mode) {
        ThemeMode.light => Icons.wb_sunny,
        ThemeMode.dark => Icons.dark_mode,
        ThemeMode.system => Icons.brightness_auto,
      };
}

/// بيوفّر [ThemeController] لأي ودجت تحتها في الشجرة.
class ThemeScope extends InheritedNotifier<ThemeController> {
  const ThemeScope({
    super.key,
    required ThemeController controller,
    required super.child,
  }) : super(notifier: controller);

  static ThemeController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ThemeScope>();
    assert(scope != null, 'ThemeScope not found in widget tree');
    return scope!.notifier!;
  }
}
