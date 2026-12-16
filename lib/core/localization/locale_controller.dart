import 'package:flutter/material.dart';

import '../security/secure_storage.dart';

/// التحكم في لغة التطبيق وحفظ اختيار المستخدم
class LocaleController extends ValueNotifier<Locale> {
  LocaleController._() : super(const Locale('ar'));
  static final LocaleController instance = LocaleController._();

  static const supported = [Locale('ar'), Locale('en')];

  Future<void> load() async {
    final code = await SecureStorage.instance.readLanguage();
    if (code == 'ar' || code == 'en') value = Locale(code!);
  }

  Future<void> toggle() async {
    value = value.languageCode == 'ar' ? const Locale('en') : const Locale('ar');
    await SecureStorage.instance.saveLanguage(value.languageCode);
  }
}
