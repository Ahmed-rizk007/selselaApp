import 'package:material_ui/material_ui.dart';

import '../../../core/constants/habit_catalog.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/day_key.dart';
import '../../../data/models/habit.dart';
import '../../../data/models/habit_view.dart';
import 'check_button.dart';

/// كارت العادة في الشاشة الرئيسية.
class HabitCard extends StatelessWidget {
  const HabitCard({
    super.key,
    required this.habit,
    required this.onTap,
    required this.onToggle,
  });

  final Habit habit;
  final VoidCallback onTap;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color color = HabitCatalog.colorAt(habit.colorValue);
    final bool isDone = habit.isDoneToday;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        decoration: AppTheme.cardDecoration(context),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(22),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: <Widget>[
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 260),
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: isDone ? 0.24 : 0.12),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      HabitCatalog.iconAt(habit.iconIndex),
                      color: color,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          habit.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            // لون صريح دايمًا عشان الاسم ميختفيش
                            // على خلفية الكارت في أي وضع.
                            color: isDone
                                ? theme.colorScheme.onSurfaceVariant
                                : theme.colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: <Widget>[
                            Icon(
                              habit.currentStreak > 0
                                  ? Icons.local_fire_department_rounded
                                  : Icons.local_fire_department_outlined,
                              size: 15,
                              color: habit.currentStreak > 0
                                  ? const Color(0xFFE0813A)
                                  : theme.colorScheme.outline,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                habit.streakLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _WeekDots(habit: habit, color: color),
                  const SizedBox(width: 10),
                  CheckButton(isDone: isDone, color: color, onTap: onToggle),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// آخر ٧ أيام كنقاط صغيرة — نظرة سريعة من غير ما تدخل التفاصيل.
class _WeekDots extends StatelessWidget {
  const _WeekDots({required this.habit, required this.color});

  final Habit habit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final DateTime today = DayKey.today();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List<Widget>.generate(7, (int i) {
        final DateTime day = DayKey.addDays(today, i - 6);
        final bool done = habit.isDoneOn(day);
        return Container(
          width: 7,
          height: 7,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: done ? color : color.withValues(alpha: 0.18),
            shape: BoxShape.circle,
          ),
        );
      }),
    );
  }
}
