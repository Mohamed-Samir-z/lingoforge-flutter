import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_progress.dart';

/// نسخة احتياطية من تقدّم التعلّم كنص JSON يقدر المستخدم يشاركه
/// ويحفظه، واستيراده تاني على نفس الجهاز أو جهاز جديد.
///
/// ما تشمله النسخة (format v2):
/// - التقدم: المستوى، XP، النقاط، الـ streak، آخر يوم لعب،
///   الكلمات المتعلمة، سجل XP، أفضل النتائج، يوم التحدي،
///   كروت المراجعة المتباعدة، الهدف الأسبوعي، رقم schema التقدم.
/// - مكتبة القاموس: المفضلة وسجل البحث.
/// - الشارات المشاهدة.
/// - إعدادات آمنة: لغة الواجهة، المظهر، المؤثرات الصوتية،
///   وعلامة إتمام الترحيب. (التذكير اليومي غير مشمول عمدًا:
///   استيراده من غير جدولة إشعار فعليًا هيبقى حالة مضللة.)
///
/// توافق: نسخ v1 (v1.4.1) الصحيحة تُستورد، وغياب مفاتيح
/// v2 منها لا يمسح المفضلة/السجل/الشارات/الإعدادات الحالية.
///
/// قواعد الاستيراد:
/// - تحقق كامل قبل أي كتابة: app id، version مدعوم (1 أو 2)،
///   كل حقل ونوعه ونطاقه وتواريخه والـ JSON المتداخل.
/// - أي حقل مجهول (في الغلاف أو البيانات أو كارت SRS) يرفض
///   النسخة كلها — لا تجاهل صامت لحقول غير مفهومة.
/// - داخل نطاق النسخة، المفتاح الغائب يعني «كان غائبًا وقت
///   التصدير» فيُمسح عند الاستبدال؛ واجهة الإعدادات تعرض
///   معاينة بما سيُستبدل وما سيُمسح قبل التأكيد.
/// - قبل الاستبدال تُحفظ نسخة استرجاع (recovery) من الحالة
///   الحالية، وعند فشل أي كتابة يحصل rollback للحالة السابقة.
/// - فشل التحقق أو الاستيراد لا يمس التقدم الحالي.
class ProgressBackup {
  static const String appName = 'LingoForge';
  static const String appId = 'com.example.lingoforge_flutter';
  static const int currentVersion = 2;
  static const Set<int> supportedVersions = {1, 2};

  /// مفتاح نسخة الاسترجاع الداخلية؛ لا يُصدَّر ولا يُمسح بالاستيراد.
  static const String recoveryKey = 'lf_backup_recovery';

  static const int _maxTextLength = 2000000;

