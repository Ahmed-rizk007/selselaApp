import 'package:flutter_test/flutter_test.dart';
import 'package:selsela/data/models/habit.dart';

/// اختبارات تحويل العادة لـ JSON وبالعكس + تعديل الأيام.
void main() {
  Habit sample() => Habit(
    id: 'h1',
    name: 'قراءة',
    iconIndex: 3,
    colorValue: 0xFF2E9E6B,
    createdAt: DateTime(2026, 1, 1),
    doneDays: <String>{'2026-01-01', '2026-01-02'},
  );

  group('التحويل لـ JSON', () {
    test('بيرجع نفس البيانات بعد التحويل العكسي', () {
      final Habit original = sample();
      final Habit restored = Habit.fromJson(original.toJson());

      expect(restored.id, original.id);
      expect(restored.name, original.name);
      expect(restored.iconIndex, original.iconIndex);
      expect(restored.colorValue, original.colorValue);
      expect(restored.createdAt, original.createdAt);
      expect(restored.doneDays, original.doneDays);
    });

    test('بيتحمّل بيانات ناقصة من غير ما يقع', () {
      final Habit habit = Habit.fromJson(<String, dynamic>{'id': 'x'});
      expect(habit.name, '');
      expect(habit.doneDays, isEmpty);
      expect(habit.iconIndex, 0);
    });

    test('الهدف الأسبوعي افتراضي ٧ وبيتظبط بين ١ و٧ وبيتحفظ', () {
      expect(sample().weeklyGoal, 7);
      expect(sample().copyWith(weeklyGoal: 3).weeklyGoal, 3);
      expect(sample().copyWith(weeklyGoal: 99).weeklyGoal, 7);
      expect(sample().copyWith(weeklyGoal: 0).weeklyGoal, 1);
      final Habit restored = Habit.fromJson(
        sample().copyWith(weeklyGoal: 3).toJson(),
      );
      expect(restored.weeklyGoal, 3);
      // JSON قديم من غير الحقل = عادة يومية.
      expect(Habit.fromJson(<String, dynamic>{'id': 'x'}).weeklyGoal, 7);
    });

    test('بيتجاهل الأيام لو مش قائمة', () {
      final Habit habit = Habit.fromJson(<String, dynamic>{
        'id': 'x',
        'name': 'اختبار',
        'doneDays': 'مش قائمة',
      });
      expect(habit.doneDays, isEmpty);
    });
  });

  group('تسجيل الأيام', () {
    test('toggleDay بيضيف اليوم لو مش موجود', () {
      final Habit habit = Habit.create(
        name: 'مشي',
        iconIndex: 0,
        colorValue: 0xFF2E9E6B,
      );
      final Habit toggled = habit.toggleDay(DateTime(2026, 5, 5));
      expect(toggled.isDoneOn(DateTime(2026, 5, 5)), isTrue);
      expect(habit.isDoneOn(DateTime(2026, 5, 5)), isFalse); // الأصل ما اتغيّرش
    });

    test('toggleDay بيشيل اليوم لو موجود', () {
      final Habit habit = sample();
      final Habit toggled = habit.toggleDay(DateTime(2026, 1, 1));
      expect(toggled.isDoneOn(DateTime(2026, 1, 1)), isFalse);
      expect(toggled.doneDays.length, 1);
    });

    test('copyWith بيغيّر الاسم ويسيب الأيام زي ما هي', () {
      final Habit habit = sample().copyWith(name: 'اسم جديد');
      expect(habit.name, 'اسم جديد');
      expect(habit.doneDays.length, 2);
      expect(habit.id, 'h1');
    });
  });
}
