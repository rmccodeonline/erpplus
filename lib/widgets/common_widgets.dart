import 'package:flutter/material.dart';

import '../core/localization/app_strings.dart';
import '../core/localization/locale_controller.dart';
import '../core/theme/app_theme.dart';
import 'app_notification.dart';

export 'app_notification.dart' show AppNotification, NotifType;

/// حقل إدخال دائري (Pill) كما في التصميم المرجعي
class PillTextField extends StatefulWidget {
  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final bool isPassword;
  final TextInputType? keyboardType;
  final TextInputAction textInputAction;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;
  final void Function(String)? onSubmitted;
  final String? serverError;
  final Iterable<String>? autofillHints;
  final TextCapitalization textCapitalization;

  const PillTextField({
    super.key,
    required this.controller,
    required this.hint,
    required this.icon,
    this.isPassword = false,
    this.keyboardType,
    this.textInputAction = TextInputAction.next,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.serverError,
    this.autofillHints,
    this.textCapitalization = TextCapitalization.none,
  });

  @override
  State<PillTextField> createState() => _PillTextFieldState();
}

class _PillTextFieldState extends State<PillTextField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(30);
    OutlineInputBorder border(Color c, [double w = 1.2]) =>
        OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: c, width: w));

    return TextFormField(
      controller: widget.controller,
      obscureText: widget.isPassword && _obscure,
      enableSuggestions: !widget.isPassword,
      autocorrect: !widget.isPassword,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      textCapitalization: widget.textCapitalization,
      autofillHints: widget.autofillHints,
      validator: widget.validator,
      onChanged: widget.onChanged,
      onFieldSubmitted: widget.onSubmitted,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      style: TextStyle(color: scheme.onSurface, fontSize: 15),
      cursorColor: scheme.primary,
      decoration: InputDecoration(
        hintText: widget.hint,
        hintStyle: TextStyle(color: scheme.onSurfaceVariant.withValues(alpha: 0.9), fontSize: 14),
        errorText: widget.serverError,
        errorMaxLines: 2,
        errorStyle: const TextStyle(fontSize: 12),
        filled: true,
        fillColor: isDark ? AppColors.darkField.withValues(alpha: 0.85) : Colors.white.withValues(alpha: 0.95),
        isDense: true,
        contentPadding: const EdgeInsetsDirectional.fromSTEB(22, 16, 16, 16),
        prefixIcon: Padding(
          padding: const EdgeInsetsDirectional.only(start: 16, end: 8),
          child: Icon(widget.icon, size: 20, color: scheme.onSurfaceVariant),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 44),
        suffixIcon: widget.isPassword
            ? IconButton(
                icon: Icon(
                  _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              )
            : null,
        border: border(Colors.transparent),
        enabledBorder: border(isDark ? Colors.white.withValues(alpha: 0.04) : Colors.transparent),
        focusedBorder: border(scheme.primary, 1.6),
        errorBorder: border(AppColors.danger.withValues(alpha: 0.8)),
        focusedErrorBorder: border(AppColors.danger, 1.6),
      ),
    );
  }
}

/// زر دائري بتدرج ألوان اللوجو وتوهج خفيف
class GradientPillButton extends StatelessWidget {
  final String text;
  final bool loading;
  final VoidCallback? onPressed;
  final double width;

  const GradientPillButton({
    super.key,
    required this.text,
    this.loading = false,
    this.onPressed,
    this.width = 190,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: width,
      height: 50,
      decoration: ShapeDecoration(
        shape: const StadiumBorder(),
        gradient: AppColors.buttonGradient,
        shadows: [
          BoxShadow(
            color: AppColors.royal.withValues(alpha: isDark ? 0.55 : 0.35),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: loading ? null : onPressed,
          child: Center(
            child: loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                  )
                : Text(
                    text,
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                  ),
          ),
        ),
      ),
    );
  }
}

/// زر تبديل اللغة
class LanguageButton extends StatelessWidget {
  final Color? color;
  const LanguageButton({super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final c = color ?? Theme.of(context).colorScheme.onSurface;
    return TextButton.icon(
      onPressed: LocaleController.instance.toggle,
      icon: Icon(Icons.translate_rounded, color: c, size: 18),
      label: Text(s.t('language'), style: TextStyle(color: c, fontWeight: FontWeight.w600)),
    );
  }
}

/// أيقونة اللوجو (حرف E مع الأعمدة)
class LogoMark extends StatelessWidget {
  final double size;
  const LogoMark({super.key, this.size = 48});

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/images/logo_mark.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
      );
}

/// اسم التطبيق بنفس ألوان اللوجو: ERP كحلي (أبيض في الداكن) و Plus أزرق
class BrandWordmark extends StatelessWidget {
  final double fontSize;
  final Color? erpColor;
  const BrandWordmark({super.key, this.fontSize = 30, this.erpColor});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final style = TextStyle(fontSize: fontSize, fontWeight: FontWeight.w900, letterSpacing: -0.5, height: 1);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('ERP', style: style.copyWith(color: erpColor ?? (isDark ? Colors.white : AppColors.navy))),
          ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (r) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.sky, AppColors.royal],
            ).createShader(r),
            child: Text('Plus', style: style.copyWith(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

/// اللوجو الكامل: الأيقونة + الاسم
class BrandLogo extends StatelessWidget {
  final double size;
  const BrandLogo({super.key, this.size = 120});

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LogoMark(size: size),
          SizedBox(height: size * 0.12),
          BrandWordmark(fontSize: size * 0.3),
        ],
      );
}

/// إظهار إشعار زجاجي من الأعلى بنمط iOS (انظر app_notification.dart)
void showSnack(
  BuildContext context,
  String message, {
  bool error = false,
  bool success = false,
  String? title,
}) {
  AppNotification.show(
    context: context,
    message: message,
    title: title,
    type: error ? NotifType.error : (success ? NotifType.success : NotifType.info),
  );
}
