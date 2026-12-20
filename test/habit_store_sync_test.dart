import 'package:flutter_test/flutter_test.dart';
import 'package:selsela/core/utils/day_key.dart';
import 'package:selsela/data/models/habit.dart';
import 'package:selsela/data/repositories/habit_repository.dart';
import 'package:selsela/data/services/api_client.dart';
import 'package:selsela/state/habit_store.dart';

class _FakeRepository extends HabitRepository {
  _FakeRepository(this.initial);

  final List<Habit> initial;
  List<Habit> saved = <Habit>[];

  @override
  Future<List<Habit>> loadAll() async => List<Habit>.of(initial);

  @override
  Future<bool> exists() async => true;

  @override
  Future<void> saveAll(List<Habit> habits) async {
    saved = List<Habit>.of(habits);
  }
}

class _FakeApiClient extends ApiClient {
  _FakeApiClient(this.remote);

  final List<Habit> remote;
  Map<String, dynamic>? lastBody;

  @override
  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    String? token,
  }) async {
    lastBody = body;
    return <String, dynamic>{
      'habits': remote.map((Habit h) => h.toJson()).toList(),
    };
  }
}

Habit _habit(String id, String name) => Habit(
      id: id,
      name: name,
      iconIndex: 0,
      colorValue: 4280391411,
      createdAt: DateTime(2026, 12, 1),
      updatedAt: DateTime(2026, 12, 20),
      doneDays: <String>{'2026-12-20'},
    );

void main() {
  final List<Habit> serverSeed = <Habit>[
    _habit('demo-reading', 'قراءة ٣٠ صفحة'),
    _habit('demo-water', 'ماء ٢ لتر'),
    _habit('demo-exercise', 'تمرين ٢٠ دقيقة'),
    _habit('demo-meditation', 'تأمل ١٠ دقايق'),
  ];
  final List<Habit> localSeed = <Habit>[
    _habit('demo-111-62', 'قراءة ٣٠ صفحة'),
    _habit('demo-222-45', 'ماء ٢ لتر'),
    _habit('demo-333-30', 'تمرين ٢٠ دقيقة'),
    _habit('demo-444-21', 'تأمل ١٠ دقايق'),
  ];

  test('المزامنة تشيل المزروع محليًا وتسيب نسخة السيرفر', () async {
    final _FakeApiClient api = _FakeApiClient(serverSeed);
    final HabitStore store = HabitStore(
      _FakeRepository(localSeed),
      apiClient: api,
      tokenProvider: () => 'token',
    );
    await store.load();
    expect(store.habitCount, 4);

    await store.syncNow();

    expect(store.habitCount, 4);
    expect(
      store.habits.map((Habit h) => h.id).toSet(),
      serverSeed.map((Habit h) => h.id).toSet(),
    );
    // المزروع محليًا ما بيتبعتش للسيرفر أصلًا.
    expect((api.lastBody?['habits'] as List).length, 0);
  });

  test('بعد إعادة seed السيرفر التكرار المحلي بيتنضف', () async {
    // حالة الجهاز بعد أول دخول: ٨ عادات مكررة محليًا، والسيرفر
    // بعد إعادة الـseed عنده الـ٤ بتوعه بس.
    final HabitStore store = HabitStore(
      _FakeRepository(<Habit>[...localSeed, ...serverSeed]),
      apiClient: _FakeApiClient(serverSeed),
      tokenProvider: () => 'token',
    );
    await store.load();
    expect(store.habitCount, 8);

    await store.syncNow();

    expect(store.habitCount, 4);
    expect(
      store.habits.map((Habit h) => h.id).toSet(),
      serverSeed.map((Habit h) => h.id).toSet(),
    );
  });

  test('تسجيل عادات حساب العرض بيترفع للسيرفر مش بيتحجب', () async {
    // بعد أول مزامنة العادات اللي على الجهاز هي نسخة السيرفر
    // (demo-reading إلخ). تعليمها النهاردة لازم يتبعت في المزامنة،
    // وإلا المدرب على السيرفر يفضل شايف حالة الـseed القديمة.
    final _FakeApiClient api = _FakeApiClient(serverSeed);
    final HabitStore store = HabitStore(
      _FakeRepository(serverSeed),
      apiClient: api,
      tokenProvider: () => 'token',
    );
    await store.load();
    for (final Habit habit in store.habits) {
      if (!habit.isDoneOn(DayKey.today())) {
        await store.toggleToday(habit);
      }
    }
    await store.syncNow();

    final List<dynamic> sent = api.lastBody?['habits'] as List<dynamic>;
    expect(sent.length, 4);
    for (final dynamic raw in sent) {
      final Map<String, dynamic> habit = raw as Map<String, dynamic>;
      expect(
        habit['doneDays'] as List<dynamic>,
        contains(DayKey.of(DayKey.today())),
      );
    }
  });
}
