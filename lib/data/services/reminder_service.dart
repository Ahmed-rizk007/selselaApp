import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../core/utils/reminder_plan.dart';

/// خدمة التذكير اليومي المحلي.
///
/// كلها على الجهاز: حزمة flutter_local_notifications المجانية
/// مفتوحة المصدر، من غير سيرفر ومن غير أي خدمة مدفوعة.
/// إذن الإشعارات بيُطلب عند تفعيل المستخدم للتذكير بس، مش عند
/// أول تشغيل، ورفضه مش بيوقع التطبيق.
class ReminderService {
  ReminderService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  /// معرفات ثابتة لتنبيهات الأسبوع المجدولة، عشان إعادة الجدولة
  /// تستبدل القديم بدل ما تكدّس تنبيهات فوق بعض.
  static const int _baseId = 7100;
  static const int _scheduledDays = 7;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    final InitializationSettings settings = InitializationSettings(
      android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
      // من غير طلب إذن عند التهيئة: الإذن بيُطلب عند التفعيل بس.
      iOS: const DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
      macOS: const DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
      linux: const LinuxInitializationSettings(defaultActionName: 'فتح سِلسلة'),
    );
    await _plugin.initialize(settings: settings);
    _initialized = true;
  }

  /// طلب إذن الإشعارات من النظام. بيرجع true لو اتمنح أو المنصة
  /// مش محتاجة إذن، وfalse لو المستخدم رفض.
  Future<bool> requestPermission() async {
    await _ensureInitialized();
    final AndroidFlutterLocalNotificationsPlugin? android =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final IOSFlutterLocalNotificationsPlugin? ios =
        _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      return await ios.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    final MacOSFlutterLocalNotificationsPlugin? macos =
        _plugin.resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin>();
    if (macos != null) {
      return await macos.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    return true;
  }

  /// جدولة التذكير اليومي لأسبوع قدام عند الوقت المطلوب.
  /// أول تنبيه بنص ملخص النهاردة، والباقي بنص عام لحد ما
  /// التطبيق يفتح ويعيد الجدولة بملخص جديد.
  ///
  /// الجدولة غير دقيقة (inexact) عمدًا: مش محتاجة إذن المنبهات
  /// الدقيقة، وأندرويد ممكن يأخرها دقايق بسيطة حسب البطارية.
  Future<void> scheduleDaily({
    required int hour,
    required int minute,
    required String todayBody,
  }) async {
    await _ensureInitialized();
    await cancelAll();
    final List<DateTime> occurrences = ReminderPlan.nextOccurrences(
      hour: hour,
      minute: minute,
      now: DateTime.now(),
      count: _scheduledDays,
    );
    for (int i = 0; i < occurrences.length; i++) {
      final String body = i == 0 ? todayBody : ReminderPlan.genericBody;
      await _plugin.zonedSchedule(
        id: _baseId + i,
        title: 'تذكير سِلسلة اليومي',
        body: body,
        // بنحوّل اللحظة المحلية لـUTC عشان توصل في وقتها الصح
        // على أي منطقة زمنية من غير قاعدة بيانات مناطق.
        scheduledDate: tz.TZDateTime.from(occurrences[i], tz.UTC),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'selsela_daily_reminder',
            'تذكير العادات اليومي',
            channelDescription: 'تنبيه يومي بملخص عادات النهاردة وأعلى خطر',
            importance: Importance.high,
            priority: Priority.high,
            styleInformation: BigTextStyleInformation(body),
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
          macOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  Future<void> cancelAll() async {
    await _ensureInitialized();
    for (int i = 0; i < _scheduledDays; i++) {
      await _plugin.cancel(id: _baseId + i);
    }
  }
}
