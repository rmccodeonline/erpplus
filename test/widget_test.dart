import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:erpplus/core/localization/app_strings.dart';
import 'package:erpplus/core/network/api_exception.dart';
import 'package:erpplus/core/security/validators.dart';
import 'package:erpplus/core/theme/app_theme.dart';
import 'package:erpplus/screens/welcome/welcome_screen.dart';

void main() {
  const ar = AppStrings('ar');
  const en = AppStrings('en');

  test('email validation', () {
    expect(Validators.email('', en), en.error('EMAIL_REQUIRED'));
    expect(Validators.email('bad', en), en.error('EMAIL_INVALID'));
    expect(Validators.email('a@b.com', en), isNull);
  });

  test('password validation', () {
    expect(Validators.password('123', ar), ar.error('PASSWORD_TOO_SHORT'));
    expect(Validators.password('abcdefgh', ar), ar.error('PASSWORD_WEAK'));
    expect(Validators.password('Passw0rd', ar), isNull);
  });

  test('server status codes map to messages', () {
    expect(ApiException.fromResponse(401, 'x', isAuthRequest: true).code, 'INVALID_CREDENTIALS');
    expect(ApiException.fromResponse(401, 'x', isAuthRequest: false).code, 'UNAUTHORIZED');
    expect(ApiException.fromResponse(409, 'x', isAuthRequest: true).code, 'EMAIL_EXISTS');
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('welcome screen renders ($mode)', (tester) async {
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('en'),
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: mode,
        home: const WelcomeScreen(),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Log in'), findsOneWidget);
      expect(find.text('Sign up'), findsOneWidget);
    });
  }
}
