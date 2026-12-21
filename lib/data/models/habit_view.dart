import '../../core/utils/arabic_plural.dart';
import '../../core/utils/day_key.dart';
import '../../core/utils/habit_stats.dart';
import 'habit.dart';

/// اختصارات مريحة للواجهة: `habit.currentStreak` بدل استدعاء الدالة الطويلة.
extension HabitView on Habit {
  int get currentStreak => HabitStats.currentStreak(
    doneDays,
    weeklyGoal: weeklyGoal,
    createdAt: createdAt,
  );

  int get bestStreak => HabitStats.bestStreak(
    doneDays,
    weeklyGoal: weeklyGoal,
    createdAt: createdAt,
  );

  int get totalDays => doneDays.length;

  double get last7Rate =>
      HabitStats.rateInLast(doneDays, 7, weeklyGoal: weeklyGoal);

  double get last30Rate =>
      HabitStats.rateInLast(doneDays, 30, weeklyGoal: weeklyGoal);

  bool get isDoneToday => isDoneOn(DayKey.today());

  /// تسجيلات الأسبوع الحالي (السبت–الجمعة).
  int get weekCount => HabitStats.currentWeekCount(doneDays);

  bool get goalMetThisWeek => weekCount >= weeklyGoal;

  /// مش محتاجة تسجيل النهاردة: متسجلة أو هدف أسبوعها اتحقق.
  bool get satisfiedToday => isDoneToday || goalMetThisWeek;

  String get weeklyGoalText => weeklyGoalLabel(weeklyGoal);

  /// وحدة السلسلة في الواجهة: يوم لليومية، أسبوع للمرنة.
  String get streakUnit => isDaily ? 'يوم' : 'أسبوع';

  /// عدد الأيام اللي عدّت من إنشاء العادة.
  int get ageInDays {
    final int diff = DayKey.index(DayKey.today()) - DayKey.index(createdAt);
    return diff < 0 ? 0 : diff;
  }

  /// نص مختصر للسلسلة يظهر في الكارت.
  String get streakLabel => isDaily
      ? streakLabelFor(currentStreak)
      : '${weekStreakLabelFor(currentStreak)} · $weekCount من $weeklyGoal الأسبوع ده';
}
