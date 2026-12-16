import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../security/secure_storage.dart';
import 'api_exception.dart';

/// عميل الشبكة المركزي للتواصل مع سيرفر erpplus.online
///  - يضيف `Authorization: Bearer <token>` تلقائياً للطلبات المحمية
///  - عند رد 401 على طلب محمي: يحذف التوكن ويعيد المستخدم لشاشة الدخول
///  - مهلة زمنية ومعالجة موحدة للأخطاء
class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  final http.Client _http = http.Client();

  /// يُستدعى عند انتهاء الجلسة (401) لإرجاع المستخدم لشاشة الدخول
  void Function()? onSessionExpired;

  /// [silent] = true: عند 401 يُحذف التوكن بدون الانتقال لشاشة الدخول
  /// (يُستخدم عند استعادة الجلسة في شاشة البداية)
  Future<Map<String, dynamic>> get(String path, {bool auth = true, bool silent = false}) =>
      _send('GET', path, auth: auth, silent: silent);

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
  }) =>
      _send('POST', path, body: body, auth: auth);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
    bool silent = false,
  }) async {
    final uri = Uri.parse('${AppConfig.baseUrl}$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    if (auth) {
      final token = await SecureStorage.instance.readToken();
      if (token == null) {
        await _expireSession(notify: !silent);
        throw const ApiException('UNAUTHORIZED', statusCode: 401);
      }
      headers['Authorization'] = 'Bearer $token';
    }

    http.Response res;
    try {
      final req = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) req.body = jsonEncode(body);
      final streamed = await _http.send(req).timeout(AppConfig.requestTimeout);
      res = await http.Response.fromStream(streamed).timeout(AppConfig.requestTimeout);
    } on TimeoutException {
      throw ApiException.timeout;
    } catch (_) {
      throw ApiException.network;
    }

    final data = _decode(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300) return data;

    if (res.statusCode == 401 && auth) await _expireSession(notify: !silent);

    throw ApiException.fromResponse(
      res.statusCode,
      data['message']?.toString(),
      isAuthRequest: !auth,
    );
  }

  Future<void> _expireSession({bool notify = true}) async {
    await SecureStorage.instance.clearSession();
    if (notify) onSessionExpired?.call();
  }

  Map<String, dynamic> _decode(String body) {
    if (body.isEmpty) return {};
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : {'data': decoded};
    } catch (_) {
      return {};
    }
  }
}
