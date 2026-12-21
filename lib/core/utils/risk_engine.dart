import '../../data/models/habit.dart';
import 'day_key.dart';
import 'habit_stats.dart';

/// نتيجة تقييم خطر كسر سلسلة عادة واحدة النهاردة.
class HabitRisk {
  const HabitRisk({
    required this.habitId,
    required this.name,
    required this.risk,
    required this.doneToday,
    required this.factors,
    this.weeklyGoal = 7,
    this.weekCount = 0,
    this.goalMetThisWeek = false,
  });

  final String habitId;
  final String name;

  /// احتمال كسر السلسلة من 0.02 لـ 0.97.
  final double risk;
  final bool doneToday;
  final int weeklyGoal;
  final int weekCount;
  final bool goalMetThisWeek;

  /// العادة مش محتاجة تسجيل النهاردة: متسجلة أو هدف أسبوعها اتحقق.
  bool get satisfiedToday => doneToday || goalMetThisWeek;

  /// أسباب عربية مفهومة ورا الرقم — عشان النتيجة تتشرح، مش صندوق أسود.
  final List<String> factors;

  String get level {
    if (risk >= 0.6) return 'عالي';
    if (risk >= 0.35) return 'متوسط';
    return 'منخفض';
  }

  int get riskPercent => (risk * 100).round();
}

/// محرك التنبؤ بخطر كسر السلسلة.
///
/// نفس منطق الباك إند، منفّذ محليًا عشان التنبيه يشتغل أوفلاين كمان.
/// العوامل: نسبة الالتزام آخر 14 يوم، نمط نفس اليوم من الأسبوع،
/// الأيام الفائتة المتتالية مؤخرًا، وطول السلسلة الحالية (حماية).
class RiskEngine {
  const RiskEngine._();

  static List<HabitRisk> evaluateAll(List<Habit> habits, {DateTime? today}) {
    final List<HabitRisk> risks =
        habits
            .where((Habit h) => !h.deleted)
            .map((Habit h) => evaluate(h, today: today))
            .toList()
          ..sort((HabitRisk a, HabitRisk b) => b.risk.compareTo(a.risk));
    return risks;
  }

