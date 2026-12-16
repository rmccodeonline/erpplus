import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/localization/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../services/inventory_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/db_builder.dart';
import '../../widgets/ios_page.dart';
import '../../widgets/ios_widgets.dart';
import '../pos/pos_widgets.dart';
import '../purchases/purchase_screen.dart';
import 'product_form.dart';

/// شاشة المخزون: الأصناف، التقييم، النواقص، الحركات
class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final inv = InventoryService.instance;
  String _query = '';
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return IosPage(
      title: s.tr('المخزون', 'Inventory'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            onPressed: () => pushPage(context, const PurchaseScreen()),
            child: const Icon(CupertinoIcons.cube_box),
          ),
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            onPressed: () => pushPage(context, const ProductFormScreen()),
            child: const Icon(CupertinoIcons.add_circled_solid),
          ),
        ],
      ),
      slivers: [
        // ملخص التقييم
        SliverToBoxAdapter(
          child: DbBuilder<({double cost, double retail, int items, double units})>(
            load: inv.valuation,
            builder: (context, v) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Row(
                children: [
                  _Stat(label: s.tr('قيمة المخزون', 'Stock value'), value: formatMoney(v.cost), colors: const [Color(0xFF3D9BFF), Color(0xFF0057E7)], icon: CupertinoIcons.cube_box_fill),
                  const SizedBox(width: 10),
                  _Stat(label: s.tr('بسعر البيع', 'At retail'), value: formatMoney(v.retail), colors: const [Color(0xFF4CD964), Color(0xFF1E9E4A)], icon: CupertinoIcons.tag_fill),
                  const SizedBox(width: 10),
                  _Stat(label: s.tr('أصناف متوفرة', 'In stock'), value: '${v.items}', colors: const [Color(0xFFFFB340), Color(0xFFFF7A00)], icon: CupertinoIcons.square_stack_3d_up_fill),
                ],
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: CupertinoSearchTextField(
              placeholder: s.tr('بحث بالاسم أو الباركود', 'Search name or barcode'),
              style: TextStyle(color: IosColors.label(context)),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: CupertinoSlidingSegmentedControl<String>(
              groupValue: _filter,
              children: {
                'all': Text(s.tr('الكل', 'All')),
                'low': Text(s.tr('قليلة', 'Low')),
                'out': Text(s.tr('منتهية', 'Out')),
              },
              onValueChanged: (v) => setState(() => _filter = v ?? 'all'),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: DbBuilder<List<Product>>(
            load: () => inv.products(query: _query, filter: _filter),
            builder: (context, list) {
              if (list.isEmpty) {
                return EmptyState(
                  icon: CupertinoIcons.cube_box,
                  title: _query.isEmpty && _filter == 'all'
                      ? s.tr('لا توجد أصناف بعد', 'No products yet')
                      : s.t('no_results'),
                  subtitle: _query.isEmpty && _filter == 'all'
                      ? s.tr('أضف أصنافك لتبدأ البيع من الكاشير', 'Add products to start selling')
                      : null,
                  action: _query.isEmpty && _filter == 'all' ? s.tr('إضافة صنف', 'Add product') : null,
                  onAction: () => pushPage(context, const ProductFormScreen()),
                );
              }
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Column(
                  children: [
                    for (final p in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ProductTile(
                          product: p,
                          onTap: () => pushPage(context, ProductDetailScreen(productId: p.id)),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final List<Color> colors;
  final IconData icon;
  const _Stat({required this.label, required this.value, required this.colors, required this.icon});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: IosColors.card(context), borderRadius: BorderRadius.circular(16)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IosAppIcon(icon: icon, colors: colors, size: 30, shadow: false),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value,
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: IosColors.label(context))),
              ),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: IosColors.secondary(context))),
            ],
          ),
        ),
      );
}

/// صف صنف في القوائم
class ProductTile extends StatelessWidget {
  final Product product;
  final VoidCallback? onTap;
  final Widget? trailing;
  const ProductTile({super.key, required this.product, this.onTap, this.trailing});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final p = product;
    final stockColor = p.isOut ? IosColors.red : (p.isLow ? AppColors.warning : IosColors.secondary(context));
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: IosColors.card(context), borderRadius: BorderRadius.circular(14)),
        child: Row(
          children: [
            IosAppIcon(
              icon: CupertinoIcons.cube_box_fill,
              colors: ProductCategory.palette[(p.categoryId ?? p.id) % ProductCategory.palette.length],
              size: 42,
              shadow: false,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5, color: IosColors.label(context))),
                  const SizedBox(height: 2),
                  Text(
                    p.trackStock
                        ? '${s.tr('المخزون', 'Stock')}: ${formatQty(p.stock)} ${p.unit}${p.isOut ? ' • ${s.tr('منتهي', 'Out')}' : (p.isLow ? ' • ${s.tr('قليل', 'Low')}' : '')}'
                        : s.tr('بدون تتبع كمية', 'Not tracked'),
                    style: TextStyle(fontSize: 12.5, color: stockColor, fontWeight: p.isLow || p.isOut ? FontWeight.w600 : FontWeight.w400),
                  ),
                ],
              ),
            ),
            trailing ??
                Text(money(s, p.price),
                    style: TextStyle(fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary)),
          ],
        ),
      ),
    );
  }
}

/// تفاصيل الصنف: البيانات، التسوية، سجل الحركات
class ProductDetailScreen extends StatelessWidget {
  final int productId;
  const ProductDetailScreen({super.key, required this.productId});

