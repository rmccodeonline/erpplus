import 'package:flutter/material.dart';

import '../../widgets/blob_background.dart';
import '../../widgets/common_widgets.dart';

/// التصميم المشترك لشاشتي الدخول وإنشاء الحساب:
/// خلفية بأشكال انسيابية + عنوان كبير + حقول دائرية + رابط في الأسفل
class AuthLayout extends StatelessWidget {
  final String title;
  final BlobLayout layout;
  final Widget form;
  final Widget footer;

  const AuthLayout({
    super.key,
    required this.title,
    required this.layout,
    required this.form,
    required this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final canPop = Navigator.canPop(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BlobBackground(
        layout: layout,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 8),
                          // الشريط العلوي: رجوع + اللغة
                          Row(
                            children: [
                              if (canPop)
                                IconButton(
                                  padding: EdgeInsets.zero,
                                  alignment: AlignmentDirectional.centerStart,
                                  icon: Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: scheme.onSurface),
                                  onPressed: () => Navigator.maybePop(context),
                                ),
                              const Spacer(),
                              const LanguageButton(),
                            ],
                          ),
                          SizedBox(height: constraints.maxHeight * 0.06),
                          const Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: LogoMark(size: 46),
                          ),
                          const SizedBox(height: 14),
                          // العنوان الكبير
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 36,
                              height: 1.15,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurface,
                              letterSpacing: -0.3,
                            ),
                          ),
                          SizedBox(height: constraints.maxHeight * 0.07),
                          form,
                          const Spacer(),
                          const SizedBox(height: 24),
                          footer,
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// سطر "ليس لديك حساب؟ إنشاء حساب" في أسفل الشاشة
class AuthFooterLink extends StatelessWidget {
  final String text;
  final String action;
  final VoidCallback onTap;

  const AuthFooterLink({super.key, required this.text, required this.action, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(text, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 14)),
        TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
          child: Text(action),
        ),
      ],
    );
  }
}
