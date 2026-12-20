import '../../core/utils/day_key.dart';

/// العادة الواحدة.
///
/// كل عادة عندها مجموعة أيام اتسجّلت، مخزّنة كمفاتيح نصية `YYYY-MM-DD`.
/// الاختيار ده مقصود: بيخلّينا نقدر نحسب السلاسل بسرعة من غير ما نفتح
/// قاعدة بيانات، وبيخلّي شكل ملف التخزين مقروء لو فتحناه.
class Habit {
  const Habit({
    required this.id,
    required this.name,
    required this.iconIndex,
    required this.colorValue,
    required this.createdAt,
    required this.doneDays,
  });

  factory Habit.create({
    required String name,
    required int iconIndex,
    required int colorValue,
    DateTime? createdAt,
  }) {
    return Habit(
      id: 'h${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      iconIndex: iconIndex,
      colorValue: colorValue,
      createdAt: createdAt ?? DateTime.now(),
      doneDays: <String>{},
    );
  }

  final String id;
  final String name;
  final int iconIndex;
  final int colorValue;
  final DateTime createdAt;
  final Set<String> doneDays;

  bool isDoneOn(DateTime day) => doneDays.contains(DayKey.of(day));

  Habit copyWith({
    String? name,
    int? iconIndex,
    int? colorValue,
    Set<String>? doneDays,
  }) {
    return Habit(
      id: id,
      name: name ?? this.name,
      iconIndex: iconIndex ?? this.iconIndex,
      colorValue: colorValue ?? this.colorValue,
      createdAt: createdAt,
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
        'doneDays': doneDays.toList()..sort(),
      };

  factory Habit.fromJson(Map<String, dynamic> json) {
    final rawDays = json['doneDays'];
    return Habit(
      id: json['id'] as String,
      name: (json['name'] as String?)?.trim() ?? '',
      iconIndex: (json['iconIndex'] as num?)?.toInt() ?? 0,
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF2E9E6B,
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      doneDays: rawDays is List
          ? rawDays.map((dynamic e) => e.toString()).toSet()
          : <String>{},
    );
  }
}
