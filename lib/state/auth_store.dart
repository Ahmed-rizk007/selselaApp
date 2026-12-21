import 'package:flutter/foundation.dart';

import '../data/services/api_client.dart';
import '../data/services/json_file_storage.dart';

/// حالة تسجيل الدخول.
///
/// الجلسة (التوكن وبيانات المستخدم) محفوظة على الجهاز في
/// `session.json` عشان التطبيق يفتح على الرئيسية مباشرة من غير
/// ما يطلب الدخول كل مرة. عند بدء التشغيل مش بنتحقق من السيرفر:
/// لو الشبكة واقعة وقت العرض، الجلسة المحلية تفضل شغّالة
/// والمزامنة بس هي اللي هتستنى.
class AuthStore extends ChangeNotifier {
  AuthStore({ApiClient? apiClient, JsonFileStorage? storage})
      : _api = apiClient ?? ApiClient(),
        _storage = storage ?? JsonFileStorage('session.json');

  final ApiClient _api;
  final JsonFileStorage _storage;

  /// بيتنادى بعد دخول ناجح عشان المزامنة تبدأ (بيتربط في `main`).
  void Function(String? previousUserId, String? newUserId)? onAuthenticated;

  /// بيتنادى عند تسجيل الخروج عشان البيانات المحلية تتمسح.
  Future<void> Function()? onLogout;

  String? _token;
  String? _userId;
  String? _userName;
  String? _userEmail;
  bool _busy = false;
  String? _error;

  bool get isLoggedIn => _token != null && _token!.isNotEmpty;
  String? get token => _token;
  String? get userId => _userId;
  String? get userName => _userName;
  String? get userEmail => _userEmail;
  bool get busy => _busy;
  String? get error => _error;

  Future<void> load() async {
    final Object? raw = await _storage.read();
    if (raw is Map) {
      final Map<String, dynamic> data = raw.cast<String, dynamic>();
      final Object? token = data['token'];
      if (token is String && token.isNotEmpty) {
        _token = token;
        _userId = data['id']?.toString();
        _userName = data['name']?.toString();
        _userEmail = data['email']?.toString();
        notifyListeners();
      }
    }
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  Future<bool> login({
    required String email,
    required String password,
  }) {
    return _authenticate(
      '/auth/login',
      <String, dynamic>{'email': email.trim(), 'password': password},
    );
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) {
    return _authenticate(
      '/auth/register',
      <String, dynamic>{
        'name': name.trim(),
        'email': email.trim(),
        'password': password,
      },
    );
  }

  Future<bool> _authenticate(
    String path,
    Map<String, dynamic> body,
  ) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final Map<String, dynamic> data = await _api.post(path, body: body);
      final Object? token = data['token'];
      final Object? user = data['user'];
      if (token is! String || token.isEmpty || user is! Map) {
        throw const ApiException('رد السيرفر ناقص بيانات الدخول.');
      }
      final Map<String, dynamic> userMap = user.cast<String, dynamic>();
      final String? previousUserId = _userId;
      _token = token;
      _userId = userMap['id']?.toString();
      _userName = userMap['name']?.toString();
      _userEmail = userMap['email']?.toString();
      await _storage.write(<String, dynamic>{
        'token': _token,
        'id': _userId,
        'name': _userName,
        'email': _userEmail,
      });
      _busy = false;
      notifyListeners();
      onAuthenticated?.call(previousUserId, _userId);
      return true;
    } on ApiException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'حصلت مشكلة غير متوقعة. جرّب تاني.';
    }
    _busy = false;
    notifyListeners();
    return false;
  }

  /// تسجيل الخروج: بنمسح الجلسة المحلية فورًا (الواجهة ترجع لصفحة
  /// الدخول على طول)، وبنبلّغ السيرفر على قد ما نقدر من غير ما
  /// نعلّق المستخدم لو الشبكة واقعة.
  Future<void> logout() async {
    final String? token = _token;
    _token = null;
    _userId = null;
    _userName = null;
    _userEmail = null;
    _error = null;
    notifyListeners();
    await _storage.clear();
    await onLogout?.call();
    if (token != null && token.isNotEmpty) {
      try {
        await _api.post('/auth/logout', token: token);
      } catch (_) {
        // أفضل جهد فقط — الخروج المحلي حصل خلاص.
      }
    }
  }
}
