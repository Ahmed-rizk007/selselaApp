import 'package:material_ui/material_ui.dart';

import '../../../core/utils/day_key.dart';
import '../../../core/utils/habit_stats.dart';
import '../../../data/models/habit.dart';

/// رسم بياني بسيط لنسبة الإنجاز في آخر ٧ أيام.
///
/// مرسوم بـ Container + TweenAnimationBuilder — مفيش مكتبات رسوم، وبرضه
/// بيتحرّك بنعومة لما البيانات تتغيّر.
class WeeklyBars extends StatelessWidget {
  const WeeklyBars({super.key, required this.habits});

  final List<Habit> habits;

  static const List<String> _labels = <String>[
    'س',
    'ح',
    'ن',
    'ث',
    'ر',
    'خ',
    'ج',
  ];

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DateTime today = DayKey.today();
    final List<DateTime> days = List<DateTime>.generate(
      7,
      (int i) => DayKey.addDays(today, i - 6),
    );

    return SizedBox(
      height: 168,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List<Widget>.generate(7, (int i) {
          final DateTime day = days[i];
          // العادة المرنة اللي حققت هدف أسبوعها بتتحسب في أمان
          // حتى في أيام الراحة، فالنسبة ما تظلمهاش.
          final double ratio = habits.isEmpty
              ? 0
              : habits
                        .where(
                          (Habit h) =>
                              h.isDoneOn(day) ||
                              HabitStats.currentWeekCount(
                                    h.doneDays,
                                    today: day,
                                  ) >=
                                  h.weeklyGoal,
                        )
                        .length /
                    habits.length;
          final bool isToday = DayKey.isSameDay(day, today);

          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  Text(
                    '${(ratio * 100).round()}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: isToday
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: ratio.clamp(0.02, 1)),
                    duration: Duration(milliseconds: 500 + i * 60),
                    curve: Curves.easeOutCubic,
                    builder:
                        (BuildContext context, double value, Widget? child) {
                          return Container(
                            height: 96 * value,
                            decoration: BoxDecoration(
                              color: isToday
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.primary.withValues(
                                      alpha: 0.35,
                                    ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          );
                        },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _labels[DayKey.weekdayIndex(day)],
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                      color: isToday
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}
