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
  });

  final String habitId;
  final String name;

  /// احتمال كسر السلسلة من 0.02 لـ 0.97.
  final double risk;
  final bool doneToday;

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
    final List<HabitRisk> risks = habits
        .where((Habit h) => !h.deleted)
        .map((Habit h) => evaluate(h, today: today))
        .toList()
      ..sort((HabitRisk a, HabitRisk b) => b.risk.compareTo(a.risk));
    return risks;
  }

  static HabitRisk evaluate(Habit habit, {DateTime? today}) {
    final DateTime day = today ?? DayKey.today();
    final bool doneToday = habit.isDoneOn(day);

    if (doneToday) {
      return HabitRisk(
        habitId: habit.id,
        name: habit.name,
        risk: 0.05,
        doneToday: true,
        factors: const <String>['سجّلت العادة النهاردة، السلسلة في أمان.'],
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
    final double rate14 = eligible14 == 0 ? 0.5 : done14 / eligible14;
    if (eligible14 == 0) {
      factors.add('عادة جديدة، لسه بنجمّع بيانات عن نمطك فيها.');
    } else if (rate14 < 0.5) {
      factors.add('التزامك آخر $eligible14 يوم منخفض: سجّلت $done14 بس.');
    } else if (rate14 >= 0.8) {
      factors.add('التزامك آخر $eligible14 يوم عالي: $done14 من $eligible14.');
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
    final double weekdayRate =
        weekdaySamples == 0 ? 0.5 : weekdayDone / weekdaySamples;
    if (weekdaySamples >= 2 && weekdayRate < 0.5) {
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
    final double recentMissRate =
        recentEligible == 0 ? 0 : recentMissed / recentEligible;
    if (recentMissed > 0) {
      factors.add('فوّت $recentMissed من آخر $recentEligible أيام.');
    }

    // 4) حماية السلسلة الحالية.
    final int streak = HabitStats.currentStreak(habit.doneDays, today: day);
    final double streakFactor = 1 / (1 + streak / 7);
    if (streak > 0) {
      factors.add('سلسلتك الحالية $streak يوم، وده بيقلل الخطر.');
    } else {
      factors.add('مفيش سلسلة حالية تحميك، البداية من النهاردة.');
    }

    // نفس معادلة الباك إند بالحرف عشان الرقم يطلع واحد في كل الشاشات.
    final double raw = 0.45 * (1 - rate14) +
        0.2 * (1 - weekdayRate) +
        0.2 * recentMissRate +
        0.15 * streakFactor;
    final double risk = (raw.clamp(0.02, 0.97) * 100).round() / 100;

    return HabitRisk(
      habitId: habit.id,
      name: habit.name,
      risk: risk,
      doneToday: false,
      factors: factors,
    );
  }
}
