import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// حالة التذكير اليومي كما يجب أن تظهر للمستخدم — لا نخلط بين
/// «المستخدم قفله» و«الإذن مرفوض» و«الجدولة فشلت مؤقتًا».
enum ReminderStatus {
  /// المستخدم لم يفعّل التذكير (أو ألغاه).
  disabled,

  /// مفعّل ومجدول فعليًا.
  enabled,

  /// إذن الإشعارات مرفوض من النظام؛ لا يُحفظ التفعيل في هذه الحالة.
  permissionDenied,

  /// تفضيل المستخدم محفوظ لكن الجدولة فشلت (فشل مؤقت غالبًا)؛
  /// ستُعاد المحاولة عند فتح التطبيق/تغيير اللغة، ولا يُلغى التفضيل بصمت.
  scheduleFailed,

  /// خدمة الإشعارات نفسها غير متاحة على هذا الجهاز/المنصة.
  unavailable,
}

/// نتيجة عملية تفعيل/إلغاء أو استعلام حالة، قابلة للعرض في الإعدادات.
class ReminderResult {
  final ReminderStatus status;

  /// الموعد القادم المجدول (وقت حائط محلي) عند النجاح.
  final DateTime? nextReminderAt;

  /// وصف الخطأ الخام للتشخيص فقط — لا يُعرض للمستخدم كما هو.
  final Object? error;

  const ReminderResult(this.status, {this.nextReminderAt, this.error});

  bool get ok =>
      status == ReminderStatus.enabled || status == ReminderStatus.disabled;
  bool get isEnabled => status == ReminderStatus.enabled;
}

/// تذكير يومي الساعة 7 مساءً بالتوقيت المحلي للجهاز.
///
/// قيد المنطقة الزمنية (موثّق بصراحة): الحزم الحالية لا تعطينا اسم
/// منطقة IANA الحقيقي للجهاز من غير dependency إضافية
/// (flutter_timezone مثلًا)، فبنستنتج المنطقة من اختصار التوقيت
/// وإزاحة الجهاز الحالية عند كل جدولة. إعادة الجدولة بتحصل عند فتح
/// التطبيق وتغيير اللغة، فلو حصل انتقال DST والتطبيق مقفول، ممكن
/// التذكير يتحرك ساعة لحد أول فتح للتطبيق بعده. المناطق ذات
/// الإزاحات الكسرية المعروفة والاختصارات الشائعة (EET/EEST لمصر
/// مثلًا) بتتربط بمناطق IANA حقيقية بتحترم DST.
class NotificationService {
  static const _prefsKey = 'lf_reminder_on';
  static const _notifId = 7;
  static const reminderHour = 19;
  static const reminderMinute = 0;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _pluginInitialized = false;
  bool _tzInitialized = false;
  ReminderResult _lastResult = const ReminderResult(ReminderStatus.disabled);

  /// آخر نتيجة معروفة — تقدر شاشة الإعدادات تعرضها فورًا.
  ReminderResult get lastResult => _lastResult;

  // ---------- منطق نقي قابل للاختبار ----------

  /// أقرب موعد تذكير (اليوم 19:00 لو لسه مجاش، وإلا بكرة نفس
  /// وقت الحائط — بنبني تاريخ اليوم التالي صراحة بدل إضافة 24 ساعة
  /// عشان انتقالات DST متزوّدش/تنقّص ساعة).
  static DateTime nextReminderTime(DateTime now,
      {int hour = reminderHour, int minute = reminderMinute}) {
    final today = DateTime(now.year, now.month, now.day, hour, minute);
    if (today.isAfter(now)) return today;
    return DateTime(now.year, now.month, now.day + 1, hour, minute);
  }

  /// ربط اختصار توقيت الجهاز بمنطقة IANA حقيقية (بتحترم DST)
  /// لما يكون الاختصار غير ملتبس بما يكفي.
  static const _abbreviationZones = <String, String>{
    'EET': 'Africa/Cairo',
    'EEST': 'Africa/Cairo',
    'CET': 'Europe/Berlin',
    'CEST': 'Europe/Berlin',
    'GMT': 'Europe/London',
    'BST': 'Europe/London',
    'IST': 'Asia/Kolkata', // +5:30 بيأكدها فحص الإزاحة تحت
    'JST': 'Asia/Tokyo',
    'KST': 'Asia/Seoul',
    'SAST': 'Africa/Johannesburg',
    'MSK': 'Europe/Moscow',
    'TRT': 'Europe/Istanbul',
    'PKT': 'Asia/Karachi',
    'AEST': 'Australia/Sydney',
    'AEDT': 'Australia/Sydney',
    'ACST': 'Australia/Adelaide',
    'ACDT': 'Australia/Adelaide',
    'AWST': 'Australia/Perth',
    'NZST': 'Pacific/Auckland',
    'NZDT': 'Pacific/Auckland',
    'EST': 'America/New_York',
    'EDT': 'America/New_York',
    'CST': 'America/Chicago',
    'CDT': 'America/Chicago',
    'MST': 'America/Denver',
    'MDT': 'America/Denver',
    'PST': 'America/Los_Angeles',
    'PDT': 'America/Los_Angeles',
    'AKST': 'America/Anchorage',
    'AKDT': 'America/Anchorage',
    'HST': 'Pacific/Honolulu',
  };

