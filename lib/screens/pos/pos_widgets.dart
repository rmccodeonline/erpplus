import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/localization/app_strings.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../services/auth_service.dart';
import '../../services/sales_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/ios_page.dart';
import '../../widgets/ios_widgets.dart';

/// مبلغ بالعملة الأساسية (ر.ي)
String money(AppStrings s, num v) => '${formatMoney(v)} ${s.t('currency')}';

/// مبلغ بعملة معينة
String moneyIn(Currency c, num v) => '${formatMoney(v, decimals: c.decimals)} ${c.symbol}';

/// أزرار زيادة/نقصان الكمية بنمط iOS
class QtyStepper extends StatelessWidget {
  final double qty;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final VoidCallback? onTapQty;
  const QtyStepper({super.key, required this.qty, required this.onMinus, required this.onPlus, this.onTapQty});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    Widget btn(IconData icon, VoidCallback onTap) => GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: primary.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: Icon(icon, size: 16, color: primary),
          ),
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        btn(qty <= 1 ? CupertinoIcons.trash : CupertinoIcons.minus, onMinus),
        GestureDetector(
          onTap: onTapQty,
          child: SizedBox(
            width: 40,
            child: Text(
              formatQty(qty),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: IosColors.label(context)),
            ),
          ),
        ),
        btn(CupertinoIcons.plus, onPlus),
      ],
    );
  }
}

class SheetGrabber extends StatelessWidget {
  const SheetGrabber({super.key});
  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          margin: const EdgeInsets.only(top: 8, bottom: 6),
          width: 38,
          height: 5,
          decoration: BoxDecoration(color: IosColors.tertiary(context), borderRadius: BorderRadius.circular(3)),
        ),
      );
}

class TotalRow extends StatelessWidget {
  final String label;
  final String value;
  final bool big;
  final Color? color;
  const TotalRow({super.key, required this.label, required this.value, this.big = false, this.color});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: big ? 20 : 15,
      fontWeight: big ? FontWeight.w800 : FontWeight.w500,
      color: color ?? (big ? IosColors.label(context) : IosColors.secondary(context)),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }
}

/// إيصال الفاتورة
class ReceiptView extends StatelessWidget {
  final Sale sale;
  const ReceiptView({super.key, required this.sale});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final company = AuthService.instance.currentUser?.companyName ?? 'ERP Plus';
    final sec = IosColors.secondary(context);
    final foreign = sale.currency != 'YER';
    String fc(double base) => '${formatMoney(base / (sale.rate > 0 ? sale.rate : 1), decimals: foreign ? 2 : 0)} ${sale.currency}';

    Widget dashed() => Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: LayoutBuilder(
            builder: (_, c) => Row(
              children: List.generate(
                (c.maxWidth / 8).floor(),
                (_) => Expanded(
                  child: Container(
                      height: 1, margin: const EdgeInsets.symmetric(horizontal: 2), color: IosColors.separator(context)),
                ),
              ),
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: IosColors.card(context), borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(company,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: IosColors.label(context))),
          const SizedBox(height: 4),
          Text(sale.number, textAlign: TextAlign.center, style: TextStyle(color: sec, fontSize: 13)),
          Text(formatDateTime(sale.date), textAlign: TextAlign.center, style: TextStyle(color: sec, fontSize: 13)),
          if (sale.customerName.isNotEmpty)
            Text('${s.tr('العميل', 'Customer')}: ${sale.customerName}',
                textAlign: TextAlign.center, style: TextStyle(color: sec, fontSize: 13)),
          if (sale.isReturned)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(s.tr('— فاتورة مرتجعة —', '— RETURNED —'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: IosColors.red, fontWeight: FontWeight.w700)),
            ),
          dashed(),
          for (final l in sale.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.name, style: TextStyle(fontWeight: FontWeight.w600, color: IosColors.label(context))),
                        Text('${formatQty(l.qty)} × ${formatMoney(l.price)}',
                            style: TextStyle(color: sec, fontSize: 12.5)),
                      ],
                    ),
                  ),
                  Text(formatMoney(l.price * l.qty),
                      style: TextStyle(fontWeight: FontWeight.w600, color: IosColors.label(context))),
                ],
              ),
            ),
          dashed(),
          TotalRow(label: s.tr('المجموع الفرعي', 'Subtotal'), value: money(s, sale.subtotal)),
          if (sale.discount > 0)
            TotalRow(label: s.tr('الخصم', 'Discount'), value: '- ${money(s, sale.discount)}', color: IosColors.red),
          if (sale.tax > 0) TotalRow(label: s.tr('الضريبة', 'Tax'), value: money(s, sale.tax)),
          const SizedBox(height: 4),
          TotalRow(label: s.tr('الإجمالي', 'Total'), value: money(s, sale.total), big: true),
          if (foreign)
            TotalRow(
              label: '${s.tr('بعملة الدفع', 'In payment currency')} (1 ${sale.currency} = ${formatMoney(sale.rate, decimals: 2)})',
              value: fc(sale.total),
            ),
          dashed(),
          TotalRow(label: s.tr('طريقة الدفع', 'Payment'), value: sale.method.label(s.isArabic)),
          TotalRow(label: s.tr('المدفوع', 'Paid'), value: foreign ? fc(sale.paid) : money(s, sale.paid)),
          if (sale.method == PayMethod.cash && sale.changeFc > 0.001)
            TotalRow(
              label: s.tr('الباقي للعميل', 'Change'),
              value: foreign ? '${formatMoney(sale.changeFc, decimals: 2)} ${sale.currency}' : money(s, sale.changeFc),
            ),
          if (sale.due > 0.01)
            TotalRow(label: s.tr('المتبقي (آجل)', 'Due'), value: money(s, sale.due), color: IosColors.red),
          const SizedBox(height: 4),
          TotalRow(label: s.tr('الحالة', 'Status'), value: sale.statusLabel(s.isArabic)),
          const SizedBox(height: 10),
          Text(s.tr('شكراً لتسوقكم معنا', 'Thank you for your purchase'),
              textAlign: TextAlign.center, style: TextStyle(color: sec, fontSize: 13)),
        ],
      ),
    );
  }
}

