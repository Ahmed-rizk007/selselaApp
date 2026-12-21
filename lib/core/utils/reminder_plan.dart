import '../../data/models/habit.dart';
import 'habit_stats.dart';
import 'risk_engine.dart';

/// منطق التذكير اليومي القابل للاختبار: نص التنبيه ومواعيد الجدولة.
///
/// التنبيه محلي على الجهاز بالكامل (flutter_local_notifications)،
/// من غير سيرفر ومن غير أي خدمة مدفوعة. نص التنبيه بيتثبت وقت
/// الجدولة، فبنعيد الجدولة كل ما العادات تتغير أو التطبيق يفتح
/// عشان ملخص النهاردة يفضل صح.
class ReminderPlan {
  const ReminderPlan._();

  /// نص تنبيه النهاردة: اللي لسه متسجلش + أعلى عادة خطرًا.
  static String summaryBody(List<Habit> habits, {DateTime? today}) {
    final DateTime day = today ?? DateTime.now();
    final List<Habit> active = habits.where((Habit h) => !h.deleted).toList();
    if (active.isEmpty) {
      return 'لسه معندكش عادات. افتح سِلسلة وضيف أول عادة صغيرة تبدأ بيها سلسلتك.';
    }
    // اللي حققت هدف أسبوعها مش مطلوب تسجيلها النهاردة.
    final List<Habit> remaining = active
        .where(
          (Habit h) =>
              !h.isDoneOn(day) &&
              HabitStats.currentWeekCount(h.doneDays, today: day) <
                  h.weeklyGoal,
        )
        .toList();
    if (remaining.isEmpty) {
      return 'برافو، عاداتك كلها متسجلة أو محققة هدف أسبوعها النهاردة. سلاسلك كلها في أمان.';
    }
    final List<HabitRisk> risks = RiskEngine.evaluateAll(
      active,
      today: day,
    ).where((HabitRisk r) => !r.satisfiedToday).toList();
    final HabitRisk? top = risks.isEmpty ? null : risks.first;
    final String names = remaining
        .take(3)
        .map((Habit h) => '«${h.name}»')
        .join('، ');
    final String more = remaining.length > 3
        ? ' و${remaining.length - 3} كمان'
        : '';
    final String habitWord = remaining.length == 1 ? 'عادة' : 'عادات';
    final StringBuffer body = StringBuffer(
      'لسه عندك ${remaining.length} $habitWord متسجلتش النهاردة: $names$more.',
    );
    if (top != null) {
      body.write(
        ' أخطرهم «${top.name}» — احتمال كسر سلسلتها ${top.riskPercent}٪ (${top.level}). سجّلها ولو بنسخة مصغّرة.',
      );
    }
    return body.toString();
  }

  /// نص عام للأيام الجاية: ملخصها الحقيقي هيتحدد لما التطبيق يفتح
  /// ويعيد الجدولة، فمنوعدش بأرقام ممكن تتغير.
  static const String genericBody =
      'افتح سِلسلة وسجّل عاداتك النهاردة قبل ما اليوم يخلص، وحافظ على سلسلتك.';

  /// أقرب [count] مواعيد يومية عند الساعة والدقيقة المطلوبين،
  /// بداية من أول معاد لسه مجاش. بنجدول أسبوع قدام وبنعيد الجدولة
  /// مع كل فتح للتطبيق أو تغيير في العادات.
  static List<DateTime> nextOccurrences({
    required int hour,
    required int minute,
    required DateTime now,
    int count = 7,
  }) {
    DateTime next = DateTime(now.year, now.month, now.day, hour, minute);
    if (!next.isAfter(now)) {
      next = DateTime(now.year, now.month, now.day + 1, hour, minute);
    }
    return List<DateTime>.generate(
      count,
      (int i) => DateTime(next.year, next.month, next.day + i, hour, minute),
    );
  }
}
