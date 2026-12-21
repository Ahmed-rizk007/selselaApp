import 'package:material_ui/material_ui.dart';

/// حلقة تقدّم دائرية بأنيميشن — بتستخدم في الهيدر وشاشة الإحصائيات.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.progress,
    this.size = 112,
    this.stroke = 7,
    this.foreground = Colors.white,
    this.background = Colors.white24,
  });

  final double progress;
  final double size;
  final double stroke;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) {
    // القيمة محصورة بين 0 و 1 عشان مايحصلش Overflow في الرسمة.
    final double target = progress.clamp(0.0, 1.0);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: target),
      duration: const Duration(milliseconds: 750),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double value, Widget? child) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              width: size,
              height: size,
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  // من غير Positioned.fill المؤشر بياخد مقاسه الافتراضي
                  // الصغير (36) مهما كان size، فالحلقة تفضل صغيرة.
                  Positioned.fill(
                    child: CircularProgressIndicator(
                      value: value,
                      strokeWidth: stroke,
                      strokeCap: StrokeCap.round,
                      color: foreground,
                      backgroundColor: background,
                    ),
                  ),
                  Icon(
                    value >= 0.995 ? Icons.check_circle : Icons.trending_up,
                    color: foreground,
                    size: size * 0.34,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${(value * 100).round()}٪',
              maxLines: 1,
              style: TextStyle(
                color: foreground,
                fontWeight: FontWeight.w800,
                fontSize: size * 0.24,
              ),
            ),
          ],
        );
      },
    );
  }
}
