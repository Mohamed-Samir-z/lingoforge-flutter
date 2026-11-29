import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// تذكير يومي الساعة 7 مساءً بالتوقيت المحلي للجهاز.
/// كل العمليات ملفوفة بـ try/catch: لو الإشعارات مش متاحة
/// أو الإذن اترفض، التطبيق يكمل عادي من غير تذكير.
class NotificationService {
  static const _prefsKey = 'lf_reminder_on';
  static const _notifId = 7;
  static const reminderHour = 19;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefsKey) ?? false;
  }

  Future<void> _init() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    // ضبط المنطقة المحلية من إزاحة الجهاز الحالية، مع خريطة
    // للمناطق المشهورة بإزاحات أنصاف/أرباع الساعة.
    try {
      final offset = DateTime.now().timeZoneOffset;
      const knownZones = <int, String>{
        210: 'Asia/Tehran', // +3:30
        270: 'Asia/Kabul', // +4:30
        330: 'Asia/Kolkata', // +5:30
        345: 'Asia/Kathmandu', // +5:45
        390: 'Asia/Yangon', // +6:30
        570: 'Australia/Adelaide', // +9:30
        630: 'Australia/Adelaide', // +10:30 (صيفي)
        -210: 'America/St_Johns', // -3:30
      };
      final name = knownZones[offset.inMinutes] ??
          (offset.inMinutes == 0
              ? 'UTC'
              : offset.inMinutes > 0
                  ? 'Etc/GMT-${offset.inHours}'
                  : 'Etc/GMT+${-offset.inHours}');
      tz.setLocalLocation(tz.getLocation(name));
    } catch (_) {
      // نكمل بـ UTC الافتراضية لو الإزاحة مش معروفة
    }
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(
      const InitializationSettings(android: androidInit),
    );
    _initialized = true;
  }

  /// تفعيل/إلغاء التذكير اليومي. بيرجع true لو الجدولة نجحت.
  Future<bool> setEnabled(bool enabled, String title, String body) async {
    final prefs = await SharedPreferences.getInstance();
    try {
      await _init();
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (!enabled) {
        await _plugin.cancel(_notifId);
        await prefs.setBool(_prefsKey, false);
        return true;
      }
      await android?.requestNotificationsPermission();
      final now = tz.TZDateTime.now(tz.local);
      var when = tz.TZDateTime(
          tz.local, now.year, now.month, now.day, reminderHour, 0);
      if (!when.isAfter(now)) {
        when = when.add(const Duration(days: 1));
      }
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
      return true;
    } catch (_) {
      await prefs.setBool(_prefsKey, false);
      return false;
    }
  }
}
