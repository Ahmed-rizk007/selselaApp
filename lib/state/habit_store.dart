import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/utils/day_key.dart';
import '../data/demo_habits.dart';
import '../data/models/habit.dart';
import '../data/models/habit_view.dart';
import '../data/repositories/habit_repository.dart';
import '../data/services/api_client.dart';

/// حالة المزامنة مع الباك إند (بتظهر في الإعدادات).
enum SyncState { idle, syncing, ok, error }

/// الحالة المركزية لكل العادات.
///
/// الواجهة بتقرأ من هنا وبس، فأي تغيير (إضافة/تعديل/تسجيل يوم) بيمر من
/// مكان واحد. التطبيق أوفلاين-أولًا: كل تعديل بيتحفظ على الجهاز فورًا،
/// وبعدين المزامنة مع السيرفر بتحصل في الخلفية من غير ما تعلّق
/// المستخدم، وفشلها عمره ما بيضيّع بيانات محلية.
///
/// الحذف ناعم: العادة بتتعلّم `deleted` وبتفضل في البيانات (tombstone)
/// عشان الحذف يوصل للسيرفر، لكن [habits] بترجّع الظاهر بس.
class HabitStore extends ChangeNotifier {
  HabitStore(this._repository, {ApiClient? apiClient, this._tokenProvider})
    : _api = apiClient ?? ApiClient();

  final HabitRepository _repository;
  final ApiClient _api;
  final String? Function()? _tokenProvider;

  /// كل العادات بما فيها المحذوفة ناعمًا.
  final List<Habit> _habits = <Habit>[];

  bool _isLoading = true;
  String? _error;
  SyncState _syncState = SyncState.idle;
  bool _syncPending = false;

  /// العادات الظاهرة للمستخدم (من غير المحذوفة).
  List<Habit> get habits =>
      List<Habit>.unmodifiable(_habits.where((Habit h) => !h.deleted));
  bool get isLoading => _isLoading;
  bool get isEmpty => habits.isEmpty;
  int get habitCount => habits.length;
  String? get error => _error;
  SyncState get syncState => _syncState;

  String get syncLabel => switch (_syncState) {
    SyncState.idle => 'لسه ما اتزامنتش',
    SyncState.syncing => 'جاري المزامنة…',
    SyncState.ok => 'متزامنة مع حسابك',
    SyncState.error => 'المزامنة واقفة — شغّال أوفلاين',
  };

  /// عدد العادات اللي اتسجّلت النهاردة.
  int get doneTodayCount {
    final DateTime today = DayKey.today();
    return habits.where((Habit h) => h.isDoneOn(today)).length;
  }

  /// عادات مش محتاجة تسجيل النهاردة: متسجلة أو محققة هدف أسبوعها.
  int get satisfiedTodayCount =>
      habits.where((Habit h) => h.satisfiedToday).length;

  /// نسبة إنجاز النهاردة من 0 لـ 1 (الهدف المرن المحقق بيتحسب).
  double get todayProgress =>
      habits.isEmpty ? 0 : satisfiedTodayCount / habits.length;

  /// إجمالي عدد التسجيلات في كل العادات.
  int get totalCheckIns =>
      habits.fold(0, (int sum, Habit h) => sum + h.doneDays.length);

  /// أطول سلسلة موجودة حالياً بين كل العادات.
  int get bestStreak {
    final List<Habit> visible = habits;
    if (visible.isEmpty) return 0;
    return visible.map((Habit h) => h.bestStreak).reduce(math.max);
  }

  /// أعلى سلسلة "حالية" بين كل العادات.
  int get topCurrentStreak {
    final List<Habit> visible = habits;
    if (visible.isEmpty) return 0;
    return visible.map((Habit h) => h.currentStreak).reduce(math.max);
  }

