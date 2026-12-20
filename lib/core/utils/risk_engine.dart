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
    if (risk >= 0.65) return 'عالي';
    if (risk >= 0.4) return 'متوسط';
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
    if (ageDays <= 0) {
      return HabitRisk(
        habitId: habit.id,
        name: habit.name,
        risk: 0.5,
        doneToday: false,
        factors: const <String>[
          'العادة لسه جديدة ومفيش تاريخ كفاية للتنبؤ، سجّلها النهاردة عشان تبدأ السلسلة.',
        ],
      );
    }

    final List<String> factors = <String>[];

    // 1) الالتزام آخر 14 يوم (من غير النهاردة لأنه لسه ما خلصش).
    final int window = ageDays < 14 ? ageDays : 14;
    int doneInWindow = 0;
    for (var i = 1; i <= window; i++) {
      if (habit.doneDays.contains(DayKey.of(DayKey.addDays(day, -i)))) {
        doneInWindow++;
      }
    }
    final double rate14 = doneInWindow / window;
    if (rate14 < 0.5) {
      factors.add(
        'التزامك آخر $window يوم منخفض: سجّلت $doneInWindow بس.',
      );
    } else if (rate14 >= 0.8) {
      factors.add('التزامك آخر $window يوم عالي: $doneInWindow من $window.');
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

    // 3) أيام فائتة متتالية لحد إمبارح.
    int missedStreak = 0;
    for (var i = 1; i <= 7; i++) {
      if (habit.doneDays.contains(DayKey.of(DayKey.addDays(day, -i)))) {
        break;
      }
      missedStreak++;
    }
    if (missedStreak == 1) {
      factors.add('فاتتك العادة إمبارح، النهاردة فرصة ترجع للسلسلة.');
    } else if (missedStreak >= 2) {
      factors.add('فاتتك العادة $missedStreak أيام ورا بعض.');
    }

    // 4) السلسلة الحالية حماية: كل ما طالت قلّ الخطر.
    final int streak = HabitStats.currentStreak(habit.doneDays, today: day);
    if (streak >= 3) {
      factors.add('سلسلتك الحالية $streak أيام، وده بيحميك من الوقوع.');
    }

    double risk = 0.15 +
        0.5 * (1 - rate14) +
        0.15 * (1 - weekdayRate) +
        0.05 * (missedStreak > 2 ? 2 : missedStreak);
    if (streak >= 7) {
      risk -= 0.12;
    } else if (streak >= 3) {
      risk -= 0.06;
    }

    if (factors.isEmpty) {
      factors.add('أداؤك مستقر، سجّل النهاردة عشان تحافظ على السلسلة.');
    }

    return HabitRisk(
      habitId: habit.id,
      name: habit.name,
      risk: risk.clamp(0.02, 0.97).toDouble(),
      doneToday: false,
      factors: factors,
    );
  }
}
