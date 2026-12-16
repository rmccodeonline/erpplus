/// إعدادات التطبيق العامة.
///
/// عنوان السيرفر الافتراضي هو https://erpplus.online
/// ويمكن تغييره وقت التشغيل بدون تعديل الكود (مثلاً لسيرفر تجريبي):
///   flutter run --dart-define=API_URL=https://staging.erpplus.online
class AppConfig {
  AppConfig._();

  static const String appName = 'ERP Plus';

  static const String baseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://erpplus.online',
  );

  static const Duration requestTimeout = Duration(seconds: 20);
}
