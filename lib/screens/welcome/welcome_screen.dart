import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/blob_background.dart';
import '../../widgets/common_widgets.dart';

/// الواجهة الترحيبية: 3 شرائح تعريفية + أزرار الدخول وإنشاء الحساب
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _page = PageController();
  int _index = 0;

  static const _slides = [
    (Icons.dashboard_customize_rounded, AppColors.royal, 'welcome_1_title', 'welcome_1_body'),
    (Icons.insights_rounded, AppColors.green, 'welcome_2_title', 'welcome_2_body'),
    (Icons.verified_user_rounded, AppColors.sky, 'welcome_3_title', 'welcome_3_body'),
  ];

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: BlobBackground(
        layout: BlobLayout.register,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 8, 0),
                child: Row(
                  children: [
                    const LogoMark(size: 34),
                    const SizedBox(width: 8),
                    const BrandWordmark(fontSize: 20),
                    const Spacer(),
                    const LanguageButton(),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _page,
                  itemCount: _slides.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (_, i) {
                    final (icon, color, title, body) = _slides[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 170,
                            height: 170,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: (isDark ? AppColors.darkSurface : Colors.white).withValues(alpha: 0.75),
                              boxShadow: [
                                BoxShadow(
                                  color: color.withValues(alpha: 0.3),
                                  blurRadius: 40,
                                  offset: const Offset(0, 16),
                                ),
                              ],
                            ),
                            child: Icon(icon, size: 80, color: color),
                          ),
                          const SizedBox(height: 44),
                          Text(
                            s.t(title),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: scheme.onSurface, fontSize: 28, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            s.t(body),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 16, height: 1.6),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_slides.length, (i) {
                  final active = i == _index;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: active ? 26 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      gradient: active ? AppColors.buttonGradient : null,
                      color: active ? null : scheme.outlineVariant,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 36),
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 0, 32, 28),
                child: Column(
                  children: [
                    GradientPillButton(
                      text: s.t('login'),
                      width: double.infinity,
                      onPressed: () => Navigator.pushNamed(context, AppRoutes.login),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: scheme.primary,
                          side: BorderSide(color: scheme.primary, width: 1.5),
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        onPressed: () => Navigator.pushNamed(context, AppRoutes.register),
                        child: Text(s.t('register')),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
