/// جميع مسارات الـ API على سيرفر erpplus.online في مكان واحد
class ApiEndpoints {
  ApiEndpoints._();

  // المصادقة
  static const String signup = '/api/auth/signup';
  static const String signin = '/api/auth/signin';
  static const String me = '/api/auth/me';
  static const String logout = '/api/auth/logout';
}