  static HabitRisk evaluate(Habit habit, {DateTime? today}) {
    final DateTime day = today ?? DayKey.today();
    final bool doneToday = habit.isDoneOn(day);
    final int goal = habit.weeklyGoal;
    final int weekCount = HabitStats.currentWeekCount(
      habit.doneDays,
      today: day,
    );
    final bool goalMet = weekCount >= goal;

    if (doneToday || goalMet) {
      return HabitRisk(
        habitId: habit.id,
        name: habit.name,
        risk: 0.05,
        doneToday: doneToday,
        weeklyGoal: goal,
        weekCount: weekCount,
        goalMetThisWeek: goalMet,
        factors: <String>[
          doneToday
              ? 'سجّلت العادة النهاردة، السلسلة في أمان.'
              : 'حققت هدف الأسبوع ($weekCount من $goal مرات)، مش لازم تسجّل النهاردة.',
        ],
      );
    }

    final int ageDays = DayKey.index(day) - DayKey.index(habit.createdAt);
    final List<String> factors = <String>[];

    // 1) الالتزام آخر 14 يوم قبل النهاردة (أو من يوم إنشاء العادة).
    int eligible14 = 0;
    int done14 = 0;
    for (var i = 1; i <= 14; i++) {
      if (i > ageDays) break;
      eligible14++;
      if (habit.doneDays.contains(DayKey.of(DayKey.addDays(day, -i)))) {
        done14++;
      }
    }
    final double expected14 = goal * eligible14 / 7;
    final double rate14 = eligible14 == 0
        ? 0.5
        : (done14 / expected14).clamp(0.0, 1.0);
    if (eligible14 == 0) {
      factors.add('عادة جديدة، لسه بنجمّع بيانات عن نمطك فيها.');
    } else if (rate14 < 0.5) {
      factors.add(
        'التزامك آخر $eligible14 يوم منخفض مقارنة بهدفك: سجّلت $done14 بس.',
      );
    } else if (rate14 >= 0.8) {
      factors.add(
        'التزامك آخر $eligible14 يوم عالي مقارنة بهدفك: سجّلت $done14.',
      );
    }

    // 2) نمط نفس اليوم من الأسبوع في آخر 8 أسابيع.
    int weekdaySamples = 0;
    int weekdayDone = 0;
    for (var week = 1; week <= 8; week++) {
      final DateTime past = DayKey.addDays(day, -7 * week);
      if (DayKey.index(past) < DayKey.index(habit.createdAt)) break;
      weekdaySamples++;
      if (habit.doneDays.contains(DayKey.of(past))) weekdayDone++;
    }
    double weekdayRate = weekdaySamples == 0
        ? 0.5
        : weekdayDone / weekdaySamples;
    if (goal < 7) {
      // للهدف المرن نمط يوم الأسبوع مش معبّر؛ الأهم كام أسبوع
      // مكتمل حقق الهدف من آخر ٨ أسابيع.
      int weeksEligible = 0;
      int weeksMet = 0;
      for (var week = 1; week <= 8; week++) {
        final DateTime start = DayKey.addDays(
          HabitStats.weekStart(day),
          -7 * week,
        );
        if (DayKey.index(start) <
            DayKey.index(HabitStats.weekStart(habit.createdAt))) {
          break;
        }
        weeksEligible++;
        if (HabitStats.countInWeek(habit.doneDays, start) >= goal) {
          weeksMet++;
        }
      }
      weekdayRate = weeksEligible == 0 ? 0.5 : weeksMet / weeksEligible;
      if (weeksEligible >= 2 && weekdayRate < 0.5) {
        factors.add(
          'حققت هدف الأسبوع في $weeksMet بس من آخر $weeksEligible أسابيع.',
        );
      }
    } else if (weekdaySamples >= 2 && weekdayRate < 0.5) {
      factors.add('غالبًا بتفوّت العادة دي في نفس اليوم من الأسبوع.');
    }

    // 3) نسبة الفوات في آخر 3 أيام.
    int recentEligible = 0;
    int recentMissed = 0;
    for (var i = 1; i <= 3; i++) {
      if (i > ageDays) break;
      recentEligible++;
      if (!habit.doneDays.contains(DayKey.of(DayKey.addDays(day, -i)))) {
        recentMissed++;
      }
    }
    double recentMissRate = recentEligible == 0
        ? 0
        : recentMissed / recentEligible;
    if (goal < 7) {
      // الضغط بيزيد كل ما الأيام اللي فاضلة في الأسبوع تقرب من
      // عدد المرات اللي لسه ناقصة لتحقيق الهدف.
      final int needed = goal - weekCount;
      final int daysLeft = 7 - DayKey.weekdayIndex(day);
      recentMissRate = needed > daysLeft ? 1 : needed / daysLeft;
      factors.add(
        'سجّلت $weekCount من $goal مرات الأسبوع ده، ولسه ناقصك $needed قبل آخر الأسبوع.',
      );
    } else if (recentMissed > 0) {
      factors.add('فوّت $recentMissed من آخر $recentEligible أيام.');
    }

    // 4) حماية السلسلة الحالية.
    final int streak = HabitStats.currentStreak(
      habit.doneDays,
      today: day,
      weeklyGoal: goal,
      createdAt: habit.createdAt,
    );
    final double streakFactor = 1 / (1 + streak / (goal < 7 ? 4 : 7));
    if (streak > 0) {
      factors.add(
        goal < 7
            ? 'سلسلتك الحالية $streak أسبوع محقق الهدف، وده بيقلل الخطر.'
            : 'سلسلتك الحالية $streak يوم، وده بيقلل الخطر.',
      );
    } else {
      factors.add('مفيش سلسلة حالية تحميك، البداية من النهاردة.');
    }

    // نفس معادلة الباك إند بالحرف عشان الرقم يطلع واحد في كل الشاشات.
    final double raw =
        0.45 * (1 - rate14) +
        0.2 * (1 - weekdayRate) +
        0.2 * recentMissRate +
        0.15 * streakFactor;
    final double risk = (raw.clamp(0.02, 0.97) * 100).round() / 100;

    return HabitRisk(
      habitId: habit.id,
      name: habit.name,
      risk: risk,
      doneToday: false,
      weeklyGoal: goal,
      weekCount: weekCount,
      goalMetThisWeek: false,
      factors: factors,
    );
  }
}
