import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/localization/app_strings.dart';
import '../../core/network/api_exception.dart';
import '../../core/security/validators.dart';
import '../../core/theme/app_theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/blob_background.dart';
import '../../widgets/common_widgets.dart';
import 'auth_layout.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _company = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  bool _agree = false;
  int _strength = 0;
  String? _emailError;

  @override
  void dispose() {
    for (final c in [_name, _company, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _emailError = null);
    if (!_form.currentState!.validate()) return;
    final s = AppStrings.of(context);
    if (!_agree) {
      showSnack(context, s.t('must_agree'), error: true);
      return;
    }
    setState(() => _loading = true);
    try {
      await AuthService.instance.signUp(
        fullName: _name.text,
        companyName: _company.text,
        email: _email.text,
        password: _password.text,
      );
      if (!mounted) return;
      showSnack(context, s.t('account_created'), success: true);
      Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.dashboard, (_) => false);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'EMAIL_EXISTS') setState(() => _emailError = s.apiError(e));
      showSnack(context, s.apiError(e), error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Color _strengthColor() => switch (_strength) {
        0 || 1 => AppColors.danger,
        2 => AppColors.warning,
        3 => AppColors.sky,
        _ => AppColors.green,
      };

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final scheme = Theme.of(context).colorScheme;
    return AuthLayout(
      title: s.t('create_account_title'),
      layout: BlobLayout.register,
      form: AutofillGroup(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PillTextField(
                controller: _name,
                hint: s.t('full_name'),
                icon: Icons.person_outline_rounded,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                validator: (v) => Validators.name(v, s),
              ),
              const SizedBox(height: 12),
              PillTextField(
                controller: _company,
                hint: s.t('company_name'),
                icon: Icons.apartment_rounded,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.organizationName],
                validator: (v) => Validators.company(v, s),
              ),
              const SizedBox(height: 12),
              PillTextField(
                controller: _email,
                hint: s.t('email'),
                icon: Icons.alternate_email_rounded,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                serverError: _emailError,
                validator: (v) => Validators.email(v, s),
                onChanged: (_) {
                  if (_emailError != null) setState(() => _emailError = null);
                },
              ),
              const SizedBox(height: 12),
              PillTextField(
                controller: _password,
                hint: s.t('password'),
                icon: Icons.lock_outline_rounded,
                isPassword: true,
                autofillHints: const [AutofillHints.newPassword],
                validator: (v) => Validators.password(v, s),
                onChanged: (v) => setState(() => _strength = Validators.passwordStrength(v)),
              ),
              if (_password.text.isNotEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (_strength + 1) / 5,
                            minHeight: 4,
                            color: _strengthColor(),
                            backgroundColor: scheme.outlineVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(s.t('strength_$_strength'), style: TextStyle(fontSize: 12, color: _strengthColor())),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              PillTextField(
                controller: _confirm,
                hint: s.t('confirm_password'),
                icon: Icons.lock_reset_rounded,
                isPassword: true,
                textInputAction: TextInputAction.done,
                validator: (v) => Validators.confirmPassword(v, _password.text, s),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 6),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _agree = !_agree),
                child: Row(
                  children: [
                    Checkbox(
                      value: _agree,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                      onChanged: (v) => setState(() => _agree = v ?? false),
                    ),
                    Expanded(
                      child: Text(
                        s.t('agree_terms'),
                        style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Center(
                child: GradientPillButton(text: s.t('sign_up'), loading: _loading, onPressed: _submit),
              ),
            ],
          ),
        ),
      ),
      footer: AuthFooterLink(
        text: s.t('have_account'),
        action: s.t('login'),
        onTap: () => Navigator.pushReplacementNamed(context, AppRoutes.login),
      ),
    );
  }
}
