import 'package:flutter/material.dart';

/// ألوان مأخوذة من لوجو ERP Plus
class AppColors {
  AppColors._();

  // ألوان اللوجو
  static const navy = Color(0xFF01215D); // نص ERP + أيقونة المستند
  static const royal = Color(0xFF0057E7); // جسم حرف E
  static const blue = Color(0xFF0080F0); // الأعمدة
  static const sky = Color(0xFF00A2FD); // أطراف الحرف الفاتحة
  static const green = Color(0xFF03B843); // سهم النمو

  // ألوان مساعدة
  static const warning = Color(0xFFF59E0B);
  static const danger = Color(0xFFE5484D);

  // خلفيات الوضع الفاتح
  static const lightBg = Color(0xFFF3F7FE);
  static const lightSurface = Colors.white;

  // خلفيات الوضع الداكن (مشتقة من الكحلي)
  static const darkBg = Color(0xFF050F26);
  static const darkSurface = Color(0xFF0B1A3D);
  static const darkField = Color(0xFF12254F);

  /// تدرج اللوجو (من الكحلي إلى السماوي)
  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [navy, royal, sky],
  );

  /// تدرج الأزرار
  static const buttonGradient = LinearGradient(
    begin: AlignmentDirectional.centerStart,
    end: AlignmentDirectional.centerEnd,
    colors: [royal, sky],
  );
}

class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final isDark = b == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.royal,
      brightness: b,
    ).copyWith(
      primary: isDark ? AppColors.sky : AppColors.royal,
      onPrimary: Colors.white,
      secondary: isDark ? AppColors.blue : AppColors.sky,
      tertiary: AppColors.green,
      error: AppColors.danger,
      surface: isDark ? AppColors.darkSurface : AppColors.lightSurface,
      onSurface: isDark ? const Color(0xFFE8EEFB) : AppColors.navy,
      onSurfaceVariant: isDark ? const Color(0xFF93A3C4) : const Color(0xFF5B6B8C),
      surfaceContainerHighest: isDark ? AppColors.darkField : const Color(0xFFE9EFFA),
      outlineVariant: isDark ? const Color(0xFF1E3366) : const Color(0xFFDDE5F3),
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: scheme,
      scaffoldBackgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
    );

    return base.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: scheme.onSurface,
        centerTitle: true,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: isDark ? 0.6 : 0.8)),
        ),
      ),
      drawerTheme: DrawerThemeData(backgroundColor: scheme.surface),
      dialogTheme: DialogThemeData(backgroundColor: scheme.surface),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.royal,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(54),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
