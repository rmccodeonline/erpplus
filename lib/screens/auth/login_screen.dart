import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/localization/app_strings.dart';
import '../../core/network/api_exception.dart';
import '../../core/security/validators.dart';
import '../../services/auth_service.dart';
import '../../widgets/blob_background.dart';
import '../../widgets/common_widgets.dart';
import 'auth_layout.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    final s = AppStrings.of(context);
    setState(() => _loading = true);
    try {
      await AuthService.instance.signIn(email: _email.text, password: _password.text);
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.dashboard, (_) => false);
    } on ApiException catch (e) {
      _password.clear(); // لا نبقي كلمة المرور في الذاكرة بعد محاولة فاشلة
      if (mounted) showSnack(context, s.apiError(e), error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return AuthLayout(
      title: s.t('welcome_back_title'),
      layout: BlobLayout.login,
      form: AutofillGroup(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PillTextField(
                controller: _email,
                hint: s.t('email'),
                icon: Icons.alternate_email_rounded,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                validator: (v) => Validators.email(v, s),
              ),
              const SizedBox(height: 14),
              PillTextField(
                controller: _password,
                hint: s.t('password'),
                icon: Icons.lock_outline_rounded,
                isPassword: true,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                validator: (v) => Validators.requiredPassword(v, s),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 28),
              Center(
                child: GradientPillButton(text: s.t('log_in'), loading: _loading, onPressed: _submit),
              ),
              const SizedBox(height: 26),
              Center(
                child: TextButton(
                  onPressed: () => showSnack(context, s.t('forgot_password_info')),
                  child: Text(s.t('forgot_password')),
                ),
              ),
            ],
          ),
        ),
      ),
      footer: AuthFooterLink(
        text: s.t('no_account'),
        action: s.t('register'),
        onTap: () => Navigator.pushReplacementNamed(context, AppRoutes.register),
      ),
    );
  }
}