  /// مناطق معروفة بإزاحات كسرية (نصف/ربع ساعة).
  static const _fractionalOffsetZones = <int, String>{
    210: 'Asia/Tehran', // +3:30
    270: 'Asia/Kabul', // +4:30
    330: 'Asia/Kolkata', // +5:30
    345: 'Asia/Kathmandu', // +5:45
    390: 'Asia/Yangon', // +6:30
    525: 'Australia/Eucla', // +8:45
    570: 'Australia/Adelaide', // +9:30
    630: 'Australia/Adelaide', // +10:30 (صيفي)
    765: 'Pacific/Chatham', // +12:45
    825: 'Pacific/Chatham', // +13:45 (صيفي)
    -150: 'America/St_Johns', // -2:30 (صيفي)
    -210: 'America/St_Johns', // -3:30
  };

  /// اسم منطقة IANA المستنتج من اختصار التوقيت + الإزاحة الحالية.
  /// الاختصار بيُقبل بس لو إزاحته متوافقة مع المنطقة المرشحة
  /// (بيتحقق منه بره بالـ timezone db)؛ هنا منطق نقي: IST مثلًا
  /// لا تُقبل إلا مع +5:30 لأنها ملتبسة (الهند/أيرلندا/إسرائيل).
  static String zoneNameFor({required Duration offset, String? abbreviation}) {
    final abbr = abbreviation?.trim().toUpperCase();
    if (abbr != null && abbr.isNotEmpty) {
      if (abbr == 'IST') {
        if (offset.inMinutes == 330) return 'Asia/Kolkata';
      } else if (abbr == 'CST' && offset.inMinutes == 480) {
        return 'Asia/Shanghai'; // CST الصينية +8 مش أمريكا
      } else {
        final zone = _abbreviationZones[abbr];
        if (zone != null) return zone;
      }
    }
    final fractional = _fractionalOffsetZones[offset.inMinutes];
    if (fractional != null) return fractional;
    if (offset.inMinutes == 0) return 'UTC';
    if (offset.inMinutes % 60 == 0) {
      final hours = offset.inHours;
      return hours > 0 ? 'Etc/GMT-$hours' : 'Etc/GMT+${-hours}';
    }
    // إزاحة كسرية غير معروفة: أقرب ساعة كاملة بدل الفشل لـ UTC
    // (خطأ أقصاه 30 دقيقة بدل ساعات)، وده قيد موثّق فوق.
    final rounded = (offset.inMinutes / 60).round();
    if (rounded == 0) return 'UTC';
    return rounded > 0 ? 'Etc/GMT-$rounded' : 'Etc/GMT+${-rounded}';
  }

  /// تجميع الحالة من مدخلات واضحة — نقي وقابل للاختبار.
  static ReminderStatus statusFor({
    required bool preferenceOn,
    required bool? permissionGranted,
    required bool? scheduled,
  }) {
    if (!preferenceOn) return ReminderStatus.disabled;
    if (permissionGranted == false) return ReminderStatus.permissionDenied;
    if (scheduled == false) return ReminderStatus.scheduleFailed;
    return ReminderStatus.enabled;
  }

  // ---------- التهيئة ----------

