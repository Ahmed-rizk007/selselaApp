import 'package:material_ui/material_ui.dart';

import '../core/utils/reminder_plan.dart';
import '../data/models/habit.dart';
import '../data/services/json_file_storage.dart';
import '../data/services/reminder_service.dart';

/// حالة التذكير اليومي: مفعّل ولا لا، ووقته، ومحفوظة محليًا
/// في نفس ملف الإعدادات مع المظهر (بدمج، من غير ما نمسح بعض).
class ReminderStore extends ChangeNotifier {
  ReminderStore({JsonFileStorage? storage, ReminderService? service})
      : _storage = storage ?? JsonFileStorage('settings.json'),
        _service = service ?? ReminderService();

  final JsonFileStorage _storage;
  final ReminderService _service;

  bool _enabled = false;
  int _hour = 20;
  int _minute = 0;
  String? _errorMessage;

  bool get enabled => _enabled;
  int get hour => _hour;
  int get minute => _minute;
  String? get errorMessage => _errorMessage;

  /// الوقت بصيغة عربية مقروءة للإعدادات.
  String get timeLabel {
    final int hour12 = _hour % 12 == 0 ? 12 : _hour % 12;
    final String period = _hour < 12 ? 'صباحًا' : 'مساءً';
    final String minuteText = _minute.toString().padLeft(2, '0');
    return '$hour12:$minuteText $period';
  }

  Future<void> load() async {
    final Object? raw = await _storage.read();
    if (raw is Map) {
      _enabled = raw['reminderEnabled'] == true;
      final Object? hour = raw['reminderHour'];
      final Object? minute = raw['reminderMinute'];
      if (hour is num && hour >= 0 && hour <= 23) _hour = hour.toInt();
      if (minute is num && minute >= 0 && minute <= 59) {
        _minute = minute.toInt();
      }
      notifyListeners();
    }
  }

  /// تفعيل التذكير: بيطلب إذن الإشعارات دلوقتي (وقت التفعيل).
  /// لو اترفض، التذكير يفضل مقفول وبرسالة عربية واضحة.
  Future<bool> enable(List<Habit> habits) async {
    _errorMessage = null;
    bool granted = false;
    try {
      granted = await _service.requestPermission();
    } catch (_) {
      granted = false;
    }
    if (!granted) {
      _errorMessage =
          'إذن الإشعارات اترفض، فالتذكير مش هيشتغل. فعّله من إعدادات الجهاز لو عايز التذكير يوصل.';
      notifyListeners();
      return false;
    }
    _enabled = true;
    notifyListeners();
    await _persist();
    await reschedule(habits);
    return true;
  }

  Future<void> disable() async {
    _enabled = false;
    _errorMessage = null;
    notifyListeners();
    await _persist();
    try {
      await _service.cancelAll();
    } catch (_) {
      // إلغاء التنبيهات فشل على المنصة: الإعداد مقفول أصلًا،
      // وأي تنبيه قديم هيتلغي مع أول إعادة جدولة جاية.
    }
  }

  Future<void> setTime(int hour, int minute, List<Habit> habits) async {
    _hour = hour;
    _minute = minute;
    notifyListeners();
    await _persist();
    await reschedule(habits);
  }

  /// إعادة جدولة بملخص محدّث. بتتنادى لما العادات تتغير أو
  /// التطبيق يفتح، وبتعدي بهدوء لو التذكير مقفول أو المنصة رفضت.
  Future<void> reschedule(List<Habit> habits) async {
    if (!_enabled) return;
    try {
      await _service.scheduleDaily(
        hour: _hour,
        minute: _minute,
        todayBody: ReminderPlan.summaryBody(habits),
      );
    } catch (_) {
      // الجدولة فشلت (منصة مش مدعومة مثلًا): التطبيق يكمل عادي،
      // والتذكير هيتجدول تاني مع أول تغيير أو فتح جاي.
    }
  }

  Future<void> _persist() async {
    final Object? raw = await _storage.read();
    final Map<String, dynamic> settings = <String, dynamic>{
      if (raw is Map)
        for (final MapEntry<dynamic, dynamic> entry in raw.entries)
          entry.key.toString(): entry.value,
      'reminderEnabled': _enabled,
      'reminderHour': _hour,
      'reminderMinute': _minute,
    };
    await _storage.write(settings);
  }
}
