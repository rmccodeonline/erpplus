import 'dart:convert';

import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../core/network/api_exception.dart';
import '../core/security/secure_storage.dart';
import '../models/user.dart';

/// المصادقة مع سيرفر erpplus.online:
/// signup / signin => token (صالح 7 أيام) يُحفظ مشفراً
/// me              => استعادة الجلسة عند فتح التطبيق
/// logout          => حذف التوكن محلياً (+ إشعار السيرفر اختيارياً)
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  final _api = ApiClient.instance;
  final _storage = SecureStorage.instance;

  User? currentUser;
  Subscription? subscription;

  Future<User> signIn({required String email, required String password}) async {
    final data = await _api.post(
      ApiEndpoints.signin,
      body: {'email': email.trim().toLowerCase(), 'password': password},
      auth: false,
    );
    return _saveSession(data);
  }

  Future<User> signUp({
    required String fullName,
    required String companyName,
    required String email,
    required String password,
    String planType = 'starter',
  }) async {
    final data = await _api.post(
      ApiEndpoints.signup,
      body: {
        'full_name': fullName.trim(),
        'company_name': companyName.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
        'plan_type': planType,
      },
      auth: false,
    );
    return _saveSession(data);
  }

  /// يُستدعى عند فتح التطبيق. يعيد المستخدم إذا كانت الجلسة صالحة.
  Future<User?> restoreSession() async {
    if (!await _storage.hasSession()) return null;
    try {
      final data = await _api.get(ApiEndpoints.me, silent: true);
      _setFromJson(data);
      await _cache();
      return currentUser;
    } on ApiException catch (e) {
      // بدون إنترنت: نسمح بالدخول ببيانات آخر جلسة محفوظة (التوكن ما زال صالحاً محلياً)
      if (e.code == 'NETWORK_ERROR' || e.code == 'TIMEOUT') return _loadCached();
      return null; // 401 => تم حذف التوكن في ApiClient
    } catch (_) {
      return null; // رد غير متوقع من السيرفر
    }
  }

  /// التوكن stateless، لذا الخروج يتم بحذفه محلياً (حسب توثيق السيرفر
  /// استدعاء /api/auth/logout غير مطلوب للجوال).
  Future<void> logout() async {
    currentUser = null;
    subscription = null;
    await _storage.clearSession();
  }

  Future<User> _saveSession(Map<String, dynamic> data) async {
    final token = data['token'];
    if (token is! String || token.isEmpty) throw const ApiException('SERVER_ERROR');
    await _storage.saveToken(
      token,
      expiresInSeconds: (data['expiresInSeconds'] as num?)?.toInt(),
    );
    _setFromJson(data);
    await _cache();
    return currentUser!;
  }

  void _setFromJson(Map<String, dynamic> data) {
    currentUser = User.fromJson(data['user'] as Map<String, dynamic>);
    subscription = Subscription.fromJson(data['subscription'] as Map<String, dynamic>?);
  }

  Future<void> _cache() => _storage.saveUserJson(jsonEncode({
        'user': currentUser!.toJson(),
        'subscription': subscription?.toJson(),
      }));

  Future<User?> _loadCached() async {
    final raw = await _storage.readUserJson();
    if (raw == null) return null;
    try {
      _setFromJson(jsonDecode(raw) as Map<String, dynamic>);
      return currentUser;
    } catch (_) {
      return null;
    }
  }
}
