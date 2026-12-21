import 'package:flutter_test/flutter_test.dart';
import 'package:selsela/core/utils/day_key.dart';
import 'package:selsela/core/utils/reminder_plan.dart';
import 'package:selsela/data/models/habit.dart';

/// اختبارات منطق التذكير اليومي: نص الملخص ومواعيد الجدولة.
void main() {
  final DateTime today = DateTime(2026, 12, 21, 18);

  Habit habit(
    String id,
    String name,
    Set<String> doneDays, {
    bool deleted = false,
    int weeklyGoal = 7,
  }) {
    return Habit(
      id: id,
      name: name,
      iconIndex: 0,
      colorValue: 0xFF2E9E6B,
      createdAt: DayKey.addDays(today, -30),
      doneDays: doneDays,
      deleted: deleted,
      weeklyGoal: weeklyGoal,
    );
  }

  String key(int daysAgo) => DayKey.of(DayKey.addDays(today, -daysAgo));

  group('نص ملخص التذكير', () {
    test('بيذكر اللي لسه متسجلش وأعلى عادة خطرًا', () {
      final String body = ReminderPlan.summaryBody(<Habit>[
        habit('h1', 'قراءة', <String>{key(0), key(1), key(2)}),
        habit('h2', 'تمرين', <String>{key(5)}),
        habit('h3', 'ماء', <String>{key(1), key(2), key(3)}),
      ], today: today);
      expect(body, contains('لسه عندك 2 عادات'));
      expect(body, contains('«تمرين»'));
      expect(body, contains('أخطرهم «تمرين»'));
      expect(body, isNot(contains('«قراءة»')));
    });

    test('كل العادات متسجلة بيقول السلاسل في أمان', () {
      final String body = ReminderPlan.summaryBody(<Habit>[
        habit('h1', 'قراءة', <String>{key(0)}),
      ], today: today);
      expect(body, contains('محققة هدف أسبوعها'));
    });

    test('اللي حققت هدف أسبوعها مش بتتذكر في التذكير', () {
      // الاثنين ٢١ ديسمبر: الأسبوع بدأ السبت ١٩، والتمرين هدفه ٣
      // واتسجل السبت والأحد والاثنين؟ لأ — السبت والأحد بس + الجمعة
      // اللي فاتت مش من الأسبوع. بنسجل ١٩ و٢٠ و٢١؟ النهاردة ٢١
      // متسجل، فبنخلي الهدف ٢ ومتحقق من غير تسجيل النهاردة.
      final String body = ReminderPlan.summaryBody(<Habit>[
        habit('h1', 'تمرين', <String>{key(2), key(1)}, weeklyGoal: 2),
        habit('h2', 'قراءة', <String>{key(1)}),
      ], today: today);
      expect(body, contains('لسه عندك 1 عادة'));
      expect(body, isNot(contains('«تمرين»')));
    });

    test('مفيش عادات بيقترح أول عادة، والمحذوفة مش بتتحسب', () {
      expect(
        ReminderPlan.summaryBody(<Habit>[], today: today),
        contains('لسه معندكش عادات'),
      );
      final String body = ReminderPlan.summaryBody(<Habit>[
        habit('h1', 'قراءة', <String>{key(0)}),
        habit('h2', 'تمرين', <String>{}, deleted: true),
      ], today: today);
      expect(body, contains('محققة هدف أسبوعها'));
    });
  });

  group('مواعيد الجدولة', () {
    test('الوقت لسه مجاش النهاردة يبقى أول معاد النهاردة', () {
      final List<DateTime> dates = ReminderPlan.nextOccurrences(
        hour: 20,
        minute: 0,
        now: DateTime(2026, 12, 21, 18, 30),
      );
      expect(dates.length, 7);
      expect(dates.first, DateTime(2026, 12, 21, 20));
      expect(dates[1], DateTime(2026, 12, 22, 20));
      expect(dates.last, DateTime(2026, 12, 27, 20));
    });

    test('الوقت عدى النهاردة يبقى أول معاد بكرة', () {
      final List<DateTime> dates = ReminderPlan.nextOccurrences(
        hour: 8,
        minute: 15,
        now: DateTime(2026, 12, 21, 18, 30),
        count: 3,
      );
      expect(dates.first, DateTime(2026, 12, 22, 8, 15));
      expect(dates.last, DateTime(2026, 12, 24, 8, 15));
    });
  });
}
