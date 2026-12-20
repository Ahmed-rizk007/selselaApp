/// إعدادات الاتصال بالباك إند.
///
/// القيمة الافتراضية `10.0.2.2` هي عنوان اللاب من جوه محاكي أندرويد.
/// على موبايل حقيقي على نفس شبكة الواي فاي، مرّر عنوان اللاب وقت
/// التشغيل:
///
/// ```
/// flutter run --dart-define=API_BASE_URL=http://192.168.1.10:3000
/// ```
const String apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:3000',
);
