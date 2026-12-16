import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// شكل الخلفية
enum BlobLayout { login, register }

/// خلفية بأشكال انسيابية متحركة ببطء (مستوحاة من تصميم الصور المرفقة)
/// بألوان لوجو ERP Plus، وتتكيف مع الوضع الداكن والفاتح.
class BlobBackground extends StatefulWidget {
  final BlobLayout layout;
  final Widget child;

  const BlobBackground({super.key, this.layout = BlobLayout.login, required this.child});

  @override
  State<BlobBackground> createState() => _BlobBackgroundState();
}

class _BlobBackgroundState extends State<BlobBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 18),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [Color(0xFF071536), AppColors.darkBg, Color(0xFF081A42)]
              : const [Color(0xFFEAF3FF), Color(0xFFF6F9FF), Color(0xFFEDF6FF)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, _) => CustomPaint(
                painter: _BlobPainter(
                  t: reduceMotion ? 0 : _c.value,
                  isDark: isDark,
                  layout: widget.layout,
                  rtl: Directionality.of(context) == TextDirection.rtl,
                ),
              ),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _Blob {
  final Offset center; // نسبة من حجم الشاشة
  final Size radius; // نسبة من عرض الشاشة
  final List<Color> colors;
  final double phase;
  final double wobble;

  const _Blob(this.center, this.radius, this.colors, {this.phase = 0, this.wobble = 0.06});
}

class _BlobPainter extends CustomPainter {
  final double t;
  final bool isDark;
  final BlobLayout layout;
  final bool rtl;

  _BlobPainter({required this.t, required this.isDark, required this.layout, required this.rtl});

  List<_Blob> get _blobs {
    // ألوان اللوجو بشفافية مناسبة لكل وضع
    final a = isDark ? 1.0 : 0.75;
    final royal = AppColors.royal.withValues(alpha: (isDark ? 0.55 : 0.30) * a);
    final sky = AppColors.sky.withValues(alpha: (isDark ? 0.35 : 0.38) * a);
    final green = AppColors.green.withValues(alpha: (isDark ? 0.24 : 0.36) * a);
    final faint = AppColors.sky.withValues(alpha: isDark ? 0.10 : 0.14);
    final navy = (isDark ? const Color(0xFF1B3F8F) : const Color(0xFF9CC8FF))
        .withValues(alpha: isDark ? 0.55 : 0.45);

    if (layout == BlobLayout.login) {
      return [
        // شكل كبير في الأعلى بحافة سفلية منحنية
        _Blob(const Offset(0.62, 0.10), const Size(0.75, 0.52), [sky, royal], phase: 0.0),
        _Blob(const Offset(0.05, 0.30), const Size(0.62, 0.34), [navy, sky], phase: 0.35),
        _Blob(const Offset(1.02, 0.36), const Size(0.42, 0.30), [green, sky.withValues(alpha: 0.1)], phase: 0.7),
        _Blob(const Offset(0.0, 1.0), const Size(0.55, 0.35), [faint, green.withValues(alpha: 0.08)], phase: 0.2),
      ];
    }
    return [
      _Blob(const Offset(0.20, 0.30), const Size(0.70, 0.45), [royal, sky], phase: 0.1),
      _Blob(const Offset(0.95, 0.05), const Size(0.55, 0.40), [navy, sky.withValues(alpha: 0.15)], phase: 0.5),
      _Blob(const Offset(0.98, 0.52), const Size(0.40, 0.34), [green, royal.withValues(alpha: 0.1)], phase: 0.8),
      _Blob(const Offset(0.05, 1.0), const Size(0.50, 0.30), [faint, sky.withValues(alpha: 0.05)], phase: 0.4),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final b in _blobs) {
      var cx = b.center.dx * size.width;
      if (rtl) cx = size.width - cx; // عكس الأشكال في العربية
      final center = Offset(cx, b.center.dy * size.height);
      final rx = b.radius.width * size.width;
      final ry = b.radius.height * size.width;

      final path = _blobPath(center, rx, ry, b.phase, b.wobble);
      final rect = Rect.fromCenter(center: center, width: rx * 2, height: ry * 2);
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: b.colors,
        ).createShader(rect)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5);
      canvas.drawPath(path, paint);
    }
  }

  /// شكل مغلق ناعم عبر نقاط حول مركز مع تموج بسيط متحرك
  Path _blobPath(Offset c, double rx, double ry, double phase, double wobble) {
    const n = 7;
    final pts = <Offset>[];
    for (var i = 0; i < n; i++) {
      final ang = (i / n) * 2 * math.pi;
      final w = 1 +
          wobble * math.sin(2 * math.pi * (t + phase) + i * 1.7) +
          0.08 * math.cos(i * 2.3 + phase * 6);
      pts.add(Offset(c.dx + math.cos(ang) * rx * w, c.dy + math.sin(ang) * ry * w));
    }
    // Catmull-Rom => Bezier للحصول على منحنى ناعم
    final path = Path()..moveTo(pts[0].dx, pts[0].dy);
    for (var i = 0; i < n; i++) {
      final p0 = pts[(i - 1 + n) % n];
      final p1 = pts[i];
      final p2 = pts[(i + 1) % n];
      final p3 = pts[(i + 2) % n];
      final c1 = p1 + (p2 - p0) / 6;
      final c2 = p2 - (p3 - p1) / 6;
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    return path..close();
  }

  @override
  bool shouldRepaint(_BlobPainter old) =>
      old.t != t || old.isDark != isDark || old.layout != layout || old.rtl != rtl;
}
