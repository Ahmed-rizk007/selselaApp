/// صيغ الجمع العربية — التفاصيل الصغيرة دي بتفرق في تقييم المشروع.
///
/// العربي مفيهوش قاعدة "أضف s"، فبنختار الصيغة الصح حسب العدد:
/// 0 / 1 / 2 / 3-10 / 11 وأكثر.
library;

String habitCountLabel(int count) {
  if (count == 0) return 'مفيش عادات';
  if (count == 1) return 'عادة واحدة';
  if (count == 2) return 'عادتين';
  if (count <= 10) return '$count عادات';
  return '$count عادة';
}

String dayCountLabel(int count) {
  if (count == 0) return 'مفيش أيام';
  if (count == 1) return 'يوم واحد';
  if (count == 2) return 'يومين';
  if (count <= 10) return '$count أيام';
  return '$count يوم';
}

String streakLabelFor(int count) {
  if (count <= 0) return 'ابدأ سلسلة النهاردة';
  if (count == 1) return 'يوم واحد متواصل';
  if (count == 2) return 'يومين متواصلين';
  if (count <= 10) return '$count أيام متواصلة';
  return '$count يوم متواصل';
}

String weekStreakLabelFor(int count) {
  if (count <= 0) return 'ابدأ سلسلة أسبوعية';
  if (count == 1) return 'أسبوع واحد متواصل';
  if (count == 2) return 'أسبوعين متواصلين';
  if (count <= 10) return '$count أسابيع متواصلة';
  return '$count أسبوع متواصل';
}

/// وصف الهدف الأسبوعي: «كل يوم» أو «٣ مرات في الأسبوع».
String weeklyGoalLabel(int goal) {
  if (goal >= 7) return 'كل يوم';
  if (goal == 1) return 'مرة في الأسبوع';
  if (goal == 2) return 'مرتين في الأسبوع';
  return '$goal مرات في الأسبوع';
}
