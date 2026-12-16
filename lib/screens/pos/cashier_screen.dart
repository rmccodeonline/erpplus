import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/localization/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../services/inventory_service.dart';
import '../../services/report_service.dart';
import '../../services/sales_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/db_builder.dart';
import '../../widgets/ios_page.dart';
import '../../widgets/ios_widgets.dart';
import '../inventory/inventory_screen.dart';
import '../inventory/product_form.dart';
import 'payment_sheet.dart';
import 'pos_widgets.dart';

/// شاشة الكاشير (نقطة البيع) — تعمل على بيانات حقيقية من قاعدة البيانات
class CashierTab extends StatefulWidget {
  final VoidCallback onMenu;
  const CashierTab({super.key, required this.onMenu});

  @override
  State<CashierTab> createState() => _CashierTabState();
}

class _CashierTabState extends State<CashierTab> {
  final cart = CartController.instance;
  final inv = InventoryService.instance;
  final _search = TextEditingController();
  int? _category;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _add(Product p) {
    final s = AppStrings.of(context);
    final err = cart.add(p, ar: s.isArabic);
    if (err != null) {
      HapticFeedback.heavyImpact();
      showSnack(context, err, error: true);
    } else {
      HapticFeedback.lightImpact();
    }
  }

  /// باركود + Enter: إضافة مباشرة، أو عرض إنشاء صنف جديد بهذا الباركود
  Future<void> _onSubmit(String v) async {
    final s = AppStrings.of(context);
    final code = v.trim();
    if (code.isEmpty) return;
    final p = await inv.byBarcode(code);
    if (!mounted) return;
    if (p != null) {
      _add(p);
      _search.clear();
      setState(() {});
      return;
    }
    if (RegExp(r'^\d{4,}$').hasMatch(code)) {
      final ok = await iosConfirm(context,
          title: s.tr('باركود غير مسجل', 'Unknown barcode'),
          message: s.tr('هل تريد إضافة صنف جديد بالباركود $code؟', 'Add a new product with barcode $code?'),
          confirm: s.tr('إضافة', 'Add'));
      if (ok && mounted) await pushPage(context, ProductFormScreen(initialBarcode: code));
    }
  }

