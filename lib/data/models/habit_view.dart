import '../../core/utils/arabic_plural.dart';
import '../../core/utils/day_key.dart';
import '../../core/utils/habit_stats.dart';
import 'habit.dart';

/// اختصارات مريحة للواجهة: `habit.currentStreak` بدل استدعاء الدالة الطويلة.
extension HabitView on Habit {
  int get currentStreak => HabitStats.currentStreak(doneDays);

  int get bestStreak => HabitStats.bestStreak(doneDays);

  int get totalDays => doneDays.length;

  double get last7Rate => HabitStats.rateInLast(doneDays, 7);

  double get last30Rate => HabitStats.rateInLast(doneDays, 30);

  bool get isDoneToday => isDoneOn(DayKey.today());

  /// عدد الأيام اللي عدّت من إنشاء العادة.
  int get ageInDays {
    final int diff =
        DayKey.index(DayKey.today()) - DayKey.index(createdAt);
    return diff < 0 ? 0 : diff;
  }

  /// نص مختصر للسلسلة يظهر في الكارت.
  String get streakLabel => streakLabelFor(currentStreak);
}
