import 'package:flutter_test/flutter_test.dart';
import 'package:selsela/core/utils/day_key.dart';
import 'package:selsela/core/utils/risk_engine.dart';
import 'package:selsela/data/models/habit.dart';

/// اختبارات محرك التنبؤ بخطر كسر السلسلة.
void main() {
  final DateTime today = DateTime(2026, 12, 11);

  String key(int daysAgo) => DayKey.of(DayKey.addDays(today, -daysAgo));

  Habit habit({
    required Set<String> doneDays,
    int ageDays = 60,
    int weeklyGoal = 7,
  }) {
    return Habit(
      id: 'h1',
      name: 'قراءة',
      iconIndex: 1,
      colorValue: 0xFF2E9E6B,
      createdAt: DayKey.addDays(today, -ageDays),
      doneDays: doneDays,
      weeklyGoal: weeklyGoal,
    );
  }

  group('خطر كسر السلسلة', () {
    test('المتسجلة النهاردة خطرها منخفض', () {
      final HabitRisk risk = RiskEngine.evaluate(
        habit(doneDays: <String>{key(0)}),
        today: today,
      );
      expect(risk.doneToday, isTrue);
      expect(risk.risk, lessThan(0.2));
      expect(risk.level, 'منخفض');
    });

    test('تاريخ مثالي آخر أسبوعين خطره منخفض حتى قبل تسجيل النهاردة', () {
      final Set<String> days = <String>{for (var i = 1; i <= 30; i++) key(i)};
      final HabitRisk risk = RiskEngine.evaluate(
        habit(doneDays: days),
        today: today,
      );
      expect(risk.doneToday, isFalse);
      expect(risk.risk, lessThan(0.2));
    });

    test('فوّات كتير مؤخرًا خطره عالي', () {
      // سجّل يومين بس من آخر أسبوعين، وفاته آخر ٣ أيام.
      final HabitRisk risk = RiskEngine.evaluate(
        habit(doneDays: <String>{key(5), key(10)}),
        today: today,
      );
      expect(risk.risk, greaterThan(0.65));
      expect(risk.level, 'عالي');
      expect(risk.factors, isNotEmpty);
    });

    test('عادة قديمة من غير أي تسجيل خطرها عالي', () {
      final HabitRisk risk = RiskEngine.evaluate(
        habit(doneDays: <String>{}),
        today: today,
      );
      expect(risk.risk, greaterThan(0.65));
      expect(risk.risk, lessThanOrEqualTo(0.97));
    });

    test('عادة جديدة النهاردة نتيجتها معقولة في النص', () {
      final HabitRisk risk = RiskEngine.evaluate(
        habit(doneDays: <String>{}, ageDays: 0),
        today: today,
      );
      expect(risk.risk, greaterThan(0.02));
      expect(risk.risk, lessThan(0.97));
      expect(risk.factors, isNotEmpty);
    });

    test('الخطر دايمًا جوه حدود 0.02 و0.97', () {
      final List<Habit> habits = <Habit>[
        habit(doneDays: <String>{key(0)}),
        habit(doneDays: <String>{}),
        habit(doneDays: <String>{key(1), key(3), key(6)}),
      ];
      for (final Habit h in habits) {
        final HabitRisk risk = RiskEngine.evaluate(h, today: today);
        expect(risk.risk, inInclusiveRange(0.02, 0.97));
      }
    });

    test('evaluateAll بيرتّب من الأعلى خطرًا وبيتجاهل المحذوف', () {
      final Habit safe = habit(doneDays: <String>{key(0)});
      final Habit risky = Habit(
        id: 'h2',
        name: 'تمرين',
        iconIndex: 2,
        colorValue: 0xFF2E9E6B,
        createdAt: DayKey.addDays(today, -60),
        doneDays: <String>{key(9)},
      );
      final Habit deleted = Habit(
        id: 'h3',
        name: 'محذوفة',
        iconIndex: 0,
        colorValue: 0xFF2E9E6B,
        createdAt: DayKey.addDays(today, -60),
        doneDays: <String>{},
        deleted: true,
      );
      final List<HabitRisk> risks = RiskEngine.evaluateAll(<Habit>[
        safe,
        risky,
        deleted,
      ], today: today);
      expect(risks.length, 2);
      expect(risks.first.habitId, 'h2');
    });

    test('هدف الأسبوع المتحقق خطر منخفض حتى من غير تسجيل النهاردة', () {
      // النهاردة الجمعة ١١ ديسمبر، الأسبوع بدأ السبت ٥.
      final HabitRisk risk = RiskEngine.evaluate(
        habit(doneDays: <String>{key(1), key(2), key(3)}, weeklyGoal: 3),
        today: today,
      );
      expect(risk.doneToday, isFalse);
      expect(risk.goalMetThisWeek, isTrue);
      expect(risk.satisfiedToday, isTrue);
      expect(risk.risk, lessThan(0.2));
    });

    test('هدف مرن لسه ما اتحققش وآخر الأسبوع قرب خطره أعلى', () {
      final HabitRisk risk = RiskEngine.evaluate(
        habit(doneDays: <String>{key(8)}, weeklyGoal: 3),
        today: today,
      );
      expect(risk.goalMetThisWeek, isFalse);
      expect(risk.risk, greaterThan(0.5));
      expect(risk.factors.join(' '), contains('هدف'));
    });
  });
}