/// عرض الإيصال مع إجراءات (مرتجع / تحصيل)
Future<void> showReceiptSheet(BuildContext context, Sale sale, {bool success = false}) {
  final s = AppStrings.of(context);
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: IosColors.groupedBg(context),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      builder: (ctx, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
        children: [
          const SheetGrabber(),
          if (success) ...[
            const SizedBox(height: 8),
            const _SuccessCheck(),
            const SizedBox(height: 10),
            Text(s.tr('تمت عملية البيع بنجاح', 'Sale completed'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: IosColors.label(ctx))),
            const SizedBox(height: 16),
          ] else
            const SizedBox(height: 10),
          ReceiptView(sale: sale),
          const SizedBox(height: 16),
          if (!success && !sale.isReturned)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: IosColors.red,
                  side: const BorderSide(color: IosColors.red),
                  shape: const StadiumBorder(),
                  minimumSize: const Size.fromHeight(50),
                ),
                icon: const Icon(CupertinoIcons.arrow_uturn_left),
                label: Text(s.tr('إرجاع الفاتورة', 'Return invoice')),
                onPressed: () async {
                  final ok = await iosConfirm(ctx,
                      title: s.tr('إرجاع الفاتورة؟', 'Return invoice?'),
                      message: s.tr('سيتم إرجاع الأصناف للمخزون ورد المبلغ وعكس القيود المحاسبية.',
                          'Items go back to stock, payment is refunded and entries reversed.'),
                      confirm: s.tr('إرجاع', 'Return'),
                      destructive: true);
                  if (!ok) return;
                  await SalesService.instance.returnSale(sale.id);
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) showSnack(context, s.tr('تم إرجاع الفاتورة', 'Invoice returned'), success: true);
                },
              ),
            ),
          SizedBox(
            height: 52,
            child: FilledButton(
              style: FilledButton.styleFrom(shape: const StadiumBorder()),
              onPressed: () => Navigator.pop(ctx),
              child: Text(success ? s.tr('فاتورة جديدة', 'New sale') : s.tr('إغلاق', 'Close'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    ),
  );
}

class _SuccessCheck extends StatefulWidget {
  const _SuccessCheck();
  @override
  State<_SuccessCheck> createState() => _SuccessCheckState();
}

class _SuccessCheckState extends State<_SuccessCheck> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 650))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
        child: ScaleTransition(
          scale: CurvedAnimation(parent: _c, curve: Curves.elasticOut),
          child: Container(
            width: 76,
            height: 76,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [Color(0xFF4CD964), Color(0xFF1E9E4A)]),
              boxShadow: [BoxShadow(color: Color(0x554CD964), blurRadius: 20, offset: Offset(0, 8))],
            ),
            child: const Icon(CupertinoIcons.checkmark_alt, color: Colors.white, size: 44),
          ),
        ),
      );
}
