import 'package:material_ui/material_ui.dart';

/// هوية التطبيق البصرية: ألوان + نصوص + أشكال موحّدة.
///
/// كل حاجة في مكان واحد عشان لو حبينا نغيّر اللون الأساسي، يتغيّر
/// التطبيق كله من سطر واحد.
class AppTheme {
  const AppTheme._();

  static const Color seed = Color(0xFF1F8A70);

  /// لون الخلفية الغامق/الفاتح.
  static const Color _darkBackground = Color(0xFF0D1211);
  static const Color _lightBackground = Color(0xFFF5F7F6);
  static const Color _darkSurface = Color(0xFF141B19);

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final bool isDark = brightness == Brightness.dark;
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );

    final ThemeData base = ThemeData(colorScheme: scheme);

    return base.copyWith(
      scaffoldBackgroundColor: isDark ? _darkBackground : _lightBackground,
      textTheme: base.textTheme
          .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface)
          .merge(
            const TextTheme(
              headlineMedium:
                  TextStyle(fontWeight: FontWeight.w800, height: 1.25),
              headlineSmall:
                  TextStyle(fontWeight: FontWeight.w700, height: 1.3),
              titleLarge: TextStyle(fontWeight: FontWeight.w700, height: 1.3),
              titleMedium:
                  TextStyle(fontWeight: FontWeight.w600, height: 1.35),
              bodyLarge: TextStyle(height: 1.6),
              bodyMedium: TextStyle(height: 1.6),
              bodySmall: TextStyle(height: 1.5),
            ),
          ),
      appBarTheme: AppBarThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: scheme.onSurface,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: isDark ? const Color(0xFF18201E) : Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: isDark ? 0.4 : 0.8),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: scheme.error, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }

  /// تدرّج الهيدر والبطاقات الملوّنة.
  ///
  /// في الوضع الفاتح بنستخدم اللون الأساسي (غامق) مع نص أبيض، لكن في
  /// الوضع الغامق اللون الأساسي بقى فاتح — فنستخدم `primaryContainer`
  /// عشان التباين يفضل مريح للعين.
  static List<Color> heroGradient(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool isDark = theme.brightness == Brightness.dark;
    final Color base = isDark ? scheme.primaryContainer : scheme.primary;
    return <Color>[
      base,
      Color.lerp(base, Colors.black, isDark ? 0.22 : 0.38)!,
    ];
  }

  /// لون النص المناسب فوق [heroGradient].
  static Color onHero(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return theme.brightness == Brightness.dark
        ? theme.colorScheme.onPrimaryContainer
        : Colors.white;
  }

  /// شكل الكروت الموحّد — بيتستخدم في كل الشاشات.
  static BoxDecoration cardDecoration(
    BuildContext context, {
    double radius = 22,
  }) {
    final ThemeData theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    return BoxDecoration(
      color: isDark ? _darkSurface : Colors.white,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: theme.colorScheme.outlineVariant
            .withValues(alpha: isDark ? 0.25 : 0.55),
      ),
      boxShadow: isDark
          ? const <BoxShadow>[]
          : <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
    );
  }
}
