import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/habit_catalog.dart';
import '../../core/utils/arabic_plural.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/habit.dart';
import '../../state/habit_store.dart';

/// شاشة إضافة عادة جديدة أو تعديل عادة موجودة.
class HabitFormScreen extends StatefulWidget {
  const HabitFormScreen({super.key, this.existing});

  final Habit? existing;

  @override
  State<HabitFormScreen> createState() => _HabitFormScreenState();
}

class _HabitFormScreenState extends State<HabitFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late int _iconIndex;
  late int _colorIndex;
  late int _weeklyGoal;
  bool _saving = false;

  bool get _isEditing => widget.existing != null;

  Color get _color => HabitCatalog.colorAtOffset(_colorIndex);

  @override
  void initState() {
    super.initState();
    final Habit? existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _iconIndex = (existing?.iconIndex ?? 0).clamp(
      0,
      HabitCatalog.iconCount - 1,
    );
    final int found = existing == null
        ? -1
        : HabitCatalog.colorValues.indexOf(existing.colorValue);
    _colorIndex = found < 0 ? 0 : found;
    _weeklyGoal = existing?.weeklyGoal ?? 7;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    FocusScope.of(context).unfocus();
    setState(() => _saving = true);

    final HabitStore store = context.read<HabitStore>();
    final String name = _nameController.text.trim();

    if (_isEditing) {
      await store.updateHabit(
        widget.existing!.copyWith(
          name: name,
          iconIndex: _iconIndex,
          colorValue: HabitCatalog.colorValues[_colorIndex],
          weeklyGoal: _weeklyGoal,
        ),
      );
    } else {
      await store.addHabit(
        Habit.create(
          name: name,
          iconIndex: _iconIndex,
          colorValue: HabitCatalog.colorValues[_colorIndex],
          weeklyGoal: _weeklyGoal,
        ),
      );
    }

    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'تعديل العادة' : 'عادة جديدة')),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
          children: <Widget>[
            _Preview(
              name: _nameController.text.trim(),
              iconIndex: _iconIndex,
              color: _color,
              weeklyGoal: _weeklyGoal,
            ),
            const SizedBox(height: 26),
            Text('اسم العادة', style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            TextFormField(
              controller: _nameController,
              textInputAction: TextInputAction.done,
              maxLength: 40,
              onChanged: (_) => setState(() {}),
              onFieldSubmitted: (_) => _save(),
              decoration: const InputDecoration(
                hintText: 'مثال: اقرأ ٢٠ صفحة',
                counterText: '',
              ),
              validator: (String? value) {
                final String text = (value ?? '').trim();
                if (text.isEmpty) return 'اكتب اسم للعادة الأول';
                if (text.length < 2) return 'الاسم قصير جداً';
                return null;
              },
            ),
            const SizedBox(height: 22),
            Text('اختر أيقونة', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: List<Widget>.generate(HabitCatalog.iconCount, (int i) {
                final bool selected = i == _iconIndex;
                return _IconChoice(
                  icon: HabitCatalog.icons[i],
                  color: _color,
                  selected: selected,
                  onTap: () => setState(() => _iconIndex = i),
                );
              }),
            ),
            const SizedBox(height: 22),
            Text('اختر لون', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            Wrap(
              spacing: 9,
              runSpacing: 9,
              alignment: WrapAlignment.center,
              children: List<Widget>.generate(HabitCatalog.colorCount, (int i) {
                final Color color = HabitCatalog.colorAtOffset(i);
                final bool selected = i == _colorIndex;
                return GestureDetector(
                  onTap: () => setState(() => _colorIndex = i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected
                            ? theme.colorScheme.onSurface
                            : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                    child: selected
                        ? const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 20,
                          )
                        : null,
                  ),
                );
              }),
            ),
            const SizedBox(height: 22),
            Text('هدف الأسبوع', style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              'كام مرة في الأسبوع؟ لو حققت الهدف، مش لازم تسجّل باقي الأيام وسلسلتك تفضل عايشة.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: List<Widget>.generate(7, (int i) {
                final int goal = i + 1;
                return ChoiceChip(
                  label: Text(goal == 7 ? 'كل يوم' : '$goal مرات'),
                  selected: _weeklyGoal == goal,
                  onSelected: (_) => setState(() => _weeklyGoal = goal),
                );
              }),
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                weeklyGoalLabel(_weeklyGoal),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: _color,
                ),
              ),
            ),
            const SizedBox(height: 30),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(_isEditing ? 'حفظ التعديلات' : 'أضف العادة'),
            ),
          ],
        ),
      ),
    );
  }
}

/// معاينة حيّة للعادة أثناء الكتابة.
class _Preview extends StatelessWidget {
  const _Preview({
    required this.name,
    required this.iconIndex,
    required this.color,
    required this.weeklyGoal,
  });

  final String name;
  final int iconIndex;
  final Color color;
  final int weeklyGoal;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String label = name.isEmpty ? 'اسم العادة' : name;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppTheme.cardDecoration(context),
      child: Row(
        children: <Widget>[
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(HabitCatalog.iconAt(iconIndex), color: color, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'الهدف: ${weeklyGoalLabel(weeklyGoal)}',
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

class _IconChoice extends StatelessWidget {
  const _IconChoice({
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: selected ? color : theme.colorScheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: Icon(
          icon,
          size: 24,
          color: selected ? color : theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
