import 'package:flutter_test/flutter_test.dart';
import 'package:selsela/core/utils/day_key.dart';
import 'package:selsela/core/utils/habit_stats.dart';

/// اختبارات منطق السلسلة — الجزء الأهم في التطبيق.
void main() {
  // بنثبّت "النهاردة" عشان الاختبار يبقى ثابت ومش بيتأثر بالتاريخ.
  final DateTime today = DateTime(2026, 12, 11);

  String key(int daysAgo) => DayKey.of(DayKey.addDays(today, -daysAgo));

  group('DayKey', () {
    test('بيولّد مفتاح بصيغة سنة-شهر-يوم', () {
      expect(DayKey.of(DateTime(2026, 1, 5)), '2026-01-05');
    });

    test('بيرجع نفس التاريخ لما نفك المفتاح', () {
      expect(DayKey.parse('2026-01-05'), DateTime(2026, 1, 5));
    });

    test('ترتيب الأسبوع يبدأ بالسبت', () {
      expect(DayKey.weekdayIndex(DateTime(2026, 12, 12)), 0); // سبت
      expect(DayKey.weekdayIndex(DateTime(2026, 12, 18)), 6); // جمعة
    });
  });

  group('السلسلة الحالية', () {
    test('صفر لو مفيش أي يوم', () {
      expect(HabitStats.currentStreak(<String>{}, today: today), 0);
    });

    test('بتعدّ الأيام المتتالية اللي آخرها النهاردة', () {
      final Set<String> days = <String>{key(0), key(1), key(2)};
      expect(HabitStats.currentStreak(days, today: today), 3);
    });

    test('بتفضل حيّة لو النهاردة لسه ما اتسجّلش وإمبارح متسجّل', () {
      final Set<String> days = <String>{key(1), key(2)};
      expect(HabitStats.currentStreak(days, today: today), 2);
    });

    test('بتتكسر لو آخر يومين مش متسجلين', () {
      final Set<String> days = <String>{key(2), key(3), key(4)};
      expect(HabitStats.currentStreak(days, today: today), 0);
    });

    test('بتقف عند أول فجوة', () {
      final Set<String> days = <String>{key(0), key(1), key(3), key(4)};
      expect(HabitStats.currentStreak(days, today: today), 2);
    });
  });

  group('أفضل سلسلة', () {
    test('بترجّع أطول سلسلة في التاريخ كله', () {
      final Set<String> days = <String>{
        key(10),
        key(9),
        key(8),
        key(7),
        key(3),
        key(2),
      };
      expect(HabitStats.bestStreak(days), 4);
    });

    test('صفر لو مفيش أيام', () {
      expect(HabitStats.bestStreak(<String>{}), 0);
    });

    test('يوم واحد بس = سلسلة ١', () {
      expect(HabitStats.bestStreak(<String>{key(5)}), 1);
    });
  });

  group('نسبة الالتزام', () {
    test('بتحسب عدد الأيام خلال آخر N يوم', () {
      final Set<String> days = <String>{key(0), key(1), key(2)};
      expect(HabitStats.completedInLast(days, 7, today: today), 3);
    });

    test('بتتجاهل الأيام الأقدم من المدة', () {
      final Set<String> days = <String>{key(0), key(30)};
      expect(HabitStats.completedInLast(days, 7, today: today), 1);
    });

    test('نسبة ٧ أيام بتطلع صح', () {
      final Set<String> days = <String>{key(0), key(1), key(2), key(3)};
      expect(
        HabitStats.rateInLast(days, 7, today: today),
        closeTo(4 / 7, 1e-9),
      );
    });

    test('آخر ٧ أيام كـ bool', () {
      // النهاردة متسجّل، وقبله بيومين متسجّل كمان.
      final Set<String> days = <String>{key(0), key(2)};
      expect(HabitStats.lastDays(days, 7, today: today), <bool>[
        false,
        false,
        false,
        false,
        true,
        false,
        true,
      ]);
    });
  });

  group('الهدف الأسبوعي المرن', () {
    // النهاردة الجمعة ١١ ديسمبر، الأسبوع بدأ السبت ٥ ديسمبر.
    test('السلسلة أسابيع محققة الهدف والحالي المفتوح مش بيكسرها', () {
      final Set<String> days = <String>{
        // الأسبوع الحالي: مرتين من هدف ٣ (لسه مفتوح)
        key(0), key(2),
        // الأسبوع اللي فات: ٣ مرات
        key(7), key(9), key(11),
        // اللي قبله: ٣ مرات
        key(14), key(16), key(18),
        // اللي قبله: مرة واحدة (بيكسر)
        key(21),
      };
      expect(HabitStats.currentStreak(days, today: today, weeklyGoal: 3), 2);
      expect(HabitStats.bestStreak(days, weeklyGoal: 3, today: today), 2);
      // تحقيق هدف الأسبوع الحالي بيضيفه للسلسلة.
      final Set<String> met = <String>{...days, key(4)};
      expect(HabitStats.currentStreak(met, today: today, weeklyGoal: 3), 3);
    });

    test('نسبة الالتزام مقاسة على الهدف', () {
      final Set<String> days = <String>{key(1), key(3), key(5)};
      expect(HabitStats.rateInLast(days, 7, today: today, weeklyGoal: 3), 1);
      expect(
        HabitStats.rateInLast(days, 7, today: today),
        closeTo(3 / 7, 1e-9),
      );
    });

    test('هدف الأسبوع اتحقق من غير تسجيل النهاردة', () {
      final Set<String> days = <String>{key(1), key(2), key(3)};
      expect(
        HabitStats.goalMetThisWeek(days, weeklyGoal: 3, today: today),
        isTrue,
      );
      expect(HabitStats.currentWeekCount(days, today: today), 3);
    });
  });
}
