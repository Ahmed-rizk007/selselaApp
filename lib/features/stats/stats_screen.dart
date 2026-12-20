import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/habit_catalog.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/habit.dart';
import '../../data/models/habit_view.dart';
import '../../state/habit_store.dart';
import '../common/empty_state.dart';
import 'widgets/weekly_bars.dart';

/// شاشة الإحصائيات: صورة شاملة عن الأداء.
class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final HabitStore store = context.watch<HabitStore>();
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('الإحصائيات')),
      body: store.isEmpty
          ? const EmptyState(
              icon: Icons.insights_outlined,
              title: 'مفيش بيانات بعد',
              message: 'أضف عادة وسجّلها كام يوم، وهنا هتشوف تقدمك بالأرقام.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
              children: <Widget>[
                _SummaryCard(store: store),
                const SizedBox(height: 22),
                Text('آخر ٧ أيام', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(
                  'نسبة العادات اللي اتنفّذت كل يوم',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 18, 12, 12),
                  decoration: AppTheme.cardDecoration(context),
                  child: WeeklyBars(habits: store.habits),
                ),
                const SizedBox(height: 24),
                Text('أقوى السلاسل', style: theme.textTheme.titleMedium),
                const SizedBox(height: 12),
                ..._topHabits(store).map(
                  (Habit habit) => _TopHabitRow(habit: habit),
                ),
                const SizedBox(height: 24),
                Text('التزام كل عادة', style: theme.textTheme.titleMedium),
                const SizedBox(height: 12),
                ...store.habits.map(
                  (Habit habit) => _HabitProgressRow(habit: habit),
                ),
              ],
            ),
    );
  }

  List<Habit> _topHabits(HabitStore store) {
    final List<Habit> sorted = List<Habit>.of(store.habits)
      ..sort((Habit a, Habit b) => b.currentStreak.compareTo(a.currentStreak));
    return sorted.take(3).toList();
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.store});

  final HabitStore store;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    final Color onCard = AppTheme.onHero(context);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: AppTheme.heroGradient(context),
        ),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'إنجاز النهاردة',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: onCard,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                '${(store.todayProgress * 100).round()}٪',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: onCard,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: store.todayProgress.clamp(0.0, 1.0),
              minHeight: 10,
              backgroundColor: onCard.withValues(alpha: 0.22),
              valueColor: AlwaysStoppedAnimation<Color>(onCard),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              _MiniStat(
                value: '${store.doneTodayCount}/${store.habitCount}',
                label: 'اليوم',
                color: onCard,
              ),
              _MiniStat(
                value: '${store.topCurrentStreak}',
                label: 'أطول سلسلة حالية',
                color: onCard,
              ),
              _MiniStat(
                value: '${store.totalCheckIns}',
                label: 'إجمالي التسجيلات',
                color: onCard,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.value,
    required this.label,
    required this.color,
  });

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: <Widget>[
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: color.withValues(alpha: 0.8),
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}

class _TopHabitRow extends StatelessWidget {
  const _TopHabitRow({required this.habit});

  final Habit habit;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color color = HabitCatalog.colorAt(habit.colorValue);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: AppTheme.cardDecoration(context),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              HabitCatalog.iconAt(habit.iconIndex),
              color: color,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              habit.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const Icon(
            Icons.local_fire_department_rounded,
            size: 18,
            color: Color(0xFFE0813A),
          ),
          const SizedBox(width: 4),
          Text(
            '${habit.currentStreak}',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _HabitProgressRow extends StatelessWidget {
  const _HabitProgressRow({required this.habit});

  final Habit habit;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color color = HabitCatalog.colorAt(habit.colorValue);
    final double rate = habit.last30Rate;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  habit.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              Text(
                '${(rate * 100).round()}٪',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: rate.clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: color.withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }
}
