import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../state/appearance_store.dart';
import '../../state/auth_store.dart';
import '../../state/habit_store.dart';
import '../../state/reminder_store.dart';

/// الإعدادات: الحساب + المظهر + إدارة البيانات + معلومات التطبيق.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppearanceStore appearance = context.watch<AppearanceStore>();
    final HabitStore store = context.watch<HabitStore>();
    final AuthStore auth = context.watch<AuthStore>();
    final ReminderStore reminder = context.watch<ReminderStore>();

    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: <Widget>[
          const _SectionLabel('الحساب'),
          Container(
            decoration: AppTheme.cardDecoration(context),
            child: Column(
              children: <Widget>[
                ListTile(
                  leading: const Icon(Icons.person_outline_rounded),
                  title: Text(auth.userName ?? 'مستخدم سِلسلة'),
                  subtitle: Text(
                    auth.userEmail ?? '',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    store.syncState == SyncState.ok
                        ? Icons.cloud_done_outlined
                        : store.syncState == SyncState.syncing
                            ? Icons.sync_rounded
                            : Icons.cloud_off_outlined,
                  ),
                  title: const Text('حالة المزامنة'),
                  subtitle: Text(
                    store.syncLabel,
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: 'زامِن دلوقتي',
                    onPressed: () => store.syncNow(),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    Icons.logout_rounded,
                    color: theme.colorScheme.error,
                  ),
                  title: Text(
                    'تسجيل الخروج',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  onTap: () => _logout(context, auth),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const _SectionLabel('المظهر'),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: AppTheme.cardDecoration(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('وضع العرض', style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  'غيّر شكل التطبيق حسب الوقت أو مزاجك.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: const <ButtonSegment<ThemeMode>>[
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.light,
                        label: Text('فاتح'),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.dark,
                        label: Text('غامق'),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.system,
                        label: Text('النظام'),
                      ),
                    ],
                    selected: <ThemeMode>{appearance.mode},
                    onSelectionChanged: (Set<ThemeMode> selection) =>
                        appearance.setMode(selection.first),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const _SectionLabel('التذكير اليومي'),
          Container(
            decoration: AppTheme.cardDecoration(context),
            child: Column(
              children: <Widget>[
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_active_outlined),
                  title: const Text('تذكير يومي بالعادات'),
                  subtitle: Text(
                    reminder.enabled
                        ? 'هيوصلك تنبيه بملخص عادات النهاردة وأعلى عادة خطرًا.'
                        : 'تنبيه محلي على جهازك، من غير سيرفر.',
                    style: theme.textTheme.bodySmall,
                  ),
                  value: reminder.enabled,
                  onChanged: (bool value) async {
                    if (value) {
                      final bool ok = await reminder.enable(store.habits);
                      if (!ok && context.mounted) {
                        _toast(
                          context,
                          reminder.errorMessage ??
                              'إذن الإشعارات اترفض، فالتذكير مش هيشتغل.',
                        );
                      }
                    } else {
                      await reminder.disable();
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.schedule_rounded),
                  title: const Text('وقت التذكير'),
                  subtitle: Text(
                    reminder.timeLabel,
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: const Icon(Icons.chevron_left_rounded),
                  enabled: reminder.enabled,
                  onTap: () async {
                    final TimeOfDay? picked = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay(
                        hour: reminder.hour,
                        minute: reminder.minute,
                      ),
                    );
                    if (picked != null) {
                      await reminder.setTime(
                        picked.hour,
                        picked.minute,
                        store.habits,
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const _SectionLabel('البيانات'),
          Container(
            decoration: AppTheme.cardDecoration(context),
            child: Column(
              children: <Widget>[
                ListTile(
                  leading: const Icon(Icons.restart_alt_rounded),
                  title: const Text('استعادة البيانات التجريبية'),
                  subtitle: Text(
                    'ترجّع العادات الأربعة الافتراضية',
                    style: theme.textTheme.bodySmall,
                  ),
                  onTap: () => _restoreDemo(context, store),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    Icons.delete_forever_outlined,
                    color: theme.colorScheme.error,
                  ),
                  title: Text(
                    'مسح كل البيانات',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  subtitle: Text(
                    'عدد العادات حالياً: ${store.habitCount}',
                    style: theme.textTheme.bodySmall,
                  ),
                  onTap: () => _clearAll(context, store),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const _SectionLabel('عن التطبيق'),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: AppTheme.cardDecoration(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Icon(
                        Icons.auto_graph_rounded,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('سِلسلة', style: theme.textTheme.titleMedium),
                        Text(
                          'الإصدار ١.٠.٠',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'متتبّع عادات يومية بواجهة عربية كاملة. '
                  'بيركّز على فكرة واحدة: إنك تحافظ على السلسلة، مش على الكمال.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.smartphone_rounded,
                      size: 16,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'بياناتك محفوظة على جهازك وبتتزامن مع حسابك لما الإنترنت يتوفر — التطبيق شغّال أوفلاين كمان.',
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
        ],
      ),
    );
  }

  Future<void> _logout(BuildContext context, AuthStore auth) async {
    final bool ok = await _confirm(
      context,
      title: 'تسجيل الخروج',
      message: 'هتخرج من حسابك وترجع لصفحة الدخول. '
          'عاداتك هتفضل محفوظة على الجهاز وفي حسابك.',
      confirmLabel: 'خروج',
      destructive: true,
    );
    if (!ok) return;
    await auth.logout();
    // AuthGate هيرجّع لصفحة الدخول تلقائيًا.
  }

  Future<void> _restoreDemo(BuildContext context, HabitStore store) async {
    final bool ok = await _confirm(
      context,
      title: 'استعادة البيانات التجريبية',
      message: 'هيتم استبدال العادات الحالية بالعادات التجريبية الأربعة. تكمل؟',
      confirmLabel: 'استعادة',
    );
    if (!ok) return;
    await store.restoreDemoData();
    if (context.mounted) _toast(context, 'تمت استعادة البيانات التجريبية');
  }

  Future<void> _clearAll(BuildContext context, HabitStore store) async {
    final bool ok = await _confirm(
      context,
      title: 'مسح كل البيانات',
      message: 'هتتحذف كل العادات وكل السجلات نهائياً من الجهاز. تكمل؟',
      confirmLabel: 'مسح',
      destructive: true,
    );
    if (!ok) return;
    await store.clearAll();
    if (context.mounted) _toast(context, 'تم مسح كل البيانات');
  }

  Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    bool destructive = false,
  }) async {
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(88, 44),
              backgroundColor:
                  destructive ? Theme.of(context).colorScheme.error : null,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  void _toast(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 4, bottom: 10),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
