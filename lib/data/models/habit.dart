import '../../core/utils/day_key.dart';

/// العادة الواحدة.
///
/// كل عادة عندها مجموعة أيام اتسجّلت، مخزّنة كمفاتيح نصية `YYYY-MM-DD`.
/// الاختيار ده مقصود: بيخلّينا نقدر نحسب السلاسل بسرعة من غير ما نفتح
/// قاعدة بيانات، وبيخلّي شكل ملف التخزين مقروء لو فتحناه.
///
/// [updatedAt] بيستخدم في المزامنة مع السيرفر: عند التعارض بين نسخة
/// الجهاز ونسخة السيرفر، الأحدث في [updatedAt] هي اللي تكسب.
/// [deleted] حذف ناعم (tombstone): العادة المحذوفة بتفضل موجودة في
/// البيانات عشان الحذف يوصل للسيرفر وباقي الأجهزة، لكنها مش بتظهر
/// في الواجهة.
class Habit {
  Habit({
    required this.id,
    required this.name,
    required this.iconIndex,
    required this.colorValue,
    required this.createdAt,
    required this.doneDays,
    DateTime? updatedAt,
    this.deleted = false,
    int weeklyGoal = 7,
  }) : updatedAt = updatedAt ?? createdAt,
       weeklyGoal = normalizeWeeklyGoal(weeklyGoal);

  /// تطبيع الهدف الأسبوعي: دايمًا من ١ لـ٧، والافتراضي ٧ (كل يوم).
  static int normalizeWeeklyGoal(Object? value) {
    final int parsed = value is num ? value.toInt() : 7;
    return parsed.clamp(1, 7);
  }

  factory Habit.create({
    required String name,
    required int iconIndex,
    required int colorValue,
    DateTime? createdAt,
    int weeklyGoal = 7,
  }) {
    final DateTime now = DateTime.now();
    return Habit(
      id: 'h${now.microsecondsSinceEpoch}',
      name: name,
      iconIndex: iconIndex,
      colorValue: colorValue,
      createdAt: createdAt ?? now,
      updatedAt: now,
      weeklyGoal: weeklyGoal,
      doneDays: <String>{},
    );
  }

  final String id;
  final String name;
  final int iconIndex;
  final int colorValue;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool deleted;

  /// الهدف الأسبوعي: عدد مرات التنفيذ المطلوبة في الأسبوع (١–٧).
  /// ٧ يعني عادة يومية زي السلوك الأصلي بالظبط.
  final int weeklyGoal;
  final Set<String> doneDays;

  bool get isDaily => weeklyGoal >= 7;

  bool isDoneOn(DateTime day) => doneDays.contains(DayKey.of(day));

  Habit copyWith({
    String? name,
    int? iconIndex,
    int? colorValue,
    Set<String>? doneDays,
    DateTime? updatedAt,
    bool? deleted,
    int? weeklyGoal,
  }) {
    return Habit(
      id: id,
      name: name ?? this.name,
      iconIndex: iconIndex ?? this.iconIndex,
      colorValue: colorValue ?? this.colorValue,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
      weeklyGoal: weeklyGoal ?? this.weeklyGoal,
      doneDays: doneDays ?? this.doneDays,
    );
  }

  /// تسجيل يوم أو إلغاء تسجيله، وبترجّع نسخة جديدة (immutable).
  Habit toggleDay(DateTime day) {
    final next = <String>{...doneDays};
    final key = DayKey.of(day);
    if (!next.remove(key)) {
      next.add(key);
    }
    return copyWith(doneDays: next);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'iconIndex': iconIndex,
    'colorValue': colorValue,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'deleted': deleted,
    'weeklyGoal': weeklyGoal,
    'doneDays': doneDays.toList()..sort(),
  };

  factory Habit.fromJson(Map<String, dynamic> json) {
    final rawDays = json['doneDays'];
    final DateTime createdAt =
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now();
    return Habit(
      id: json['id'] as String,
      name: (json['name'] as String?)?.trim() ?? '',
      iconIndex: (json['iconIndex'] as num?)?.toInt() ?? 0,
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF2E9E6B,
      createdAt: createdAt,
      // بيانات قديمة من قبل المزامنة مفيهاش updatedAt — بنعتبر
      // تاريخ الإنشاء هو آخر تعديل.
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? createdAt,
      deleted: json['deleted'] == true,
      // بيانات قديمة من قبل الأهداف المرنة مفيهاش weeklyGoal → يومي.
      weeklyGoal: normalizeWeeklyGoal(json['weeklyGoal']),
      doneDays: rawDays is List
          ? rawDays.map((dynamic e) => e.toString()).toSet()
          : <String>{},
    );
  }
}