  Future<void> _adjust(BuildContext context, Product p) async {
    final s = AppStrings.of(context);
    final type = await iosPick<int>(context, title: s.tr('تسوية المخزون', 'Adjust stock'), options: [
      (1, s.tr('إضافة كمية', 'Add quantity')),
      (-1, s.tr('خصم كمية (تلف/فقد)', 'Remove (damage/loss)')),
      (0, s.tr('جرد: تحديد الكمية الفعلية', 'Count: set actual qty')),
    ]);
    if (type == null || !context.mounted) return;
    final v = await iosPrompt(context,
        title: type == 0 ? s.tr('الكمية الفعلية', 'Actual quantity') : s.tr('الكمية', 'Quantity'),
        message: '${s.tr('الحالية', 'Current')}: ${formatQty(p.stock)} ${p.unit}',
        number: true);
    if (v == null || !context.mounted) return;
    final n = parseNum(v);
    final delta = type == 0 ? n - p.stock : n * type;
    if (delta == 0) return;
    final note = await iosPrompt(context, title: s.tr('سبب التسوية', 'Reason'), placeholder: s.tr('اختياري', 'Optional'));
    await InventoryService.instance.adjustStock(p.id, delta, note: note ?? '');
    if (context.mounted) showSnack(context, s.tr('تمت التسوية', 'Stock adjusted'), success: true);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return DbBuilder<(Product?, List<StockMovement>)>(
      load: () async => (
        await InventoryService.instance.byId(productId),
        await InventoryService.instance.movements(productId),
      ),
      loading: const Scaffold(body: Center(child: CupertinoActivityIndicator())),
      builder: (context, data) {
        final p = data.$1;
        if (p == null) return const Scaffold(body: SizedBox());
        return IosPage(
          title: p.name,
          trailing: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => pushPage(context, ProductFormScreen(product: p)),
            child: Text(s.tr('تعديل', 'Edit')),
          ),
          slivers: [
            SliverList.list(children: [
              IosGroup(
                children: [
                  IosRow(icon: CupertinoIcons.tag_fill, iconColors: const [Color(0xFF4CD964), Color(0xFF1E9E4A)], title: s.tr('سعر البيع', 'Price'), value: money(s, p.price)),
                  IosRow(icon: CupertinoIcons.money_dollar, iconColors: const [Color(0xFFFFB340), Color(0xFFFF7A00)], title: s.tr('متوسط التكلفة', 'Avg cost'), value: money(s, p.cost)),
                  IosRow(icon: CupertinoIcons.percent, iconColors: const [Color(0xFFD17BFF), Color(0xFF8E2DE2)], title: s.tr('هامش الربح', 'Margin'), value: '${(p.margin * 100).toStringAsFixed(1)}%'),
                  IosRow(icon: CupertinoIcons.cube_box_fill, iconColors: const [Color(0xFF3D9BFF), Color(0xFF0057E7)], title: s.tr('الكمية', 'Quantity'), value: p.trackStock ? '${formatQty(p.stock)} ${p.unit}' : '—'),
                  IosRow(icon: CupertinoIcons.chart_bar_fill, iconColors: const [Color(0xFF5AC8FA), Color(0xFF0A84C6)], title: s.tr('قيمة المخزون', 'Stock value'), value: money(s, p.stock * p.cost)),
                  if (p.barcode.isNotEmpty)
                    IosRow(icon: CupertinoIcons.barcode, iconColors: const [Color(0xFF8E8E93), Color(0xFF3A3A3C)], title: s.tr('الباركود', 'Barcode'), value: p.barcode),
                ],
              ),
              if (p.trackStock)
                IosGroup(children: [
                  IosRow(
                    icon: CupertinoIcons.slider_horizontal_3,
                    iconColors: const [Color(0xFF7D7AFF), Color(0xFF3634A3)],
                    title: s.tr('تسوية المخزون / جرد', 'Adjust / count stock'),
                    chevron: true,
                    onTap: () => _adjust(context, p),
                  ),
                ]),
              IosGroup(children: [
                IosRow(
                  title: s.tr('أرشفة الصنف', 'Archive product'),
                  destructive: true,
                  centered: true,
                  onTap: () async {
                    final ok = await iosConfirm(context,
                        title: s.tr('أرشفة الصنف؟', 'Archive product?'),
                        message: s.tr('لن يظهر في الكاشير، وتبقى فواتيره محفوظة.', 'Hidden from cashier; history is kept.'),
                        confirm: s.tr('أرشفة', 'Archive'),
                        destructive: true);
                    if (!ok) return;
                    await InventoryService.instance.archiveProduct(p.id);
                    if (context.mounted) Navigator.pop(context);
                  },
                ),
              ]),
              IosSectionHeader(s.tr('سجل الحركات', 'Movements')),
              if (data.$2.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(s.tr('لا توجد حركات', 'No movements'),
                      textAlign: TextAlign.center, style: TextStyle(color: IosColors.secondary(context))),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: ColoredBox(
                      color: IosColors.card(context),
                      child: Column(
                        children: [
                          for (final m in data.$2)
                            ListTile(
                              dense: true,
                              leading: Icon(
                                m.qty >= 0 ? CupertinoIcons.arrow_down_circle_fill : CupertinoIcons.arrow_up_circle_fill,
                                color: m.qty >= 0 ? AppColors.green : IosColors.red,
                              ),
                              title: Text('${m.typeLabel(s.isArabic)}${m.note.isEmpty ? '' : ' • ${m.note}'}',
                                  style: TextStyle(color: IosColors.label(context))),
                              subtitle: Text(formatDateTime(m.date), style: TextStyle(color: IosColors.secondary(context))),
                              trailing: Text('${m.qty >= 0 ? '+' : ''}${formatQty(m.qty)}',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: m.qty >= 0 ? AppColors.green : IosColors.red)),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
            ]),
          ],
        );
      },
    );
  }
}
