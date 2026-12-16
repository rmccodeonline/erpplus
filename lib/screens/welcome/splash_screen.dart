import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app.dart';
import '../../core/theme/app_theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/blob_background.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/frame_animation.dart';
import '../dashboard/dashboard_screen.dart';
import 'welcome_screen.dart';

// أبعاد إطارات الحركة بعد القص (assets/animations/splash*.json)
const double _kFrameW = 569;
const double _kFrameH = 648;

/// شاشة بدء التشغيل:
///  - الخلفية تتبع وضع الجهاز (فاتح/داكن)
///  - اللوجو المتحرك في المنتصف بحجم صغير يحافظ على دقته
///  - في الداكن نسخة بنص "ERP" أبيض (splash_dark.json)
///  - تتحقق من الجلسة عبر /api/auth/me أثناء الحركة
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  final _animationDone = Completer<void>();
  bool? _loggedIn; // null = ما زال التحقق جارياً
  bool _navigated = false;

  // ظهور تدريجي ناعم للمحتوى
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..forward();

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final user = await AuthService.instance.restoreSession();
    _loggedIn = user != null;
    if (mounted) setState(() {});
    // حد أقصى للانتظار في حال لم تُحمّل الحركة لأي سبب
    await _animationDone.future.timeout(const Duration(seconds: 10), onTimeout: () {});
    _go();
  }

  void _skip() {
    if (_loggedIn != null) _go();
  }

  void _go() {
    if (_navigated || !mounted || _loggedIn == null) return;
    _navigated = true;
    final next = _loggedIn! ? const DashboardScreen() : const WelcomeScreen();
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        settings: RouteSettings(name: _loggedIn! ? AppRoutes.dashboard : AppRoutes.welcome),
        transitionDuration: const Duration(milliseconds: 600),
        pageBuilder: (_, _, _) => next,
        transitionsBuilder: (_, anim, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final size = MediaQuery.sizeOf(context);
    final scheme = Theme.of(context).colorScheme;

    // حجم صغير يحافظ على دقة الإطارات (569px): نصف عرض الشاشة وبحد أقصى 220
    final w = (size.width * 0.5).clamp(150.0, 220.0);
    final h = w * _kFrameH / _kFrameW;

    final fade = CurvedAnimation(parent: _intro, curve: Curves.easeOut);
    final scale = Tween(begin: 0.92, end: 1.0).animate(CurvedAnimation(parent: _intro, curve: Curves.easeOutCubic));

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: dark ? const Color(0xFF071536) : const Color(0xFFEAF3FF),
      ),
      child: Scaffold(
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _skip,
          child: BlobBackground(
            child: SafeArea(
              child: Stack(
                children: [
                  // اللوجو المتحرك مع توهج خلفي ناعم
                  Center(
                    child: FadeTransition(
                      opacity: fade,
                      child: ScaleTransition(
                        scale: scale,
                        child: Container(
                          width: w * 1.5,
                          height: w * 1.5,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                (dark ? AppColors.royal : Colors.white).withValues(alpha: dark ? 0.28 : 0.85),
                                (dark ? AppColors.royal : Colors.white).withValues(alpha: 0),
                              ],
                            ),
                          ),
                          child: ClipRect(
                            child: SizedBox(
                              width: w,
                              height: h,
                              child: FrameSequenceAnimation(
                                key: ValueKey(dark),
                                asset: dark
                                    ? 'assets/animations/splash_dark.json'
                                    : 'assets/animations/splash.json',
                                fit: BoxFit.contain,
                                onCompleted: () {
                                  if (!_animationDone.isCompleted) _animationDone.complete();
                                },
                                errorBuilder: (_) => const Center(child: LogoMark(size: 110)),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // مؤشر تحميل + الإصدار في الأسفل
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 28,
                    child: FadeTransition(
                      opacity: fade,
                      child: Column(
                        children: [
                          AnimatedOpacity(
                            opacity: _loggedIn == null ? 1 : 0,
                            duration: const Duration(milliseconds: 300),
                            child: CupertinoActivityIndicator(
                              radius: 10,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'ERP Plus  •  v1.0.0',
                            style: TextStyle(
                              fontSize: 12,
                              letterSpacing: 0.5,
                              color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
