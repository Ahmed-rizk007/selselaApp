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
  }) : updatedAt = updatedAt ?? createdAt;

  factory Habit.create({
    required String name,
    required int iconIndex,
    required int colorValue,
    DateTime? createdAt,
  }) {
    final DateTime now = DateTime.now();
    return Habit(
      id: 'h${now.microsecondsSinceEpoch}',
      name: name,
      iconIndex: iconIndex,
      colorValue: colorValue,
      createdAt: createdAt ?? now,
      updatedAt: now,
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
  final Set<String> doneDays;

  bool isDoneOn(DateTime day) => doneDays.contains(DayKey.of(day));

  Habit copyWith({
    String? name,
    int? iconIndex,
    int? colorValue,
    Set<String>? doneDays,
    DateTime? updatedAt,
    bool? deleted,
  }) {
    return Habit(
      id: id,
      name: name ?? this.name,
      iconIndex: iconIndex ?? this.iconIndex,
      colorValue: colorValue ?? this.colorValue,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deleted: deleted ?? this.deleted,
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
        'doneDays': doneDays.toList()..sort(),
      };

  factory Habit.fromJson(Map<String, dynamic> json) {
    final rawDays = json['doneDays'];
    final DateTime createdAt =
        DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now();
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
      doneDays: rawDays is List
          ? rawDays.map((dynamic e) => e.toString()).toSet()
          : <String>{},
    );
  }
}
