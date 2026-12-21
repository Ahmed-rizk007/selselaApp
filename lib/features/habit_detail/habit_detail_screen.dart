import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/habit_catalog.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/habit.dart';
import '../../data/models/habit_view.dart';
import '../../state/habit_store.dart';
import '../habit_form/habit_form_screen.dart';
import 'widgets/habit_heatmap.dart';

/// شاشة تفاصيل العادة: الإحصائيات + الخريطة الحرارية + تسجيل اليوم.
class HabitDetailScreen extends StatelessWidget {
  const HabitDetailScreen({super.key, required this.habitId});

  final String habitId;

  @override
  Widget build(BuildContext context) {
    final HabitStore store = context.watch<HabitStore>();
    final Habit? habit = store.byId(habitId);

    // لو العادة اتحذفت وإحنا جوه الشاشة.
    if (habit == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('العادة دي لم تعد موجودة')),
      );
    }

    final ThemeData theme = Theme.of(context);
    final Color color = HabitCatalog.colorAt(habit.colorValue);

    return Scaffold(
      appBar: AppBar(
        title: const Text('تفاصيل العادة'),
        actions: <Widget>[
          IconButton(
            tooltip: 'تعديل',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (BuildContext _) => HabitFormScreen(existing: habit),
              ),
            ),
          ),
          IconButton(
            tooltip: 'حذف',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => _confirmDelete(context, store, habit),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: <Widget>[
          _Header(habit: habit, color: color),
          const SizedBox(height: 20),
          Row(
            children: <Widget>[
              Expanded(
                child: _StatTile(
                  icon: Icons.local_fire_department_rounded,
                  label: 'السلسلة الحالية',
                  value: '${habit.currentStreak}',
                  unit: habit.streakUnit,
                  color: const Color(0xFFE0813A),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatTile(
                  icon: Icons.emoji_events_outlined,
                  label: 'أفضل سلسلة',
                  value: '${habit.bestStreak}',
                  unit: habit.streakUnit,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: _StatTile(
                  icon: Icons.event_available_outlined,
                  label: 'إجمالي الأيام',
                  value: '${habit.totalDays}',
                  unit: 'يوم',
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatTile(
                  icon: Icons.trending_up_rounded,
                  label: 'التزام آخر ٣٠ يوم',
                  value: '${(habit.last30Rate * 100).round()}',
                  unit: '٪',
                  color: theme.colorScheme.tertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: AppTheme.cardDecoration(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text('خريطة الالتزام', style: theme.textTheme.titleMedium),
                    const Spacer(),
                    Text(
                      'آخر ٣٠ يوم: ${(habit.last30Rate * 100).round()}٪',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                HabitHeatmap(doneDays: habit.doneDays, color: color),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _ToggleButton(habit: habit, color: color),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    HabitStore store,
    Habit habit,
  ) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('حذف العادة'),
        content: Text(
          'هتتحذف «${habit.name}» وكل سجلّها (${habit.totalDays} يوم). '
          'مش هتقدر ترجّعها بعد كده.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              minimumSize: const Size(88, 44),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirmed ?? false) {
      await store.deleteHabit(habit.id);
      if (context.mounted) Navigator.of(context).pop();
    }
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.habit, required this.color});

  final Habit habit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String created = DateFormat(
      'd MMMM yyyy',
      'ar',
    ).format(habit.createdAt);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(
              HabitCatalog.iconAt(habit.iconIndex),
              color: color,
              size: 32,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  habit.name,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  habit.streakLabel,
                  style: theme.textTheme.bodyMedium?.copyWith(color: color),
                ),
                const SizedBox(height: 6),
                Text(
                  'الهدف: ${habit.weeklyGoalText} · بدأت في $created',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final String unit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                value,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                unit,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _ToggleButton extends StatelessWidget {
  const _ToggleButton({required this.habit, required this.color});

  final Habit habit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final bool done = habit.isDoneToday;

    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: done
            ? Theme.of(context).colorScheme.surfaceContainerHighest
            : color,
        foregroundColor: done
            ? Theme.of(context).colorScheme.onSurface
            : Colors.white,
      ),
      onPressed: () {
        HapticFeedback.mediumImpact();
        context.read<HabitStore>().toggleToday(habit);
      },
      icon: Icon(done ? Icons.undo_rounded : Icons.check_rounded),
      label: Text(done ? 'إلغاء تسجيل النهاردة' : 'سجّل النهاردة'),
    );
  }
}
