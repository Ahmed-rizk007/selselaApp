import 'package:material_ui/material_ui.dart';

/// زرار تسجيل اليوم: دايرة بتتلوّن وبتكبر شوية عند التسجيل.
class CheckButton extends StatelessWidget {
  const CheckButton({
    super.key,
    required this.isDone,
    required this.color,
    required this.onTap,
  });

  final bool isDone;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: isDone ? 'إلغاء تسجيل اليوم' : 'تسجيل اليوم',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutBack,
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isDone ? color : color.withValues(alpha: 0.10),
            border: Border.all(
              color: color.withValues(alpha: isDone ? 1 : 0.45),
              width: 1.5,
            ),
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            transitionBuilder: (Widget child, Animation<double> animation) =>
                ScaleTransition(scale: animation, child: child),
            child: Icon(
              isDone ? Icons.check_rounded : Icons.add_rounded,
              key: ValueKey<bool>(isDone),
              color: isDone ? Colors.white : color,
              size: 26,
            ),
          ),
        ),
      ),
    );
  }
}
