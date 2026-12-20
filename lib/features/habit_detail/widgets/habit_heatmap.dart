import 'package:material_ui/material_ui.dart';

import '../../../core/utils/day_key.dart';

/// خريطة حرارية للأشهر الأخيرة (نمط GitHub) — كل مربع يوم.
///
/// مرسومة يدوياً بـ Row/Column بدل أي مكتبة رسوم، عشان نتحكم في الشكل
/// بالكامل وتفضل خفيفة على الأداء.
///
/// الاتجاه مثبّت LTR عن قصد: الخرائط الزمنية معروفة إنها بتقرأ من
/// الشمال (الأقدم) لليمين (النهاردة)، فبنكسر اتجاه التطبيق العربي جوه
/// الخريطة بس عشان تبقى مفهومة من أول نظرة.
class HabitHeatmap extends StatelessWidget {
  const HabitHeatmap({
    super.key,
    required this.doneDays,
    required this.color,
    this.weeks = 12,
  });

  final Set<String> doneDays;
  final Color color;
  final int weeks;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DateTime today = DayKey.today();
    final int todayDow = DayKey.weekdayIndex(today);
    final DateTime startDay =
        DayKey.addDays(today, -((weeks - 1) * 7 + todayDow));
    final int todayIndex = DayKey.index(today);

    const double gap = 3;
    const double labelWidth = 14;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double available = constraints.maxWidth - labelWidth - 10;
        final double cell =
            ((available - gap * (weeks - 1)) / weeks).clamp(6.0, 20.0);
        final double gridWidth = weeks * cell + gap * (weeks - 1);

        final List<Widget> columns = <Widget>[];
        for (var w = 0; w < weeks; w++) {
          final List<Widget> rows = <Widget>[];
          for (var r = 0; r < 7; r++) {
            final DateTime day = DayKey.addDays(startDay, w * 7 + r);
            final bool isFuture = DayKey.index(day) > todayIndex;
            final bool done = !isFuture && doneDays.contains(DayKey.of(day));

            rows.add(
              Container(
                width: cell,
                height: cell,
                margin: EdgeInsets.only(bottom: r == 6 ? 0 : gap),
                decoration: BoxDecoration(
                  color: isFuture
                      ? Colors.transparent
                      : done
                          ? color
                          : theme.colorScheme.onSurface.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(cell * 0.3),
                ),
              ),
            );
          }
          columns.add(Column(mainAxisSize: MainAxisSize.min, children: rows));
          if (w != weeks - 1) columns.add(const SizedBox(width: gap));
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    width: labelWidth,
                    child: _DayLabels(cell: cell, gap: gap),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: gridWidth,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: columns,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Text(
                  'آخر ${(weeks / 4).round()} شهور',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                _Legend(color: color),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _DayLabels extends StatelessWidget {
  const _DayLabels({required this.cell, required this.gap});

  final double cell;
  final double gap;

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
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: List<Widget>.generate(7, (int i) {
        return Container(
          height: cell,
          margin: EdgeInsets.only(bottom: i == 6 ? 0 : gap),
          alignment: Alignment.center,
          child: Text(
            _labels[i],
            style: TextStyle(
              fontSize: 9,
              height: 1,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        );
      }),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          'أقل',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 6),
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 4),
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 4),
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          'أكثر',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
