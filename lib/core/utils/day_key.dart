/// أدوات التعامل مع "اليوم" داخل التطبيق.
///
/// بنحوّل كل تاريخ لمفتاح نصي بالشكل `YYYY-MM-DD` عشان يبقى سهل نخزّنه
/// ونقارنه، وبنستخدم ترقيم أيام ثابت عشان نحسب السلاسل بدون مشاكل
/// التوقيت الصيفي (DST).
class DayKey {
  const DayKey._();

  /// تحويل تاريخ لمفتاح زي `2026-12-11`.
  static String of(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// تحويل مفتاح `2026-12-11` لتاريخ.
  static DateTime parse(String key) {
    final parts = key.split('-');
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  /// رقم اليوم من 1970 (بالتوقيت العالمي) — بيخلّي حساب "متتالي؟" مضمون.
  static int index(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  /// تاريخ اليوم بدون ساعة.
  static DateTime today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  /// إضافة أو طرح أيام مع تجاهل الساعة.
  static DateTime addDays(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  /// ترتيب اليوم داخل الأسبوع بحيث يكون السبت = 0.
  ///
  /// Dart بيبدأ الأسبوع من الاثنين (1)، فبنزحّح الرقم يوم عشان يناسب
  /// التقويم المصري.
  static int weekdayIndex(DateTime date) => (date.weekday + 1) % 7;

  /// هل التاريخين في نفس اليوم؟
  static bool isSameDay(DateTime a, DateTime b) => index(a) == index(b);
}
