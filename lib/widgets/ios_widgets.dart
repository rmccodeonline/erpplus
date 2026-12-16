import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../core/localization/app_strings.dart';

/// ألوان iOS 17 الأساسية (فاتح/داكن)
class IosColors {
  IosColors._();
  static Color groupedBg(BuildContext c) =>
      _dark(c) ? const Color(0xFF000000) : const Color(0xFFF2F2F7);
  static Color card(BuildContext c) => _dark(c) ? const Color(0xFF1C1C1E) : Colors.white;
  static Color separator(BuildContext c) =>
      _dark(c) ? const Color(0xFF38383A) : const Color(0xFFC6C6C8);
  static Color label(BuildContext c) => _dark(c) ? Colors.white : Colors.black;
  static Color secondary(BuildContext c) =>
      _dark(c) ? const Color(0x99EBEBF5) : const Color(0x993C3C43);
  static Color tertiary(BuildContext c) =>
      _dark(c) ? const Color(0x4DEBEBF5) : const Color(0x4D3C3C43);
  static const red = Color(0xFFFF3B30);
  static bool _dark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;
}

/// أيقونة بنمط أيقونات تطبيقات iOS: مربع منحني (Squircle) بتدرج لوني،
/// لمعة علوية خفيفة، ظل ناعم، ورمز أبيض بظل.
class IosAppIcon extends StatelessWidget {
  final IconData icon;
  final List<Color> colors;
  final double size;
  final bool shadow;

  const IosAppIcon({
    super.key,
    required this.icon,
    required this.colors,
    this.size = 56,
    this.shadow = true,
  });

  @override
  Widget build(BuildContext context) {
    final shape = ContinuousRectangleBorder(borderRadius: BorderRadius.circular(size * 0.46));
    return Container(
      width: size,
      height: size,
      decoration: ShapeDecoration(
        shape: shape,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ),
        shadows: shadow
            ? [
                BoxShadow(
                  color: colors.last.withValues(alpha: 0.35),
                  blurRadius: size * 0.22,
                  offset: Offset(0, size * 0.1),
                ),
              ]
            : null,
      ),
      child: ClipPath(
        clipper: ShapeBorderClipper(shape: shape),
        child: Stack(
          children: [
            // لمعة علوية
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.center,
                    colors: [Colors.white.withValues(alpha: 0.28), Colors.white.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
            // حد داخلي رفيع
            Positioned.fill(
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  shape: ContinuousRectangleBorder(
                    borderRadius: BorderRadius.circular(size * 0.46),
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.18), width: 0.8),
                  ),
                ),
              ),
            ),
            Center(
              child: Icon(
                icon,
                size: size * 0.54,
                color: Colors.white,
                shadows: [
                  Shadow(
                    color: Colors.black.withValues(alpha: 0.22),
                    blurRadius: size * 0.08,
                    offset: Offset(0, size * 0.03),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// عنوان قسم بنمط iOS (نص صغير رمادي فوق المجموعة)
class IosSectionHeader extends StatelessWidget {
  final String text;
  const IosSectionHeader(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 22, 20, 7),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(fontSize: 13, color: IosColors.secondary(context), letterSpacing: 0.2),
        ),
      );
}

/// مجموعة صفوف بزوايا دائرية (Inset Grouped) مثل تطبيق الإعدادات في iOS
class IosGroup extends StatelessWidget {
  final String? header;
  final String? footer;
  final List<Widget> children;

  const IosGroup({super.key, this.header, this.footer, required this.children});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      rows.add(children[i]);
      if (i < children.length - 1) {
        rows.add(Padding(
          padding: const EdgeInsetsDirectional.only(start: 60),
          child: Container(height: 0.5, color: IosColors.separator(context)),
        ));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header != null) IosSectionHeader(header!) else const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ColoredBox(color: IosColors.card(context), child: Column(children: rows)),
          ),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 7, 20, 0),
            child: Text(footer!, style: TextStyle(fontSize: 13, color: IosColors.secondary(context))),
          ),
      ],
    );
  }
}

