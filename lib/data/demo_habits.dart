import '../core/constants/habit_catalog.dart';
import '../core/utils/day_key.dart';
import 'models/habit.dart';

/// بيانات تجريبية بتتزرع أول تشغيل بس.
///
/// الهدف منها إن التطبيق يبان "حيّ" في العرض والصور، بدل ما يفتح فاضي.
/// المستخدم يقدر يمسحها في أي وقت من الإعدادات.
List<Habit> buildDemoHabits({DateTime? now}) {
  final DateTime today = now ?? DayKey.today();

  Habit build({
    required String name,
    required int icon,
    required int color,
    required int ageDays,
    required int streak,
    required double density,
  }) {
    final done = <String>{};
    for (var i = 0; i < ageDays; i++) {
      final DateTime day = DayKey.addDays(today, -i);
      if (i < streak) {
        done.add(DayKey.of(day));
        continue;
      }
      // ضجيج ثابت (deterministic) عشان كل تشغيل يطلع نفس الشكل.
      final int noise = (DayKey.index(day) * 31 + name.length * 17) % 100;
      if (noise < (density * 100)) {
        done.add(DayKey.of(day));
      }
    }

    return Habit(
      id: 'demo-${name.hashCode.abs()}-$ageDays',
      name: name,
      iconIndex: icon,
      colorValue: color,
      createdAt: DayKey.addDays(today, -ageDays),
      doneDays: done,
    );
  }

  return <Habit>[
    build(
      name: 'قراءة ٣٠ صفحة',
      icon: 1,
      color: HabitCatalog.colorValues[1],
      ageDays: 62,
      streak: 11,
      density: 0.82,
    ),
    build(
      name: 'ماء ٢ لتر',
      icon: 0,
      color: HabitCatalog.colorValues[0],
      ageDays: 45,
      streak: 5,
      density: 0.74,
    ),
    build(
      name: 'تمرين ٢٠ دقيقة',
      icon: 2,
      color: HabitCatalog.colorValues[4],
      ageDays: 30,
      streak: 0,
      density: 0.55,
    ),
    build(
      name: 'تأمل ١٠ دقايق',
      icon: 3,
      color: HabitCatalog.colorValues[3],
      ageDays: 21,
      streak: 3,
      density: 0.66,
    ),
  ];
}
