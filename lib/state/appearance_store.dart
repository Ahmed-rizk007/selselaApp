import 'package:material_ui/material_ui.dart';

import '../data/services/json_file_storage.dart';

/// حالة المظهر (فاتح / غامق / حسب النظام) ومحفوظة على الجهاز.
class AppearanceStore extends ChangeNotifier {
  AppearanceStore({JsonFileStorage? storage})
      : _storage = storage ?? JsonFileStorage('settings.json');

  final JsonFileStorage _storage;
  ThemeMode _mode = ThemeMode.system;

  ThemeMode get mode => _mode;

  /// الاسم العربي للوضع الحالي (بيظهر في الإعدادات).
  String get modeLabel => switch (_mode) {
        ThemeMode.system => 'حسب النظام',
        ThemeMode.light => 'فاتح',
        ThemeMode.dark => 'غامق',
      };

  Future<void> load() async {
    final Object? raw = await _storage.read();
    if (raw is Map && raw['theme'] is String) {
      _mode = _fromName(raw['theme'] as String);
      notifyListeners();
    }
  }

  Future<void> setMode(ThemeMode mode) async {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
    // دمج مع باقي الإعدادات (زي التذكير اليومي) بدل مسحها.
    final Object? raw = await _storage.read();
    await _storage.write(<String, dynamic>{
      if (raw is Map)
        for (final MapEntry<dynamic, dynamic> entry in raw.entries)
          entry.key.toString(): entry.value,
      'theme': mode.name,
    });
  }

  static ThemeMode _fromName(String name) => ThemeMode.values.firstWhere(
        (ThemeMode value) => value.name == name,
        orElse: () => ThemeMode.system,
      );
}