  Habit? byId(String id) {
    for (final Habit habit in _habits) {
      if (habit.id == id && !habit.deleted) return habit;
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
      if (_habits.isEmpty && !hasSavedFile && kDebugMode) {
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

  /// مسح البيانات المحلية نهائيًا عند الخروج أو تبديل الحساب،
  /// عشان عادات حساب ما تظهرش ولا تتزامن مع حساب تاني على نفس الجهاز.
  /// الملف بيتحفظ فاضي (مش بيتمسح) عشان البيانات التجريبية ما ترجعش.
  Future<void> clearLocalData() async {
    _habits.clear();
    _syncState = SyncState.idle;
    notifyListeners();
    await _persist();
  }

  Future<void> addHabit(Habit habit) async {
    _habits.add(habit.copyWith(updatedAt: DateTime.now(), deleted: false));
    notifyListeners();
    await _persist();
    _scheduleSync();
  }

  Future<void> updateHabit(Habit habit) async {
    final int index = _habits.indexWhere((Habit h) => h.id == habit.id);
    if (index == -1) return;
    _habits[index] = habit.copyWith(updatedAt: DateTime.now(), deleted: false);
    notifyListeners();
    await _persist();
    _scheduleSync();
  }

  /// تسجيل/إلغاء تسجيل النهاردة.
  Future<void> toggleToday(Habit habit) =>
      updateHabit(habit.toggleDay(DayKey.today()));

  /// حذف ناعم: بتختفي من الواجهة ويفضل أثرها للمزامنة والتراجع.
  Future<void> deleteHabit(String id) async {
    final int index = _habits.indexWhere((Habit h) => h.id == id);
    if (index == -1) return;
    _habits[index] = _habits[index].copyWith(
      updatedAt: DateTime.now(),
      deleted: true,
    );
    notifyListeners();
    await _persist();
    _scheduleSync();
  }

  /// رجوع عادة اتحذفت بالغلط (بيستخدمها زرار "تراجع").
  Future<void> restoreHabit(Habit habit) async {
    if (byId(habit.id) != null) return;
    final Habit revived = habit.copyWith(
      updatedAt: DateTime.now(),
      deleted: false,
    );
    final int index = _habits.indexWhere((Habit h) => h.id == habit.id);
    if (index == -1) {
      _habits.add(revived);
    } else {
      _habits[index] = revived;
    }
    _habits.sort((Habit a, Habit b) => a.createdAt.compareTo(b.createdAt));
    notifyListeners();
    await _persist();
    _scheduleSync();
  }

  /// مسح كل البيانات (بتُستخدم من الإعدادات) — حذف ناعم للكل
  /// عشان المسح يتزامن مع الحساب كمان.
  Future<void> clearAll() async {
    final DateTime now = DateTime.now();
    for (var i = 0; i < _habits.length; i++) {
      if (!_habits[i].deleted) {
        _habits[i] = _habits[i].copyWith(updatedAt: now, deleted: true);
      }
    }
    notifyListeners();
    await _persist();
    _scheduleSync();
  }

  /// استعادة البيانات التجريبية.
  Future<void> restoreDemoData() async {
    final DateTime now = DateTime.now();
    final List<Habit> demo = buildDemoHabits();
    final Set<String> demoIds = demo.map((Habit h) => h.id).toSet();
    // العادات الحالية بتتحذف ناعمًا، والتجريبية بترجع حية من جديد.
    _habits.removeWhere((Habit h) => demoIds.contains(h.id));
    for (var i = 0; i < _habits.length; i++) {
      if (!_habits[i].deleted) {
        _habits[i] = _habits[i].copyWith(updatedAt: now, deleted: true);
      }
    }
    _habits.addAll(
      demo.map((Habit h) => h.copyWith(updatedAt: now, deleted: false)),
    );
    notifyListeners();
    await _persist();
    _scheduleSync();
  }

  void _scheduleSync() {
    unawaited(syncNow());
  }

  /// مزامنة مع السيرفر: بنبعت كل العادات (بما فيها المحذوفة)
  /// والسيرفر بيرجّع النسخة المدموجة. الدمج عندنا بالأحدث
  /// `updatedAt`، وأي عادة محلية مش في الرد بتفضل زي ما هي —
  /// فشل المزامنة عمره ما يمسح بيانات من الجهاز.
  Future<void> syncNow() async {
    final String? token = _tokenProvider?.call();
    if (token == null || token.isEmpty) return;
    if (_syncState == SyncState.syncing) {
      _syncPending = true;
      return;
    }
    _syncState = SyncState.syncing;
    notifyListeners();
    try {
      // العادات التجريبية المزروعة محليًا أول تشغيل ما بتتزامنش:
      // معرفاتها على شكل demo-<رقم>-<عمر>، ولو اتبعتت هتظهر مكررة
      // جنب عادات الحساب. خلي بالك إن عادات حساب العرض على السيرفر
      // بادئة بـdemo- هي كمان (demo-reading مثلًا) بس دي عادات حقيقية
      // على الحساب ولازم تسجيلاتها تترفع، فالاستبعاد بالنمط الرقمي بس.
      final List<Habit> toSync = _habits
          .where((Habit h) => !_isLocalDemoSeed(h.id))
          .toList();
      final Map<String, dynamic> data = await _api.post(
        '/sync',
        token: token,
        body: <String, dynamic>{
          'habits': toSync.map((Habit h) => h.toJson()).toList(),
        },
      );
      final Object? raw = data['habits'];
      if (raw is List) {
        final Set<String> remoteNames = <String>{};
        final Set<String> remoteIds = <String>{};
        for (final Object? item in raw) {
          if (item is! Map) continue;
          final Habit remote;
          try {
            remote = Habit.fromJson(item.cast<String, dynamic>());
          } catch (_) {
            continue;
          }
          remoteNames.add(remote.name);
          remoteIds.add(remote.id);
          final int index = _habits.indexWhere((Habit h) => h.id == remote.id);
          if (index == -1) {
            _habits.add(remote);
          } else if (!remote.updatedAt.isBefore(_habits[index].updatedAt)) {
            _habits[index] = remote;
          }
        }
        // الحساب عنده نسخته من العادات دي، فالمزروعة محليًا بتتشال
        // عشان ما تظهرش مكررة في الشاشة. شرط الـid مهم: عادات
        // الحساب التجريبي على السيرفر هي كمان بادئة بـdemo-
        // (demo-reading مثلًا)، فمن غيره هنمسح نسخة السيرفر نفسها
        // ونفضّي الشاشة. اللي يتشال هو المحلي اللي مش موجود
        // على السيرفر واسمه مكرر عنده بس.
        if (remoteNames.isNotEmpty) {
          _habits.removeWhere(
            (Habit h) =>
                _isLocalDemoSeed(h.id) &&
                !remoteIds.contains(h.id) &&
                remoteNames.contains(h.name),
          );
        }
        _habits.sort((Habit a, Habit b) => a.createdAt.compareTo(b.createdAt));
        await _persist();
      }
      _syncState = SyncState.ok;
    } catch (_) {
      _syncState = SyncState.error;
    }
    notifyListeners();
    if (_syncPending) {
      _syncPending = false;
      unawaited(syncNow());
    }
  }

  /// معرف عادة مزروعة محليًا أول تشغيل: `demo-<hash>-<ageDays>`.
  /// عادات السيرفر التجريبية معرفاتها كلمات (demo-reading) ومش دي.
  static bool _isLocalDemoSeed(String id) =>
      RegExp(r'^demo-\d+-\d+$').hasMatch(id);

  Future<void> _persist() async {
    try {
      await _repository.saveAll(_habits);
      _error = null;
    } catch (_) {
      _error = 'تعذّر حفظ البيانات على الجهاز.';
    }
  }
}
