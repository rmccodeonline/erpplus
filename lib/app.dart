import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/localization/locale_controller.dart';
import 'core/network/api_client.dart';
import 'core/theme/app_theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/dashboard/dashboard_screen.dart';
import 'screens/welcome/splash_screen.dart';
import 'screens/welcome/welcome_screen.dart';
import 'widgets/app_notification.dart';

/// أسماء المسارات
class AppRoutes {
  AppRoutes._();
  static const splash = '/';
  static const welcome = '/welcome';
  static const login = '/login';
  static const register = '/register';
  static const dashboard = '/dashboard';
}

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class ErpPlusApp extends StatefulWidget {
  const ErpPlusApp({super.key});

  @override
  State<ErpPlusApp> createState() => _ErpPlusAppState();
}

class _ErpPlusAppState extends State<ErpPlusApp> {
  @override
  void initState() {
    super.initState();
    // الإشعارات الزجاجية تظهر فوق كل الشاشات
    AppNotification.navigatorKey = navigatorKey;

    // عند انتهاء الجلسة نهائياً => العودة لشاشة الدخول مع إشعار
    ApiClient.instance.onSessionExpired = () {
      navigatorKey.currentState?.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
      final ar = LocaleController.instance.value.languageCode == 'ar';
      AppNotification.show(
        message: ar ? 'انتهت الجلسة، يرجى تسجيل الدخول' : 'Session expired, please log in',
        type: NotifType.warning,
      );
    };
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: LocaleController.instance,
      builder: (_, locale, _) => MaterialApp(
        title: 'ERP Plus',
        debugShowCheckedModeBanner: false,
        navigatorKey: navigatorKey,
        locale: locale,
        supportedLocales: LocaleController.supported,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        // الوضع الداكن/الفاتح حسب إعدادات الجهاز
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        initialRoute: AppRoutes.splash,
        routes: {
          AppRoutes.splash: (_) => const SplashScreen(),
          AppRoutes.welcome: (_) => const WelcomeScreen(),
          AppRoutes.login: (_) => const LoginScreen(),
          AppRoutes.register: (_) => const RegisterScreen(),
          AppRoutes.dashboard: (_) => const DashboardScreen(),
        },
      ),
    );
  }
}
