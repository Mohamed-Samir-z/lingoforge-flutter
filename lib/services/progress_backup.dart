import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// نسخة احتياطية من تقدّم التعلّم: تصدير كل مفاتيح التقدّم
/// (المستوى، XP، الكلمات، سجل XP، أفضل النتائج، كروت المراجعة
/// المتباعدة، الهدف الأسبوعي) كنص JSON يقدر المستخدم يشاركه
/// ويحفظه، واستيراده تاني على نفس الجهاز أو جهاز جديد.
///
/// بنشتغل على مفاتيح shared_preferences مباشرة عشان النسخة
/// تشمل كل حاجة من غير ما نعدّي على الكلاسات.
class ProgressBackup {
  static const _keys = <String>[
    'lf_level',
    'lf_xp',
    'lf_points',
    'lf_streak',
    'lf_last_day',
    'lf_learned_words',
    'lf_xp_log',
    'lf_best_scores',
    'lf_challenge_day',
    'lf_srs_v1',
    'lf_weekly_goal',
  ];

  static const int _formatVersion = 1;

  /// بيبني نص النسخة الاحتياطية من التخزين الحالي.
  static Future<String> exportJson() async {
    final prefs = await SharedPreferences.getInstance();
    final data = <String, dynamic>{};
    for (final key in _keys) {
      final value = prefs.get(key);
      if (value != null) data[key] = value;
    }
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'LingoForge',
      'version': _formatVersion,
      'data': data,
    });
  }

  /// بيتحقق من نص نسخة احتياطية ويرجع بياناتها، أو null لو
  /// النص مش نسخة LingoForge سليمة.
  static Map<String, dynamic>? parse(String text) {
    try {
      final decoded = jsonDecode(text) as Map<String, dynamic>;
      if (decoded['app'] != 'LingoForge') return null;
      final data = decoded['data'];
      if (data is! Map<String, dynamic>) return null;
      // لازم على الأقل مفتاح واحد معروف
      if (!data.keys.any(_keys.contains)) return null;
      return data;
    } catch (_) {
      return null;
    }
  }

  /// بيكتب بيانات نسخة احتياطية في التخزين (بيستبدل الحالي).
  static Future<bool> importJson(String text) async {
    final data = parse(text);
    if (data == null) return false;
    final prefs = await SharedPreferences.getInstance();
    for (final key in _keys) {
      final value = data[key];
      if (value == null) {
        await prefs.remove(key);
      } else if (value is int) {
        await prefs.setInt(key, value);
      } else if (value is String) {
        await prefs.setString(key, value);
      } else if (value is List) {
        await prefs.setStringList(
            key, value.map((e) => e.toString()).toList());
      }
    }
    return true;
  }
}
