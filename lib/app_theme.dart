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
    String? saved;
    try {
      final prefs = await SharedPreferences.getInstance();
      saved = prefs.getString(_prefsKey);
    } catch (_) {
      saved = null; // قيمة تالفة/نوع غلط: نكمل بالافتراضي بدل الانهيار
    }
    switch (saved) {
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
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, mode.name);
    } catch (_) {
      // الاختيار شغال في الجلسة حتى لو الحفظ فشل
    }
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

/// ألوان تغذية راجعة دلالية (نجاح) كإضافة ثيم — بديل ألوان
/// Colors.green الخام، بتباين مقروء في الوضعين الفاتح والغامق.
/// ألوان الخطأ بتتاخد من colorScheme.errorContainer/onErrorContainer.
class FeedbackColors extends ThemeExtension<FeedbackColors> {
  final Color success;
  final Color onSuccess;
  final Color successContainer;
  final Color onSuccessContainer;

  const FeedbackColors({
    required this.success,
    required this.onSuccess,
    required this.successContainer,
    required this.onSuccessContainer,
  });

  static const light = FeedbackColors(
    success: Color(0xFF2E7D32),
    onSuccess: Colors.white,
    successContainer: Color(0xFFC8E6C9),
    onSuccessContainer: Color(0xFF1B5E20),
  );

  static const dark = FeedbackColors(
    success: Color(0xFF81C784),
    onSuccess: Color(0xFF0D2812),
    successContainer: Color(0xFF274A2B),
    onSuccessContainer: Color(0xFFA5D6A7),
  );

  @override
  FeedbackColors copyWith({
    Color? success,
    Color? onSuccess,
    Color? successContainer,
    Color? onSuccessContainer,
  }) {
    return FeedbackColors(
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
    );
  }

  @override
  FeedbackColors lerp(ThemeExtension<FeedbackColors>? other, double t) {
    if (other is! FeedbackColors) return this;
    return FeedbackColors(
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      successContainer:
          Color.lerp(successContainer, other.successContainer, t)!,
      onSuccessContainer:
          Color.lerp(onSuccessContainer, other.onSuccessContainer, t)!,
    );
  }
}

extension FeedbackColorsX on ThemeData {
  /// ألوان النجاح الدلالية للثيم الحالي.
  FeedbackColors get feedback =>
      extension<FeedbackColors>() ?? FeedbackColors.light;
}
