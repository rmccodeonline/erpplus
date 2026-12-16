import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ios_widgets.dart';

/// عنصر في شريط التبويب
class TabItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const TabItem(this.icon, this.activeIcon, this.label);
}

/// شريط تبويب سفلي زجاجي بخمسة عناصر (iOS 17):
/// 4 تبويبات + زر مركزي منبثق فوق الشريط (المساعد الذكي).
/// كل عنصر ينبثق بحركة نابضة عند الضغط.
class IosFiveTabBar extends StatelessWidget {
  final int index;
  final List<TabItem> items; // 4 عناصر
  final ValueChanged<int> onTap;
  final Widget center;
  final VoidCallback onCenterTap;
  final String centerLabel;

  const IosFiveTabBar({
    super.key,
    required this.index,
    required this.items,
    required this.onTap,
    required this.center,
    required this.onCenterTap,
    required this.centerLabel,
  }) : assert(items.length == 4);

  static const double barHeight = 58;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final active = Theme.of(context).colorScheme.primary;
    final inactive = dark ? const Color(0xFF8E8E93) : const Color(0xFF9A9AA0);
    final bottom = MediaQuery.paddingOf(context).bottom;

    Widget tab(int i) => Expanded(
          child: _PopTab(
            item: items[i],
            selected: index == i,
            activeColor: active,
            inactiveColor: inactive,
            onTap: () => onTap(i),
          ),
        );

    return SizedBox(
      height: barHeight + bottom + 40,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          // الشريط الزجاجي
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: Container(
                  height: barHeight + bottom,
                  padding: EdgeInsets.only(bottom: bottom),
                  decoration: BoxDecoration(
                    color: (dark ? const Color(0xFF161618) : const Color(0xFFF9F9F9)).withValues(alpha: 0.85),
                    border: Border(
                      top: BorderSide(color: IosColors.separator(context).withValues(alpha: 0.6), width: 0.5),
                    ),
                  ),
                  child: Row(
                    children: [
                      tab(0),
                      tab(1),
                      // مكان الزر المركزي
                      SizedBox(
                        width: 76,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 7),
                            child: Text(
                              centerLabel,
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: inactive),
                            ),
                          ),
                        ),
                      ),
                      tab(2),
                      tab(3),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // الزر المركزي المنبثق
          Positioned(
            bottom: bottom + barHeight - 38,
            child: _PopCenter(onTap: onCenterTap, ringColor: IosColors.groupedBg(context), child: center),
          ),
        ],
      ),
    );
  }
}

/// حركة انبثاق: تصغير ثم تكبير ثم رجوع
Animation<double> _popAnimation(AnimationController c) => TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.78).chain(CurveTween(curve: Curves.easeOut)), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 0.78, end: 1.18).chain(CurveTween(curve: Curves.easeOut)), weight: 35),
      TweenSequenceItem(tween: Tween(begin: 1.18, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 40),
    ]).animate(c);

class _PopTab extends StatefulWidget {
  final TabItem item;
  final bool selected;
  final Color activeColor;
  final Color inactiveColor;
  final VoidCallback onTap;

  const _PopTab({
    required this.item,
    required this.selected,
    required this.activeColor,
    required this.inactiveColor,
    required this.onTap,
  });

  @override
  State<_PopTab> createState() => _PopTabState();
}

class _PopTabState extends State<_PopTab> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  late final Animation<double> _scale = _popAnimation(_c);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.selected ? widget.activeColor : widget.inactiveColor;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        _c.forward(from: 0);
        widget.onTap();
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ScaleTransition(
            scale: _scale,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
              decoration: BoxDecoration(
                color: widget.selected ? widget.activeColor.withValues(alpha: 0.13) : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(widget.selected ? widget.item.activeIcon : widget.item.icon, size: 25, color: color),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            widget.item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: widget.selected ? FontWeight.w700 : FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _PopCenter extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final Color ringColor;
  const _PopCenter({required this.child, required this.onTap, required this.ringColor});

  @override
  State<_PopCenter> createState() => _PopCenterState();
}

class _PopCenterState extends State<_PopCenter> with TickerProviderStateMixin {
  late final AnimationController _pop =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 460));
  late final Animation<double> _scale = _popAnimation(_pop);
  // نبض خفيف مستمر حول الزر
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat();

  @override
  void dispose() {
    _pop.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        _pop.forward(from: 0);
        widget.onTap();
      },
      child: SizedBox(
        width: 76,
        height: 76,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: _pulse,
              builder: (_, _) {
                final t = _pulse.value;
                return Container(
                  width: 62 + 16 * t,
                  height: 62 + 16 * t,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF0057E7).withValues(alpha: 0.18 * (1 - t)),
                  ),
                );
              },
            ),
            ScaleTransition(
              scale: _scale,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(shape: BoxShape.circle, color: widget.ringColor),
                child: widget.child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
