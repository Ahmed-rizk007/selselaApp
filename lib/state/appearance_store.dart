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
    await _storage.write(<String, String>{'theme': mode.name});
  }

  static ThemeMode _fromName(String name) => ThemeMode.values.firstWhere(
        (ThemeMode value) => value.name == name,
        orElse: () => ThemeMode.system,
      );
}
