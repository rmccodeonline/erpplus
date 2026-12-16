import '../localization/app_strings.dart';

/// التحقق من المدخلات قبل إرسالها للسيرفر
class Validators {
  Validators._();

  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');
  static final _unsafe = RegExp(r'[<>{}`;\\]');

  static String? email(String? v, AppStrings s) {
    final e = (v ?? '').trim();
    if (e.isEmpty) return s.error('EMAIL_REQUIRED');
    if (e.length > 120 || !_email.hasMatch(e)) return s.error('EMAIL_INVALID');
    return null;
  }

  /// كلمة مرور حساب جديد: 8 أحرف على الأقل (شرط السيرفر) + حروف وأرقام
  static String? password(String? v, AppStrings s) {
    final p = v ?? '';
    if (p.isEmpty) return s.error('PASSWORD_REQUIRED');
    if (p.length < 8) return s.error('PASSWORD_TOO_SHORT');
    if (p.length > 72) return s.error('PASSWORD_TOO_LONG');
    if (!RegExp(r'[A-Za-z؀-ۿ]').hasMatch(p) || !RegExp(r'[0-9]').hasMatch(p)) {
      return s.error('PASSWORD_WEAK');
    }
    return null;
  }

  /// للدخول نتحقق فقط أنها ليست فارغة
  static String? requiredPassword(String? v, AppStrings s) =>
      (v ?? '').isEmpty ? s.error('PASSWORD_REQUIRED') : null;

  static String? confirmPassword(String? v, String original, AppStrings s) {
    if ((v ?? '').isEmpty) return s.error('PASSWORD_REQUIRED');
    if (v != original) return s.error('PASSWORD_MISMATCH');
    return null;
  }

  static String? name(String? v, AppStrings s) {
    final n = (v ?? '').trim();
    if (n.isEmpty) return s.error('NAME_REQUIRED');
    if (n.length < 3 || n.length > 60 || _unsafe.hasMatch(n)) return s.error('NAME_INVALID');
    return null;
  }

  static String? company(String? v, AppStrings s) {
    final c = (v ?? '').trim();
    if (c.isEmpty) return s.error('COMPANY_REQUIRED');
    if (c.length < 2 || c.length > 100 || _unsafe.hasMatch(c)) return s.error('COMPANY_INVALID');
    return null;
  }

  /// قوة كلمة المرور من 0 إلى 4
  static int passwordStrength(String p) {
    var score = 0;
    if (p.length >= 8) score++;
    if (p.length >= 12) score++;
    if (RegExp(r'[A-Z]').hasMatch(p) && RegExp(r'[a-z]').hasMatch(p)) score++;
    if (RegExp(r'[0-9]').hasMatch(p) && RegExp(r'[^A-Za-z0-9]').hasMatch(p)) score++;
    return score;
  }
}
