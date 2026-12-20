import 'package:material_ui/material_ui.dart';

/// الأيقونات والألوان المسموح بيها للعادة.
///
/// بنخزّن **رقم** الأيقونة واللون مش الكائن نفسه، لأن Flutter بيعمل
/// Tree Shaking لخط أيقونات Material في نسخة الـ Release ويرفض أي
/// `IconData` معمول في وقت التشغيل. الأرقام هنا بيدوّر على قوائم ثابتة.
class HabitCatalog {
  const HabitCatalog._();

  static const List<IconData> icons = <IconData>[
    Icons.water_drop_outlined,
    Icons.menu_book_outlined,
    Icons.fitness_center,
    Icons.self_improvement,
    Icons.bedtime_outlined,
    Icons.restaurant_outlined,
    Icons.brush_outlined,
    Icons.code,
    Icons.school_outlined,
    Icons.savings_outlined,
    Icons.directions_run,
    Icons.spa_outlined,
    Icons.music_note_outlined,
    Icons.smartphone,
    Icons.eco_outlined,
    Icons.volunteer_activism_outlined,
    Icons.edit_note,
    Icons.language,
    Icons.work_outline,
    Icons.favorite_outline,
  ];

  /// قيم الألوان (ARGB) — بنخزّن الرقم وبعدين نعمل منه `Color`.
  static const List<int> colorValues = <int>[
    0xFF2E9E6B,
    0xFF1E88A8,
    0xFF3D6FD8,
    0xFF7B5CD6,
    0xFFE0813A,
    0xFFD95C7A,
    0xFFC0453F,
    0xFFB58A2B,
  ];

  static int get iconCount => icons.length;
  static int get colorCount => colorValues.length;

  /// أيقونة آمنة للرقم المخزَّن مهما كان قديم أو غلط.
  static IconData iconAt(int index) => icons[index.clamp(0, icons.length - 1)];

  /// لون آمن للرقم المخزَّن.
  static Color colorAt(int value) => Color(value);

  static Color colorAtOffset(int offset) =>
      Color(colorValues[offset.clamp(0, colorValues.length - 1)]);
}
