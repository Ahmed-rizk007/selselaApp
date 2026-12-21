import 'dart:math' as math;

import 'day_key.dart';

/// كل حسابات "السلسلة" بتاعة العادة.
///
/// الحسابات دي دوال خالصة (Pure Functions) بتشتغل على مجموعة تواريخ فقط
/// ومش بتعرف أي حاجة عن واجهة المستخدم — عشان كده سهل جداً نكتب عليها
/// اختبارات في `test/habit_stats_test.dart`.
class HabitStats {
  const HabitStats._();

  /// السلسلة الحالية: عدد الأيام المتتالية اللي اتسجّلت وآخرها النهاردة
  /// أو إمبارح.
  ///
  /// لو النهاردة لسه ما اتسجّلش، السلسلة لسه "حيّة" لو إمبارح متسجّل.
  /// لو الاتنين فاضيين يبقى السلسلة اتكسرت → صفر.
  /// بداية الأسبوع (السبت) اللي فيه [day] — التقويم المصري.
  static DateTime weekStart(DateTime day) =>
      DayKey.addDays(day, -DayKey.weekdayIndex(day));

  /// عدد التسجيلات في الأسبوع اللي بيبدأ بـ[start].
  static int countInWeek(Set<String> days, DateTime start) {
    var total = 0;
    for (var i = 0; i < 7; i++) {
      if (days.contains(DayKey.of(DayKey.addDays(start, i)))) total++;
    }
    return total;
  }

  /// تسجيلات الأسبوع الحالي وهدف الأسبوع اتحقق ولا لأ.
  static int currentWeekCount(Set<String> days, {DateTime? today}) =>
      countInWeek(days, weekStart(today ?? DayKey.today()));

  static bool goalMetThisWeek(
    Set<String> days, {
    required int weeklyGoal,
    DateTime? today,
  }) => currentWeekCount(days, today: today) >= weeklyGoal.clamp(1, 7);

  static int currentStreak(
    Set<String> days, {
    DateTime? today,
    int weeklyGoal = 7,
    DateTime? createdAt,
  }) {
    if (days.isEmpty) return 0;
    final int goal = weeklyGoal.clamp(1, 7);
    if (goal < 7) {
      // سلسلة أسبوعية: أسابيع متتالية حققت الهدف. الأسبوع الحالي
      // لو لسه ما حققش الهدف مش بيكسر السلسلة — بنبدأ من اللي قبله.
      final DateTime day = today ?? DayKey.today();
      DateTime cursor = weekStart(day);
      if (countInWeek(days, cursor) < goal) {
        cursor = DayKey.addDays(cursor, -7);
      }
      final DateTime? firstWeek = createdAt == null
          ? null
          : weekStart(createdAt);
      var weeks = 0;
      while (countInWeek(days, cursor) >= goal) {
        if (firstWeek != null &&
            DayKey.index(cursor) < DayKey.index(firstWeek)) {
          break;
        }
        weeks++;
        cursor = DayKey.addDays(cursor, -7);
      }
      return weeks;
    }

    var cursor = today ?? DayKey.today();
    if (!days.contains(DayKey.of(cursor))) {
      cursor = DayKey.addDays(cursor, -1);
      if (!days.contains(DayKey.of(cursor))) return 0;
    }

    var streak = 0;
    while (days.contains(DayKey.of(cursor))) {
      streak++;
      cursor = DayKey.addDays(cursor, -1);
    }
    return streak;
  }

  /// أطول سلسلة اتسجّلت في تاريخ العادة.
  static int bestStreak(
    Set<String> days, {
    int weeklyGoal = 7,
    DateTime? createdAt,
    DateTime? today,
  }) {
    if (days.isEmpty) return 0;
    final int goal = weeklyGoal.clamp(1, 7);
    if (goal < 7) {
      final DateTime day = today ?? DayKey.today();
      DateTime cursor = weekStart(
        createdAt ??
            days
                .map(DayKey.parse)
                .reduce((DateTime a, DateTime b) => a.isBefore(b) ? a : b),
      );
      final DateTime lastWeek = weekStart(day);
      var best = 0;
      var run = 0;
      while (DayKey.index(cursor) <= DayKey.index(lastWeek)) {
        if (countInWeek(days, cursor) >= goal) {
          run++;
          best = math.max(best, run);
        } else if (DayKey.index(cursor) < DayKey.index(lastWeek)) {
          // أسبوع مكتمل ما حققش الهدف بيكسر الجولة؛ الحالي لسه مفتوح.
          run = 0;
        }
        cursor = DayKey.addDays(cursor, 7);
      }
      return best;
    }

    final sorted = days.map(DayKey.parse).map(DayKey.index).toList()..sort();
    var best = 1;
    var run = 1;

    for (var i = 1; i < sorted.length; i++) {
      if (sorted[i] - sorted[i - 1] == 1) {
        run++;
      } else {
        run = 1;
      }
      if (run > best) best = run;
    }
    return best;
  }

  /// عدد الأيام اللي اتسجّلت خلال آخر [count] يوم (بما فيها النهاردة).
  static int completedInLast(Set<String> days, int count, {DateTime? today}) {
    final end = today ?? DayKey.today();
    var total = 0;
    for (var i = 0; i < count; i++) {
      if (days.contains(DayKey.of(DayKey.addDays(end, -i)))) total++;
    }
    return total;
  }

  /// نسبة الالتزام خلال آخر [count] يوم من 0 لـ 1، مقاسة على
  /// الهدف الأسبوعي: عادة هدفها ٣ مرات وسجّلت ٣ في أسبوع = ١٠٠٪.
  /// عند هدف ٧ النتيجة هي النسبة اليومية الأصلية بالظبط.
  static double rateInLast(
    Set<String> days,
    int count, {
    DateTime? today,
    int weeklyGoal = 7,
  }) {
    if (count <= 0) return 0;
    final double expected = weeklyGoal.clamp(1, 7) * count / 7;
    final double rate = completedInLast(days, count, today: today) / expected;
    return rate > 1 ? 1 : rate;
  }

  /// آخر [count] يوم كـ true/false — الأقدم الأول والأحدث آخر.
  static List<bool> lastDays(Set<String> days, int count, {DateTime? today}) {
    final end = today ?? DayKey.today();
    return List<bool>.generate(
      count,
      (i) => days.contains(DayKey.of(DayKey.addDays(end, i - (count - 1)))),
    );
  }
}