/// صف في مجموعة iOS: أيقونة ملونة صغيرة + عنوان + قيمة + سهم
class IosRow extends StatefulWidget {
  final IconData? icon;
  final List<Color>? iconColors;
  final String title;
  final String? value;
  final Widget? trailing;
  final bool chevron;
  final bool destructive;
  final bool centered;
  final VoidCallback? onTap;

  const IosRow({
    super.key,
    this.icon,
    this.iconColors,
    required this.title,
    this.value,
    this.trailing,
    this.chevron = false,
    this.destructive = false,
    this.centered = false,
    this.onTap,
  });

  @override
  State<IosRow> createState() => _IosRowState();
}

class _IosRowState extends State<IosRow> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final titleStyle = TextStyle(
      fontSize: 17,
      color: w.destructive ? IosColors.red : IosColors.label(context),
      fontWeight: w.centered ? FontWeight.w500 : FontWeight.w400,
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: w.onTap == null ? null : (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: w.onTap == null ? null : (_) => setState(() => _pressed = false),
      onTap: w.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        color: _pressed ? IosColors.separator(context).withValues(alpha: 0.35) : Colors.transparent,
        constraints: const BoxConstraints(minHeight: 46),
        padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 14, 8),
        child: w.centered
            ? Center(child: Text(w.title, style: titleStyle))
            : Row(
                children: [
                  if (w.icon != null) ...[
                    IosAppIcon(
                      icon: w.icon!,
                      colors: w.iconColors ?? const [Color(0xFF8E8E93), Color(0xFF636366)],
                      size: 30,
                      shadow: false,
                    ),
                    const SizedBox(width: 14),
                  ],
                  Expanded(child: Text(w.title, style: titleStyle)),
                  if (w.value != null)
                    Flexible(
                      child: Text(
                        w.value!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: TextStyle(fontSize: 17, color: IosColors.secondary(context)),
                      ),
                    ),
                  if (w.trailing != null) w.trailing!,
                  if (w.chevron) ...[
                    const SizedBox(width: 6),
                    Icon(
                      Directionality.of(context) == TextDirection.rtl
                          ? CupertinoIcons.chevron_left
                          : CupertinoIcons.chevron_right,
                      size: 17,
                      color: IosColors.tertiary(context),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

/// شريط تبويب سفلي زجاجي بنمط iOS 17
class IosTabBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  final List<(IconData, IconData, String)> items; // (أيقونة، أيقونة مفعلة، عنوان)

  const IosTabBar({super.key, required this.index, required this.onTap, required this.items});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final active = Theme.of(context).colorScheme.primary;
    final inactive = dark ? const Color(0xFF8E8E93) : const Color(0xFF999999);
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          decoration: BoxDecoration(
            color: (dark ? const Color(0xFF161618) : const Color(0xFFF9F9F9)).withValues(alpha: 0.82),
            border: Border(top: BorderSide(color: IosColors.separator(context).withValues(alpha: 0.6), width: 0.5)),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 52,
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onTap(i),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(i == index ? items[i].$2 : items[i].$1,
                                size: 26, color: i == index ? active : inactive),
                            const SizedBox(height: 2),
                            Text(
                              items[i].$3,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                                color: i == index ? active : inactive,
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

/// نافذة تأكيد تسجيل الخروج بتصميم iOS 17 (زجاجية مع زر أحمر)
Future<bool> showIosLogoutDialog(BuildContext context) async {
  final s = AppStrings.of(context);
  final ok = await showCupertinoDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => CupertinoTheme(
      data: CupertinoThemeData(brightness: Theme.of(context).brightness),
      child: CupertinoAlertDialog(
        title: Text(s.t('logout_title')),
        content: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(s.t('logout_message')),
        ),
        actions: [
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.t('cancel')),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.t('logout')),
          ),
        ],
      ),
    ),
  );
  return ok ?? false;
}
