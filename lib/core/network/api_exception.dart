/// خطأ موحد لكل طلبات الشبكة.
///
/// [code] رمز داخلي يُترجم في الواجهة عبر AppStrings.apiError()
/// [serverMessage] نص الرسالة كما أرسله السيرفر ({ "message": "…" })
class ApiException implements Exception {
  final int? statusCode;
  final String code;
  final String? serverMessage;

  const ApiException(this.code, {this.statusCode, this.serverMessage});

  static const ApiException network = ApiException('NETWORK_ERROR');
  static const ApiException timeout = ApiException('TIMEOUT');

  /// تحويل رمز الحالة HTTP إلى رمز داخلي
  factory ApiException.fromResponse(
    int status,
    String? message, {
    required bool isAuthRequest,
  }) {
    final code = switch (status) {
      400 || 422 => 'VALIDATION_ERROR',
      // 401 في طلب الدخول = بيانات خاطئة، وفي غيره = انتهت الجلسة
      401 => isAuthRequest ? 'INVALID_CREDENTIALS' : 'UNAUTHORIZED',
      403 => 'FORBIDDEN',
      404 => 'NOT_FOUND',
      409 => 'EMAIL_EXISTS',
      429 => 'TOO_MANY_REQUESTS',
      _ => 'SERVER_ERROR',
    };
    return ApiException(code, statusCode: status, serverMessage: message);
  }

  @override
  String toString() => 'ApiException($statusCode, $code, $serverMessage)';
}
