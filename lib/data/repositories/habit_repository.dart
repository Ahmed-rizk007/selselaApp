import '../models/habit.dart';
import '../services/json_file_storage.dart';

/// المسؤول الوحيد عن قراءة وكتابة العادات.
///
/// فصل الطبقة دي عن الـ State بيخلّينا نقدر نبدّل طريقة التخزين بعدين
/// (مثلاً Firebase) من غير ما نلمس الواجهة.
class HabitRepository {
  HabitRepository({JsonFileStorage? storage})
      : _storage = storage ?? JsonFileStorage('habits.json');

  final JsonFileStorage _storage;

  Future<List<Habit>> loadAll() async {
    final raw = await _storage.read();
    if (raw is! List) return <Habit>[];

    final habits = <Habit>[];
    for (final item in raw) {
      if (item is Map) {
        try {
          habits.add(Habit.fromJson(item.cast<String, dynamic>()));
        } catch (_) {
          // سجل بايظ واحد مايوقفش التطبيق كله.
        }
      }
    }
    return habits;
  }

  /// لازم نعرف نفرّق بين "مفيش ملف خالص" (أول تشغيل) و"الملف موجود
  /// لكن المستخدم مسح كل العادات" — الأول بياخد بيانات تجريبية والتاني لأ.
  Future<bool> exists() => _storage.exists();

  Future<void> saveAll(List<Habit> habits) =>
      _storage.write(habits.map((Habit h) => h.toJson()).toList());

  Future<void> clear() => _storage.clear();
}
