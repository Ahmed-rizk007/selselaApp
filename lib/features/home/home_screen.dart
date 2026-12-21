import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_plural.dart';
import '../../core/utils/risk_engine.dart';
import '../../data/models/habit.dart';
import '../../state/habit_store.dart';
import '../common/empty_state.dart';
import '../habit_detail/habit_detail_screen.dart';
import '../habit_form/habit_form_screen.dart';
import 'widgets/habit_card.dart';
import 'widgets/progress_ring.dart';

/// الشاشة الرئيسية: نظرة سريعة على النهاردة وكل العادات.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<void> _openForm(BuildContext context, {Habit? habit}) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => HabitFormScreen(existing: habit),
      ),
    );
  }

  void _openDetails(BuildContext context, Habit habit) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => HabitDetailScreen(habitId: habit.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final HabitStore store = context.watch<HabitStore>();

    // على التابلت بنحصر المحتوى في عرض مريح في النص، بدل ما الكروت
    // تتمدد لآخر الشاشة والنص يبقى لازق في الحافة.
    final double screenWidth = MediaQuery.sizeOf(context).width;
    final double sidePadding = screenWidth > 792 ? (screenWidth - 760) / 2 : 16;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: store.load,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: <Widget>[
              SliverPadding(
                padding: EdgeInsets.fromLTRB(sidePadding, 12, sidePadding, 4),
                sliver: SliverToBoxAdapter(child: _GreetingHeader()),
              ),
              if (!store.isLoading && !store.isEmpty)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(sidePadding, 8, sidePadding, 0),
                  sliver: SliverToBoxAdapter(
                    child: _RiskAlertCard(
                      onOpenDetails: (Habit habit) =>
                          _openDetails(context, habit),
                    ),
                  ),
                ),
              if (store.isLoading)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (store.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    icon: Icons.eco_outlined,
                    title: 'ابدأ سلسلتك الأولى',
                    message: 'ضيف عادة واحدة بسيطة وسجّلها كل يوم. السلسلة هي اللي هتفضل تشجّعك تكمل.',
                    actionLabel: 'أضف عادة',
                    onAction: () => _openForm(context),
                  ),
                )
              else ...<Widget>[
                SliverToBoxAdapter(
                  child: _SectionTitle(sidePadding: sidePadding),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    sidePadding,
                    8,
                    sidePadding,
                    110,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate((
                      BuildContext context,
                      int index,
                    ) {
                      final Habit habit = store.habits[index];
                      return Dismissible(
                        key: ValueKey<String>(habit.id),
                        direction: DismissDirection.endToStart,
                        background: const _DeleteBackground(),
                        onDismissed: (_) =>
                            _deleteWithUndo(context, store, habit),
                        child: HabitCard(
                          habit: habit,
                          onTap: () => _openDetails(context, habit),
                          onToggle: () {
                            HapticFeedback.selectionClick();
                            store.toggleToday(habit);
                          },
                        ),
                      );
                    }, childCount: store.habits.length),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      floatingActionButton: Builder(
        builder: (BuildContext context) {
          final ColorScheme scheme = Theme.of(context).colorScheme;
          final bool isDark = Theme.of(context).brightness == Brightness.dark;
          return FloatingActionButton.extended(
            onPressed: () => _openForm(context),
            // في الوضع الغامق اللون الأساسي فاتح، فنستخدم الحاوية الغامقة
            // عشان النص يفضل مقروء.
            backgroundColor: isDark ? scheme.primaryContainer : scheme.primary,
            foregroundColor: isDark
                ? scheme.onPrimaryContainer
                : scheme.onPrimary,
            icon: const Icon(Icons.add_rounded),
            label: const Text('عادة جديدة'),
          );
        },
      ),
    );
  }

  void _deleteWithUndo(BuildContext context, HabitStore store, Habit habit) {
    store.deleteHabit(habit.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('تم حذف «${habit.name}»'),
          action: SnackBarAction(
            label: 'تراجع',
            onPressed: () => store.restoreHabit(habit),
          ),
        ),
      );
  }
}

/// تنبيه ذكي: أعلى عادة مهددة بكسر سلسلتها النهاردة (خطر ٥٠٪ فأكثر).
/// بيختفي لو كل العادات متسجلة أو الخطر منخفض.
class _RiskAlertCard extends StatelessWidget {
  const _RiskAlertCard({required this.onOpenDetails});

  final void Function(Habit habit) onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final HabitStore store = context.watch<HabitStore>();

    HabitRisk? top;
    for (final HabitRisk risk in RiskEngine.evaluateAll(store.habits)) {
      if (!risk.satisfiedToday && risk.risk >= 0.5) {
        top = risk;
        break;
      }
    }
    if (top == null) return const SizedBox.shrink();
    final Habit? habit = store.byId(top.habitId);
    if (habit == null) return const SizedBox.shrink();

    final ColorScheme scheme = theme.colorScheme;
    return Material(
      color: scheme.errorContainer,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => onOpenDetails(habit),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(Icons.warning_amber_rounded, color: scheme.onErrorContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'تنبيه: سلسلة «${top.name}» في خطر',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: scheme.onErrorContainer,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'احتمال كسرها النهاردة ${top.riskPercent}٪. '
                      '${top.factors.first}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onErrorContainer,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_left_rounded, color: scheme.onErrorContainer),
            ],
          ),
        ),
      ),
    );
  }
}

/// الهيدر: تحية + تاريخ + نسبة إنجاز النهاردة.
class _GreetingHeader extends StatelessWidget {
  const _GreetingHeader();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final HabitStore store = context.watch<HabitStore>();

    final DateTime now = DateTime.now();
    final String greeting = now.hour < 12 ? 'صباح الخير' : 'مساء الخير';
    final String dateText = DateFormat('EEEE، d MMMM', 'ar').format(now);
    final Color onGradient = AppTheme.onHero(context);
    final Color muted = onGradient.withValues(alpha: 0.8);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: AppTheme.heroGradient(context),
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: theme.colorScheme.primary.withValues(alpha: 0.18),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  dateText,
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
                const SizedBox(height: 2),
                Text(
                  greeting,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: onGradient,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Icon(Icons.bolt_rounded, size: 18, color: muted),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '${store.satisfiedTodayCount} من ${store.habitCount} عادات في أمان',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ProgressRing(progress: store.todayProgress, size: 112, stroke: 7),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.sidePadding});

  final double sidePadding;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final HabitStore store = context.watch<HabitStore>();

    return Padding(
      padding: EdgeInsets.fromLTRB(sidePadding + 4, 18, sidePadding + 4, 0),
      child: Row(
        children: <Widget>[
          Text('عاداتك', style: theme.textTheme.titleLarge),
          const Spacer(),
          Text(
            habitCountLabel(store.habitCount),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _DeleteBackground extends StatelessWidget {
  const _DeleteBackground();

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      alignment: AlignmentDirectional.centerEnd,
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.delete_outline_rounded, color: scheme.onErrorContainer),
          const SizedBox(width: 8),
          Text(
            'حذف',
            style: TextStyle(
              color: scheme.onErrorContainer,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