  void _openCart() {
    HapticFeedback.selectionClick();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: IosColors.groupedBg(context),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        minChildSize: 0.45,
        maxChildSize: 0.95,
        builder: (ctx, controller) => CartContents(
          scrollController: controller,
          showGrabber: true,
          onPay: () {
            Navigator.pop(ctx);
            showPaymentSheet(context);
          },
        ),
      ),
    );
  }

  void _openHeld() {
    final s = AppStrings.of(context);
    if (cart.held.isEmpty) {
      showSnack(context, s.tr('لا توجد طلبات معلقة', 'No held orders'));
      return;
    }
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoTheme(
        data: CupertinoThemeData(brightness: Theme.of(context).brightness),
        child: CupertinoActionSheet(
          title: Text(s.tr('الطلبات المعلقة', 'Held orders')),
          actions: [
            for (var i = 0; i < cart.held.length; i++)
              CupertinoActionSheetAction(
                onPressed: () {
                  Navigator.pop(ctx);
                  cart.resume(i);
                  showSnack(context, s.tr('تم استرجاع الطلب', 'Order resumed'), success: true);
                },
                child: Text(
                  '${formatTime(cart.held[i].date)} • ${cart.held[i].lines.length} ${s.tr('أصناف', 'items')}'
                  '${cart.held[i].customer == null ? '' : ' • ${cart.held[i].customer!.name}'}',
                  style: const TextStyle(fontSize: 15),
                ),
              ),
          ],
          cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(ctx), child: Text(s.t('cancel'))),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) {
        final wide = MediaQuery.sizeOf(context).width >= 900;
        final panel = _panel(wide);
        if (!wide) return panel;
        return Row(
          children: [
            Expanded(child: panel),
            SizedBox(
              width: 390,
              child: Container(
                decoration: BoxDecoration(
                  color: IosColors.groupedBg(context),
                  border: BorderDirectional(start: BorderSide(color: IosColors.separator(context), width: 0.5)),
                ),
                child: SafeArea(child: CartContents(onPay: () => showPaymentSheet(context))),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _panel(bool wide) {
    final s = AppStrings.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final width = MediaQuery.sizeOf(context).width - (wide ? 390 : 0);
    final cols = width > 700 ? 5 : (width > 520 ? 4 : 3);

    return Stack(
      children: [
        CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            SliverToBoxAdapter(
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 8, 0),
                  child: Row(
                    children: [
                      _CircleBtn(icon: CupertinoIcons.line_horizontal_3, onTap: widget.onMenu),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.tr('الكاشير', 'Cashier'),
                                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: IosColors.label(context), height: 1.1)),
                            DbBuilder<SalesSummary>(
                              load: () => ReportService.instance.salesSummary(DateRange.today()),
                              loading: const SizedBox(height: 16),
                              builder: (context, sum) => Text(
                                '${s.tr('اليوم', 'Today')}: ${sum.count} ${s.tr('فاتورة', 'inv')} • ${money(s, sum.total)}',
                                style: TextStyle(fontSize: 13, color: IosColors.secondary(context)),
                              ),
                            ),
                          ],
                        ),
                      ),
                      _CircleBtn(icon: CupertinoIcons.pause_circle, badge: cart.held.length, onTap: _openHeld),
                      _CircleBtn(icon: CupertinoIcons.cube_box, onTap: () => pushPage(context, const InventoryScreen())),
                    ],
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: CupertinoSearchTextField(
                  controller: _search,
                  placeholder: s.tr('ابحث بالاسم أو امسح الباركود', 'Search name or barcode'),
                  style: TextStyle(color: IosColors.label(context)),
                  backgroundColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1C1C1E) : const Color(0x1F767680),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: _onSubmit,
                  suffixIcon: const Icon(CupertinoIcons.barcode_viewfinder),
                  suffixMode: OverlayVisibilityMode.always,
                ),
              ),
            ),
            // التصنيفات
            SliverToBoxAdapter(
              child: DbBuilder<List<ProductCategory>>(
                load: inv.categories,
                loading: const SizedBox(height: 50),
                builder: (context, cats) {
                  if (cats.isEmpty) return const SizedBox(height: 6);
                  final items = <(int?, String)>[(null, s.tr('الكل', 'All')), for (final c in cats) (c.id, c.name)];
                  return SizedBox(
                    height: 50,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final sel = items[i].$1 == _category;
                        final primary = Theme.of(context).colorScheme.primary;
                        return GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _category = items[i].$1);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: sel ? primary : IosColors.card(context),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(items[i].$2,
                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: sel ? Colors.white : IosColors.label(context))),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
            // الأصناف
            SliverToBoxAdapter(
              child: DbBuilder<List<Product>>(
                load: () => inv.products(query: _search.text, categoryId: _category),
                builder: (context, items) {
                  if (items.isEmpty) {
                    final noProducts = _search.text.isEmpty && _category == null;
                    return EmptyState(
                      icon: CupertinoIcons.cube_box,
                      title: noProducts ? s.tr('لا توجد أصناف بعد', 'No products yet') : s.t('no_results'),
                      subtitle: noProducts
                          ? s.tr('أضف أصنافك وأسعارها وكمياتها لتبدأ البيع', 'Add your products to start selling')
                          : null,
                      action: noProducts ? s.tr('إضافة صنف', 'Add product') : null,
                      onAction: () => pushPage(context, const ProductFormScreen()),
                    );
                  }
                  return Padding(
                    padding: EdgeInsets.fromLTRB(16, 6, 16, bottomInset + (wide ? 20 : 96)),
                    child: GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: EdgeInsets.zero,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: cols,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 0.8,
                      ),
                      itemCount: items.length,
                      itemBuilder: (_, i) => _ProductCard(
                        product: items[i],
                        qty: cart.qtyOf(items[i].id),
                        onTap: () => _add(items[i]),
                        onLongPress: () => pushPage(context, ProductDetailScreen(productId: items[i].id)),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
        if (!wide)
          PositionedDirectional(
            start: 16,
            end: 16,
            bottom: bottomInset - 26,
            child: AnimatedSlide(
              offset: cart.isEmpty ? const Offset(0, 2) : Offset.zero,
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutBack,
              child: AnimatedOpacity(
                opacity: cart.isEmpty ? 0 : 1,
                duration: const Duration(milliseconds: 200),
                child: _CartBar(onTap: cart.isEmpty ? null : _openCart),
              ),
            ),
          ),
      ],
    );
  }
}

class _CircleBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final int badge;
  const _CircleBtn({required this.icon, required this.onTap, this.badge = 0});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: SizedBox(
        width: 44,
        height: 44,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: IosColors.card(context), shape: BoxShape.circle),
              child: Icon(icon, size: 21, color: primary),
            ),
            if (badge > 0)
              PositionedDirectional(
                top: 2,
                end: 2,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  constraints: const BoxConstraints(minWidth: 18),
                  decoration: const BoxDecoration(color: IosColors.red, shape: BoxShape.circle),
                  child: Text('$badge',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ProductCard extends StatefulWidget {
  final Product product;
  final double qty;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  const _ProductCard({required this.product, required this.qty, required this.onTap, required this.onLongPress});

  @override
  State<_ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<_ProductCard> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final p = widget.product;
    final primary = Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _down ? 0.93 : 1,
        duration: const Duration(milliseconds: 120),
        child: Opacity(
          opacity: p.isOut ? 0.45 : 1,
          child: Container(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
            decoration: ShapeDecoration(
              color: IosColors.card(context),
              shape: ContinuousRectangleBorder(
                borderRadius: BorderRadius.circular(32),
                side: widget.qty > 0 ? BorderSide(color: primary, width: 2) : BorderSide.none,
              ),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Column(
                  children: [
                    IosAppIcon(
                      icon: CupertinoIcons.cube_box_fill,
                      colors: ProductCategory.palette[(p.categoryId ?? p.id) % ProductCategory.palette.length],
                      size: 44,
                    ),
                    const Spacer(),
                    Text(p.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: IosColors.label(context), height: 1.2)),
                    const SizedBox(height: 2),
                    Text(formatMoney(p.price), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: primary)),
                    if (p.trackStock)
                      Text(
                        p.isOut ? s.tr('نفد', 'Out') : '${formatQty(p.stock)} ${p.unit}',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: p.isLow || p.isOut ? AppColors.warning : IosColors.secondary(context),
                          fontWeight: p.isLow ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                  ],
                ),
                if (widget.qty > 0)
                  PositionedDirectional(
                    top: -6,
                    end: -2,
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey(widget.qty),
                      tween: Tween(begin: 1.5, end: 1),
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutBack,
                      builder: (_, v, child) => Transform.scale(scale: v, child: child),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(color: primary, borderRadius: BorderRadius.circular(12)),
                        child: Text(formatQty(widget.qty),
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CartBar extends StatelessWidget {
  final VoidCallback? onTap;
  const _CartBar({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final cart = CartController.instance;
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [AppColors.royal.withValues(alpha: 0.95), AppColors.sky.withValues(alpha: 0.95)]),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), shape: BoxShape.circle),
                  child: Text(formatQty(cart.count),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(cart.customer?.name ?? s.tr('السلة', 'Cart'),
                          maxLines: 1, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12)),
                      Text(money(s, cart.total),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                  child: Text(s.tr('الدفع', 'Checkout'), style: const TextStyle(color: AppColors.royal, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
