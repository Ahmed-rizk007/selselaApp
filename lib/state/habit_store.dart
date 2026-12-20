import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/utils/day_key.dart';
import '../core/utils/habit_stats.dart';
import '../data/demo_habits.dart';
import '../data/models/habit.dart';
import '../data/repositories/habit_repository.dart';

/// الحالة المركزية لكل العادات.
///
/// الواجهة بتقرأ من هنا وبس، فأي تغيير (إضافة/تعديل/تسجيل يوم) بيمر من
/// مكان واحد. بعد كل تعديل بنحفظ في الملف على الجهاز.
class HabitStore extends ChangeNotifier {
  HabitStore(this._repository);

  final HabitRepository _repository;
  final List<Habit> _habits = <Habit>[];

  bool _isLoading = true;
  String? _error;

  List<Habit> get habits => List<Habit>.unmodifiable(_habits);
  bool get isLoading => _isLoading;
  bool get isEmpty => _habits.isEmpty;
  int get habitCount => _habits.length;
  String? get error => _error;

  /// عدد العادات اللي اتسجّلت النهاردة.
  int get doneTodayCount {
    final DateTime today = DayKey.today();
    return _habits.where((Habit h) => h.isDoneOn(today)).length;
  }

  /// نسبة إنجاز النهاردة من 0 لـ 1.
  double get todayProgress =>
      _habits.isEmpty ? 0 : doneTodayCount / _habits.length;

  /// إجمالي عدد التسجيلات في كل العادات.
  int get totalCheckIns =>
      _habits.fold(0, (int sum, Habit h) => sum + h.doneDays.length);

  /// أطول سلسلة موجودة حالياً بين كل العادات.
  int get bestStreak {
    if (_habits.isEmpty) return 0;
    return _habits
        .map((Habit h) => HabitStats.bestStreak(h.doneDays))
        .reduce(math.max);
  }

  /// أعلى سلسلة "حالية" بين كل العادات.
  int get topCurrentStreak {
    if (_habits.isEmpty) return 0;
    return _habits
        .map((Habit h) => HabitStats.currentStreak(h.doneDays))
        .reduce(math.max);
  }

  Habit? byId(String id) {
    for (final Habit habit in _habits) {
      if (habit.id == id) return habit;
    }
    return null;
  }

  /// تحميل البيانات أول مرة. لو مفيش ملف محفوظ، بنزرع بيانات تجريبية
  /// عشان التطبيق مايفتحش فاضي في العرض.
  Future<void> load() async {
    _isLoading = true;
    notifyListeners();

    try {
      final List<Habit> loaded = await _repository.loadAll();
      _habits
        ..clear()
        ..addAll(loaded);

      final bool hasSavedFile = await _repository.exists();
      if (_habits.isEmpty && !hasSavedFile) {
        _habits.addAll(buildDemoHabits());
        await _repository.saveAll(_habits);
      }
      _error = null;
    } catch (_) {
      _error = 'تعذّر تحميل البيانات من الجهاز.';
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> addHabit(Habit habit) async {
    _habits.add(habit);
    notifyListeners();
    await _persist();
  }

  Future<void> updateHabit(Habit habit) async {
    final int index = _habits.indexWhere((Habit h) => h.id == habit.id);
    if (index == -1) return;
    _habits[index] = habit;
    notifyListeners();
    await _persist();
  }

  /// تسجيل/إلغاء تسجيل النهاردة.
  Future<void> toggleToday(Habit habit) =>
      updateHabit(habit.toggleDay(DayKey.today()));

  Future<void> deleteHabit(String id) async {
    _habits.removeWhere((Habit h) => h.id == id);
    notifyListeners();
    await _persist();
  }

  /// رجوع عادة اتحذفت بالغلط (بيستخدمها زرار "تراجع").
  Future<void> restoreHabit(Habit habit) async {
    if (byId(habit.id) != null) return;
    _habits.add(habit);
    _habits.sort((Habit a, Habit b) => a.createdAt.compareTo(b.createdAt));
    notifyListeners();
    await _persist();
  }

  /// مسح كل البيانات (بتُستخدم من الإعدادات).
  Future<void> clearAll() async {
    _habits.clear();
    notifyListeners();
    await _persist();
  }

  /// استعادة البيانات التجريبية.
  Future<void> restoreDemoData() async {
    _habits
      ..clear()
      ..addAll(buildDemoHabits());
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    try {
      await _repository.saveAll(_habits);
      _error = null;
    } catch (_) {
      _error = 'تعذّر حفظ البيانات على الجهاز.';
    }
  }
}
