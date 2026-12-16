import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// تخزين آمن ومشفر للتوكن والإعدادات (Android Keystore / iOS Keychain).
/// لا تُخزن كلمة المرور أبداً.
class SecureStorage {
  SecureStorage._();
  static final SecureStorage instance = SecureStorage._();

  static const _kToken = 'erpplus_token';
  static const _kExpiresAt = 'erpplus_token_expires_at';
  static const _kUser = 'erpplus_user_json';
  static const _kLang = 'app_lang';

  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  );

  String? _tokenCache;
  DateTime? _expiresCache;

  /// حفظ التوكن مع وقت انتهائه (expiresInSeconds من السيرفر)
  Future<void> saveToken(String token, {int? expiresInSeconds}) async {
    _tokenCache = token;
    await _storage.write(key: _kToken, value: token);
    if (expiresInSeconds != null) {
      _expiresCache = DateTime.now().add(Duration(seconds: expiresInSeconds));
      await _storage.write(key: _kExpiresAt, value: _expiresCache!.toIso8601String());
    }
  }

  /// يعيد التوكن فقط إذا لم تنتهِ صلاحيته محلياً
  Future<String?> readToken() async {
    _tokenCache ??= await _storage.read(key: _kToken);
    if (_tokenCache == null) return null;
    if (_expiresCache == null) {
      final raw = await _storage.read(key: _kExpiresAt);
      _expiresCache = raw == null ? null : DateTime.tryParse(raw);
    }
    if (_expiresCache != null && DateTime.now().isAfter(_expiresCache!)) {
      await clearSession();
      return null;
    }
    return _tokenCache;
  }

  Future<bool> hasSession() async => (await readToken()) != null;

  Future<void> saveUserJson(String json) => _storage.write(key: _kUser, value: json);
  Future<String?> readUserJson() => _storage.read(key: _kUser);

  Future<void> saveLanguage(String code) => _storage.write(key: _kLang, value: code);
  Future<String?> readLanguage() => _storage.read(key: _kLang);

  Future<void> clearSession() async {
    _tokenCache = null;
    _expiresCache = null;
    await _storage.delete(key: _kToken);
    await _storage.delete(key: _kExpiresAt);
    await _storage.delete(key: _kUser);
  }
}