  /// مفاتيح نطاق v1 (نفس مفاتيح v1.4.1 بالضبط).
  static const List<String> _v1Keys = [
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

  /// مفاتيح إضافية في v2.
  static const List<String> _v2ExtraKeys = [
    'lf_progress_schema',
    'lf_dict_favs',
    'lf_dict_history',
    'lf_badges_seen',
    'lf_ui_language',
    'lf_theme_mode',
    'lf_sound_on',
    'lf_onboarded',
  ];

  static List<String> _managedKeys(int version) =>
      version == 1 ? _v1Keys : [..._v1Keys, ..._v2ExtraKeys];

  // ------------------------------------------------------------------
  // تصدير
  // ------------------------------------------------------------------

  /// بيبني نص النسخة الاحتياطية من التخزين الحالي.
  /// القيم المخزنة الفاسدة تُستبعد بدل تصدير نسخة غير قابلة
  /// للاستيراد؛ القيم السليمة تُصدَّر بصورتها المُطبَّعة.
  static Future<String> exportJson() async {
    final prefs = await SharedPreferences.getInstance();
    final data = <String, dynamic>{};
    for (final key in _managedKeys(currentVersion)) {
      final raw = prefs.get(key);
      if (raw == null) continue;
      final normalized = _validateField(key, raw);
      if (normalized != null) data[key] = normalized;
    }
    data['lf_progress_schema'] = UserProgress.schemaVersion;
    return const JsonEncoder.withIndent('  ').convert({
      'app': appName,
      'appId': appId,
      'version': currentVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'data': data,
    });
  }

  // ------------------------------------------------------------------
  // تحقق
  // ------------------------------------------------------------------

  /// تحقق كامل من نص نسخة احتياطية من غير أي كتابة.
  static BackupValidation validate(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return const BackupValidation.invalid('empty');
    if (trimmed.length > _maxTextLength) {
      return const BackupValidation.invalid('too_large');
    }
    Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (_) {
      return const BackupValidation.invalid('malformed');
    }
    if (decoded is! Map) {
      return const BackupValidation.invalid('malformed');
    }
    const envelopeKeys = {'app', 'appId', 'version', 'exportedAt', 'data'};
    for (final key in decoded.keys) {
      if (key is! String || !envelopeKeys.contains(key)) {
        return const BackupValidation.invalid('unknown_field');
      }
    }
    if (decoded['app'] != appName) {
      return const BackupValidation.invalid('wrong_app');
    }
    final rawAppId = decoded['appId'];
    if (rawAppId != null && rawAppId != appId) {
      return const BackupValidation.invalid('wrong_app');
    }
    final version = decoded['version'];
    if (version is! int || !supportedVersions.contains(version)) {
      return const BackupValidation.invalid('unsupported_version');
    }
    final exportedAt = decoded['exportedAt'];
    if (exportedAt != null &&
        (exportedAt is! String || DateTime.tryParse(exportedAt) == null)) {
      return const BackupValidation.invalid('invalid_field:exportedAt');
    }
    final rawData = decoded['data'];
    if (rawData is! Map || rawData.isEmpty) {
      return const BackupValidation.invalid('empty');
    }
    final managed = _managedKeys(version);
    final data = <String, dynamic>{};
    for (final entry in rawData.entries) {
      final key = entry.key;
      if (key is! String || !managed.contains(key)) {
        return const BackupValidation.invalid('unknown_field');
      }
      if (entry.value == null) {
        return BackupValidation.invalid('invalid_field:$key');
      }
      final normalized = _validateField(key, entry.value);
      if (normalized == null) {
        return BackupValidation.invalid('invalid_field:$key');
      }
      data[key] = normalized;
    }
    if (data.isEmpty) return const BackupValidation.invalid('empty');
    return BackupValidation.valid(
      version: version,
      data: data,
      preview: BackupPreview._from(version, data, managed),
    );
  }

  /// توافق مع الاستدعاءات القديمة: بيانات مُتحقق منها أو null.
  static Map<String, dynamic>? parse(String text) {
    final result = validate(text);
    return result.isValid ? result.data : null;
  }

  /// تحقق حقل واحد وإرجاع صورته المُطبَّعة، أو null لو غير صالح.
  static Object? _validateField(String key, Object? value) {
    switch (key) {
      case 'lf_level':
        return value is String && UserProgress.validLevels.contains(value)
            ? value
            : null;
      case 'lf_xp':
      case 'lf_points':
        return _intInRange(value, 0, 1000000000);
      case 'lf_streak':
        return _intInRange(value, 0, 36500);
      case 'lf_last_day':
      case 'lf_challenge_day':
        return _pastDay(value);
      case 'lf_learned_words':
        return _wordList(value, maxItems: 10000, lowerCase: false);
      case 'lf_xp_log':
        return _intMapJson(value,
            validKey: (k) => _pastDay(k) != null,
            maxValue: 1000000,
            maxEntries: 3650);
      case 'lf_best_scores':
        return _intMapJson(value,
            validKey: (k) => k.trim().isNotEmpty && k.length <= 50,
            maxValue: 1000000000,
            maxEntries: 100);
      case 'lf_srs_v1':
        return _srsJson(value);
      case 'lf_weekly_goal':
        return value is int && const [50, 100, 200, 350, 500].contains(value)
            ? value
            : null;
      case 'lf_progress_schema':
        return value is int && value >= 1 && value <= UserProgress.schemaVersion
            ? value
            : null;
      case 'lf_dict_favs':
        return _wordList(value, maxItems: 1000, lowerCase: true);
      case 'lf_dict_history':
        final list = _wordList(value, maxItems: 100, lowerCase: true);
        if (list == null) return null;
        return list.take(12).toList();
      case 'lf_badges_seen':
        return _wordList(value, maxItems: 100, lowerCase: false);
      case 'lf_ui_language':
        return value == 'en' || value == 'ar' ? value : null;
      case 'lf_theme_mode':
        return value == 'system' || value == 'light' || value == 'dark'
            ? value
            : null;
      case 'lf_sound_on':
      case 'lf_onboarded':
        return value is bool ? value : null;
      default:
        return null;
    }
  }

  static int? _intInRange(Object? value, int min, int max) =>
      value is int && value >= min && value <= max ? value : null;

  /// يوم yyyy-MM-dd حقيقي، مش في المستقبل (بهامش يوم لاختلاف الساعة).
  static String? _pastDay(Object? value) {
    if (value is! String || !UserProgress.isValidDay(value)) return null;
    final parts = value.split('-');
    final date =
        DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    return date.isAfter(tomorrow) ? null : value;
  }

  static List<String>? _wordList(Object? value,
      {required int maxItems, required bool lowerCase}) {
    if (value is! List || value.length > maxItems) return null;
    final seen = <String>{};
    final out = <String>[];
    for (final item in value) {
      if (item is! String) return null;
      var word = item.trim();
      if (lowerCase) word = word.toLowerCase();
      if (word.isEmpty || word.length > 100) return null;
      if (seen.add(word)) out.add(word);
    }
    return out;
  }

  static String? _intMapJson(
    Object? value, {
    required bool Function(String key) validKey,
    required int maxValue,
    required int maxEntries,
  }) {
    if (value is! String) return null;
    Object? decoded;
    try {
      decoded = jsonDecode(value);
    } catch (_) {
      return null;
    }
    if (decoded is! Map || decoded.length > maxEntries) return null;
    final out = <String, int>{};
    for (final entry in decoded.entries) {
      final key = entry.key;
      final v = entry.value;
      if (key is! String || !validKey(key)) return null;
      if (v is! int || v < 0 || v > maxValue) return null;
      out[key] = v;
    }
    return jsonEncode(out);
  }

  static String? _srsJson(Object? value) {
    if (value is! String) return null;
    Object? decoded;
    try {
      decoded = jsonDecode(value);
    } catch (_) {
      return null;
    }
    if (decoded is! Map || decoded.length > 10000) return null;
    final now = DateTime.now();
    final maxDue = DateTime(now.year, now.month, now.day + 366);
    final out = <String, Map<String, dynamic>>{};
    for (final entry in decoded.entries) {
      final word = entry.key;
      final card = entry.value;
      if (word is! String || word.trim().isEmpty || word.length > 100) {
        return null;
      }
      if (card is! Map) return null;
      // لا حقول مجهولة داخل الكارت.
      if (card.keys.any((k) => k != 'b' && k != 'd')) return null;
      final box = card['b'];
      final due = card['d'];
      if (box is! int || box < 0 || box > 6) return null;
      if (due is! String || !UserProgress.isValidDay(due)) return null;
      final parts = due.split('-');
      final dueDate = DateTime(
          int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
      if (dueDate.isAfter(maxDue)) return null;
      out[word.trim()] = {'b': box, 'd': due};
    }
    return jsonEncode(out);
  }

  // ------------------------------------------------------------------
  // استيراد واسترجاع
  // ------------------------------------------------------------------

  /// استيراد بعد تحقق كامل، مع نسخة استرجاع وrollback عند الفشل.
  /// بيرجع false من غير ما يمس أي حاجة لو النسخة غير صالحة.
  static Future<bool> importJson(String text) async {
    final result = validate(text);
    if (!result.isValid) return false;
    final data = result.data!;
    final managed = _managedKeys(result.version!);
    try {
      final prefs = await SharedPreferences.getInstance();
      // نسخة الاسترجاع بتشمل كل مفاتيح v2 حتى لو الاستيراد v1،
      // عشان الاسترجاع ما يمسحش أقسام ما كانتش في نطاق الاستيراد.
      final snapshot = _snapshot(prefs, _managedKeys(currentVersion));
      // نسخة الاسترجاع أولًا؛ لو ما اتكتبتش ما نبدأش الاستبدال.
      final recoveryWritten = await prefs.setString(
        recoveryKey,
        jsonEncode({
          'createdAt': DateTime.now().toUtc().toIso8601String(),
          'version': result.version,
          'data': snapshot,
        }),
      );
      if (!recoveryWritten) return false;
      final applied = await _apply(prefs, managed, data);
      if (!applied) {
        await _apply(prefs, managed, snapshot);
        return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static Map<String, dynamic> _snapshot(
      SharedPreferences prefs, List<String> keys) {
    final snapshot = <String, dynamic>{};
    for (final key in keys) {
      final value = prefs.get(key);
      if (value != null) snapshot[key] = value;
    }
    return snapshot;
  }

  /// كتابة [data] على [keys]: الغائب يُمسح. بيرجع false لو أي
  /// كتابة فشلت (والمستدعي مسؤول عن الـ rollback).
  static Future<bool> _apply(SharedPreferences prefs, List<String> keys,
      Map<String, dynamic> data) async {
    var allOk = true;
    for (final key in keys) {
      bool ok;
      try {
        final value = data[key];
        if (value == null) {
          ok = await prefs.remove(key);
        } else if (value is int) {
          ok = await prefs.setInt(key, value);
        } else if (value is bool) {
          ok = await prefs.setBool(key, value);
        } else if (value is double) {
          ok = await prefs.setDouble(key, value);
        } else if (value is String) {
          ok = await prefs.setString(key, value);
        } else if (value is List) {
          ok = await prefs.setStringList(
              key, value.map((e) => e.toString()).toList());
        } else {
          ok = false;
        }
      } catch (_) {
        ok = false;
      }
      allOk = allOk && ok;
    }
    return allOk;
  }

  /// هل توجد نسخة استرجاع من قبل آخر استيراد؟
  static Future<bool> hasRecovery() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.get(recoveryKey);
      return raw is String && raw.isNotEmpty && _decodeRecovery(raw) != null;
    } catch (_) {
      return false;
    }
  }

  static Map<String, dynamic>? _decodeRecovery(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final data = decoded['data'];
      if (data is! Map) return null;
      final out = <String, dynamic>{};
      final allKeys = _managedKeys(currentVersion);
      for (final entry in data.entries) {
        final key = entry.key;
        if (key is! String || !allKeys.contains(key)) return null;
        out[key] = entry.value;
      }
      return out;
    } catch (_) {
      return null;
    }
  }

  /// استرجاع الحالة اللي كانت قبل آخر استيراد، كما كانت بالضبط
  /// (حتى لو فيها قيمة فاسدة أصلًا — ده رجوع لحالة المستخدم
  /// السابقة بطلب صريح منه، مش استيراد نسخة خارجية).
  /// قبل الاسترجاع بنحفظ الحالة الحالية كنسخة استرجاع جديدة،
  /// فالعملية قابلة للعكس.
  static Future<bool> restoreRecovery() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.get(recoveryKey);
      if (raw is! String) return false;
      final snapshot = _decodeRecovery(raw);
      if (snapshot == null) return false;
      final keys = _managedKeys(currentVersion);
      final current = _snapshot(prefs, keys);
      final applied = await _apply(prefs, keys, snapshot);
      if (!applied) {
        await _apply(prefs, keys, current);
        return false;
      }
      await prefs.setString(
        recoveryKey,
        jsonEncode({
          'createdAt': DateTime.now().toUtc().toIso8601String(),
          'version': currentVersion,
          'data': current,
        }),
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}

/// نتيجة التحقق من نسخة احتياطية.
class BackupValidation {
  final bool isValid;

  /// كود خطأ ثابت للواجهة/الاختبارات، مثل `unsupported_version`
  /// أو `invalid_field:lf_xp`. null عند النجاح.
  final String? errorCode;
  final int? version;
  final Map<String, dynamic>? data;
  final BackupPreview? preview;

  const BackupValidation.invalid(this.errorCode)
      : isValid = false,
        version = null,
        data = null,
        preview = null;

  const BackupValidation.valid({
    required this.version,
    required this.data,
    required this.preview,
  })  : isValid = true,
        errorCode = null;
}

/// معاينة ما سيحدث عند الاستيراد، لعرضها قبل التأكيد.
/// الأقسام أكواد ثابتة تترجمها الواجهة: progress / srs /
/// weeklyGoal / dictionaryLibrary / badges / settings.
class BackupPreview {
  final int version;
  final String? level;
  final int? xp;
  final int learnedCount;
  final int srsCount;
  final int favoritesCount;
  final int historyCount;
  final List<String> replacedSections;
  final List<String> clearedSections;

  const BackupPreview({
    required this.version,
    required this.level,
    required this.xp,
    required this.learnedCount,
    required this.srsCount,
    required this.favoritesCount,
    required this.historyCount,
    required this.replacedSections,
    required this.clearedSections,
  });

  static const Map<String, List<String>> _sectionKeys = {
    'progress': [
      'lf_level',
      'lf_xp',
      'lf_points',
      'lf_streak',
      'lf_last_day',
      'lf_learned_words',
      'lf_xp_log',
      'lf_best_scores',
      'lf_challenge_day',
    ],
    'srs': ['lf_srs_v1'],
    'weeklyGoal': ['lf_weekly_goal'],
    'dictionaryLibrary': ['lf_dict_favs', 'lf_dict_history'],
    'badges': ['lf_badges_seen'],
    'settings': [
      'lf_ui_language',
      'lf_theme_mode',
      'lf_sound_on',
      'lf_onboarded',
    ],
  };

  factory BackupPreview._from(
      int version, Map<String, dynamic> data, List<String> managed) {
    final replaced = <String>[];
    final cleared = <String>[];
    for (final section in _sectionKeys.entries) {
      final keysInScope = section.value.where(managed.contains).toList();
      if (keysInScope.isEmpty) continue;
      if (keysInScope.any(data.containsKey)) {
        replaced.add(section.key);
      }
      // قسم هيتمسح جزئيًا أو كليًا لو أي مفتاح في نطاقه غائب.
      if (keysInScope.any((k) => !data.containsKey(k))) {
        cleared.add(section.key);
      }
    }
    int countOf(String key) {
      final value = data[key];
      return value is List ? value.length : 0;
    }

    var srsCount = 0;
    final srsRaw = data['lf_srs_v1'];
    if (srsRaw is String) {
      try {
        final decoded = jsonDecode(srsRaw);
        if (decoded is Map) srsCount = decoded.length;
      } catch (_) {
        srsCount = 0;
      }
    }
    return BackupPreview(
      version: version,
      level: data['lf_level'] as String?,
      xp: data['lf_xp'] as int?,
      learnedCount: countOf('lf_learned_words'),
      srsCount: srsCount,
      favoritesCount: countOf('lf_dict_favs'),
      historyCount: countOf('lf_dict_history'),
      replacedSections: replaced,
      clearedSections: cleared,
    );
  }
}
