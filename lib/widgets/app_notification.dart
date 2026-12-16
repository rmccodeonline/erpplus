import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/localization/locale_controller.dart';
import '../core/theme/app_theme.dart';

enum NotifType { success, error, warning, info }

/// إشعارات داخل التطبيق بنمط iOS:
/// بطاقة زجاجية (Blur) تنبثق من أعلى الشاشة، تختفي تلقائياً،
/// ويمكن سحبها للأعلى أو الضغط عليها لإغلاقها.
///
/// الاستخدام من أي مكان:
///   AppNotification.show(message: 'تم الحفظ', type: NotifType.success);
class AppNotification {
  AppNotification._();

  /// يُضبط من app.dart ليعمل الإشعار فوق كل الشاشات
  static GlobalKey<NavigatorState>? navigatorKey;

  static OverlayEntry? _current;
  static GlobalKey<_GlassBannerState>? _currentKey;

  static void show({
    required String message,
    String? title,
    NotifType type = NotifType.info,
    Duration duration = const Duration(milliseconds: 3800),
    VoidCallback? onTap,
    BuildContext? context,
  }) {
    final overlay = navigatorKey?.currentState?.overlay ??
        (context != null ? Overlay.maybeOf(context, rootOverlay: true) : null);
    if (overlay == null) return;

    // إشعار واحد في كل مرة: الجديد يستبدل القديم
    _removeNow();

    HapticFeedback.lightImpact();

    final key = GlobalKey<_GlassBannerState>();
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _GlassBanner(
        key: key,
        title: title,
        message: message,
        type: type,
        duration: duration,
        onTap: onTap,
        onDismissed: () {
          if (_current == entry) {
            _current = null;
            _currentKey = null;
          }
          if (entry.mounted) entry.remove();
        },
      ),
    );
    _current = entry;
    _currentKey = key;
    overlay.insert(entry);
  }

  /// إغلاق الإشعار الحالي بحركة
  static void dismiss() => _currentKey?.currentState?._dismiss();

  static void _removeNow() {
    final e = _current;
    _current = null;
    _currentKey = null;
    if (e != null && e.mounted) e.remove();
  }
}

class _GlassBanner extends StatefulWidget {
  final String? title;
  final String message;
  final NotifType type;
  final Duration duration;
  final VoidCallback? onTap;
  final VoidCallback onDismissed;

  const _GlassBanner({
    super.key,
    required this.title,
    required this.message,
    required this.type,
    required this.duration,
    required this.onTap,
    required this.onDismissed,
  });

  @override
  State<_GlassBanner> createState() => _GlassBannerState();
}

class _GlassBannerState extends State<_GlassBanner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    reverseDuration: const Duration(milliseconds: 280),
  );
  Timer? _timer;
  double _drag = 0; // إزاحة السحب للأعلى
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _c.forward();
    _timer = Timer(widget.duration, _dismiss);
  }

  Future<void> _dismiss() async {
    if (_closing || !mounted) return;
    _closing = true;
    _timer?.cancel();
    await _c.reverse();
    if (mounted) widget.onDismissed();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  (IconData, Color) get _style => switch (widget.type) {
        NotifType.success => (Icons.check_circle_rounded, AppColors.green),
        NotifType.error => (Icons.error_rounded, AppColors.danger),
        NotifType.warning => (Icons.warning_rounded, AppColors.warning),
        NotifType.info => (Icons.info_rounded, AppColors.sky),
      };

  @override
  Widget build(BuildContext context) {
    final isDark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final isAr = LocaleController.instance.value.languageCode == 'ar';
    final top = MediaQuery.paddingOf(context).top;
    final (icon, color) = _style;

    final textColor = isDark ? Colors.white : const Color(0xFF111827);
    final subColor = isDark ? Colors.white.withValues(alpha: 0.7) : const Color(0xFF4B5563);

    // حركة انزلاق نابضة من الأعلى مثل iOS
    final slide = CurvedAnimation(parent: _c, curve: Curves.easeOutBack, reverseCurve: Curves.easeInCubic);

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: AnimatedBuilder(
        animation: slide,
        builder: (context, child) {
          final dy = (1 - slide.value) * -(top + 120) + _drag;
          return Transform.translate(
            offset: Offset(0, dy),
            child: Opacity(opacity: _c.value.clamp(0.0, 1.0), child: child),
          );
        },
        child: Directionality(
          textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
          child: Padding(
            padding: EdgeInsets.fromLTRB(10, top + 8, 10, 0),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: GestureDetector(
                  onTap: () {
                    widget.onTap?.call();
                    _dismiss();
                  },
                  onVerticalDragUpdate: (d) {
                    setState(() => _drag = (_drag + d.delta.dy).clamp(-200.0, 12.0));
                  },
                  onVerticalDragEnd: (d) {
                    if (_drag < -30 || (d.primaryVelocity ?? 0) < -300) {
                      _dismiss();
                    } else {
                      setState(() => _drag = 0);
                    }
                  },
                  child: Material(
                    type: MaterialType.transparency,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.14),
                            blurRadius: 30,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(24),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: isDark
                                    ? [
                                        const Color(0xFF2C2C2E).withValues(alpha: 0.78),
                                        const Color(0xFF1C1C1E).withValues(alpha: 0.72),
                                      ]
                                    : [
                                        Colors.white.withValues(alpha: 0.82),
                                        Colors.white.withValues(alpha: 0.68),
                                      ],
                              ),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: isDark ? 0.12 : 0.6),
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                // أيقونة التطبيق مع شارة نوع الإشعار
                                SizedBox(
                                  width: 42,
                                  height: 42,
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      Container(
                                        width: 42,
                                        height: 42,
                                        padding: const EdgeInsets.all(5),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(11),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withValues(alpha: 0.08),
                                              blurRadius: 4,
                                            ),
                                          ],
                                        ),
                                        child: Image.asset('assets/images/logo_mark.png'),
                                      ),
                                      PositionedDirectional(
                                        end: -4,
                                        bottom: -4,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: isDark ? const Color(0xFF2C2C2E) : Colors.white,
                                          ),
                                          padding: const EdgeInsets.all(1.5),
                                          child: Icon(icon, size: 17, color: color),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              widget.title ?? 'ERP Plus',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: textColor,
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            isAr ? 'الآن' : 'now',
                                            style: TextStyle(color: subColor, fontSize: 12),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        widget.message,
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(color: subColor, fontSize: 13.5, height: 1.35),
                                      ),
                                    ],
                                  ),
                                ),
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
          ),
        ),
      ),
    );
  }
}