  Future<bool> _init() async {
    try {
      if (!_tzInitialized) {
        tzdata.initializeTimeZones();
        _tzInitialized = true;
      }
      // بنعيد استنتاج المنطقة عند كل جدولة (مش مرة واحدة) عشان
      // أي تغيير DST/سفر يتلقط عند إعادة الجدولة التالية.
      _resolveLocalZone();
      if (!_pluginInitialized) {
        const androidInit =
            AndroidInitializationSettings('@mipmap/ic_launcher');
        final ok = await _plugin.initialize(
          const InitializationSettings(android: androidInit),
        );
        // initialize بترجع bool? — null على منصات بلا تنفيذ.
        _pluginInitialized = ok ?? false;
        if (!_pluginInitialized) return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  void _resolveLocalZone() {
    final now = DateTime.now();
    final candidate = zoneNameFor(
      offset: now.timeZoneOffset,
      abbreviation: now.timeZoneName,
    );
    try {
      final location = tz.getLocation(candidate);
      // تحقق: إزاحة المنطقة المرشحة دلوقتي لازم تطابق إزاحة الجهاز،
      // وإلا الاختصار كان ملتبسًا فنرجع لاستنتاج الإزاحة فقط.
      final zoneOffset = tz.TZDateTime.now(location).timeZoneOffset;
      if (zoneOffset == now.timeZoneOffset) {
        tz.setLocalLocation(location);
        return;
      }
    } catch (_) {
      // نكمل بالبديل تحت
    }
    try {
      tz.setLocalLocation(
          tz.getLocation(zoneNameFor(offset: now.timeZoneOffset)));
    } catch (_) {
      // آخر بديل: UTC الافتراضية في الحزمة
    }
  }

  // ---------- API ----------

  /// تفضيل المستخدم المحفوظ فقط (مش دليل إن الإذن/الجدولة سليمين —
  /// للحالة الحقيقية استخدم [status]).
  Future<bool> isEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_prefsKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// الحالة الحقيقية القابلة للعرض: تفضيل + إذن + وجود جدولة.
  Future<ReminderResult> status() async {
    final preferenceOn = await isEnabled();
    if (!preferenceOn) {
      return _lastResult = const ReminderResult(ReminderStatus.disabled);
    }
    if (!await _init()) {
      return _lastResult = const ReminderResult(ReminderStatus.unavailable);
    }
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final permission = await android?.areNotificationsEnabled();
      bool? scheduled;
      try {
        final pending = await _plugin.pendingNotificationRequests();
        scheduled = pending.any((r) => r.id == _notifId);
      } catch (_) {
        scheduled = null; // مش قادرين نتحقق — منفترضش فشل
      }
      final result = ReminderResult(
        statusFor(
          preferenceOn: true,
          permissionGranted: permission,
          scheduled: scheduled,
        ),
        nextReminderAt: nextReminderTime(DateTime.now()),
      );
      return _lastResult = result;
    } catch (e) {
      return _lastResult = ReminderResult(ReminderStatus.unavailable, error: e);
    }
  }

  /// تفعيل/إلغاء التذكير مع نتيجة حقيقية:
  /// - رفض الإذن ⇒ لا يُحفظ enabled وترجع [ReminderStatus.permissionDenied].
  /// - فشل جدولة مؤقت ⇒ يُحفظ تفضيل المستخدم وترجع
  ///   [ReminderStatus.scheduleFailed] عشان تتعاد المحاولة لاحقًا
  ///   بدل إلغاء التفضيل بصمت.
  Future<ReminderResult> setEnabledWithStatus(
      bool enabled, String title, String body) async {
    final prefs = await SharedPreferences.getInstance();
    if (!enabled) {
      Object? cancelError;
      try {
        if (await _init()) await _plugin.cancel(_notifId);
      } catch (e) {
        cancelError = e;
      }
      // نية المستخدم واضحة: نحفظ الإلغاء حتى لو إلغاء الجدولة فشل،
      // لكن بنبلّغ بالخطأ في النتيجة.
      await prefs.setBool(_prefsKey, false);
      return _lastResult =
          ReminderResult(ReminderStatus.disabled, error: cancelError);
    }

    if (!await _init()) {
      // الخدمة غير متاحة مؤقتًا: نحفظ التفضيل لإعادة المحاولة.
      await prefs.setBool(_prefsKey, true);
      return _lastResult = const ReminderResult(ReminderStatus.unavailable);
    }

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    bool? granted;
    try {
      granted = await android?.requestNotificationsPermission();
      // بعض الأجهزة/الإصدارات بترجع null؛ نتحقق من الحالة الفعلية.
      granted ??= await android?.areNotificationsEnabled();
    } catch (e) {
      await prefs.setBool(_prefsKey, true);
      return _lastResult =
          ReminderResult(ReminderStatus.scheduleFailed, error: e);
    }
    if (granted == false) {
      // رفض صريح: لا نحفظ enabled.
      await prefs.setBool(_prefsKey, false);
      return _lastResult =
          const ReminderResult(ReminderStatus.permissionDenied);
    }

    final next = nextReminderTime(DateTime.now());
    try {
      final when = tz.TZDateTime(tz.local, next.year, next.month, next.day,
          reminderHour, reminderMinute);
      await _plugin.zonedSchedule(
        _notifId,
        title,
        body,
        when,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'lf_daily_reminder',
            'Daily reminder',
            channelDescription: 'Daily learning reminder',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
      await prefs.setBool(_prefsKey, true);
      return _lastResult =
          ReminderResult(ReminderStatus.enabled, nextReminderAt: next);
    } catch (e) {
      // فشل مؤقت: التفضيل يفضل محفوظًا وتتعاد الجدولة عند الفتح.
      await prefs.setBool(_prefsKey, true);
      return _lastResult = ReminderResult(ReminderStatus.scheduleFailed,
          nextReminderAt: next, error: e);
    }
  }

  /// API القديم محفوظ للتوافق: true بس لو الحالة النهائية مطابقة
  /// لطلب المستخدم (مفعّل ومجدول، أو ملغي).
  Future<bool> setEnabled(bool enabled, String title, String body) async {
    final result = await setEnabledWithStatus(enabled, title, body);
    return enabled
        ? result.isEnabled
        : result.status == ReminderStatus.disabled;
  }
}
