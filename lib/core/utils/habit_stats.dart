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
  static int currentStreak(Set<String> days, {DateTime? today}) {
    if (days.isEmpty) return 0;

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
  static int bestStreak(Set<String> days) {
    if (days.isEmpty) return 0;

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
  static int completedInLast(
    Set<String> days,
    int count, {
    DateTime? today,
  }) {
    final end = today ?? DayKey.today();
    var total = 0;
    for (var i = 0; i < count; i++) {
      if (days.contains(DayKey.of(DayKey.addDays(end, -i)))) total++;
    }
    return total;
  }

  /// نسبة الالتزام خلال آخر [count] يوم من 0 لـ 1.
  static double rateInLast(Set<String> days, int count, {DateTime? today}) {
    if (count <= 0) return 0;
    return completedInLast(days, count, today: today) / count;
  }

  /// آخر [count] يوم كـ true/false — الأقدم الأول والأحدث آخر.
  static List<bool> lastDays(
    Set<String> days,
    int count, {
    DateTime? today,
  }) {
    final end = today ?? DayKey.today();
    return List<bool>.generate(
      count,
      (i) => days.contains(DayKey.of(DayKey.addDays(end, i - (count - 1)))),
    );
  }
}
