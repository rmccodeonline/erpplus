import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/localization/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../services/currency_service.dart';
import '../../services/party_service.dart';
import '../../services/sales_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/ios_page.dart';
import '../../widgets/ios_widgets.dart';
import 'pos_widgets.dart';

/// اختيار عميل (مع إضافة سريعة). يعيد null عند الإلغاء
Future<Party?> pickCustomer(BuildContext context) async {
  final s = AppStrings.of(context);
  final list = await PartyService.instance.list('C');
  if (!context.mounted) return null;
  const addNew = -1;
  final id = await iosPick<int>(context, title: s.tr('اختر العميل', 'Select customer'), options: [
    (addNew, '＋ ${s.tr('عميل جديد', 'New customer')}'),
    for (final p in list.take(40)) (p.id, p.balance > 0.01 ? '${p.name}  (${formatMoney(p.balance)})' : p.name),
  ]);
  if (id == null || !context.mounted) return null;
  if (id != addNew) return list.firstWhere((p) => p.id == id);
  final name = await iosPrompt(context, title: s.tr('اسم العميل', 'Customer name'));
  if (name == null || name.trim().isEmpty || !context.mounted) return null;
  final phone = await iosPrompt(context, title: s.tr('رقم الجوال', 'Phone'), placeholder: s.tr('اختياري', 'Optional'));
  final newId = await PartyService.instance.add('C', name: name.trim(), phone: (phone ?? '').trim());
  return PartyService.instance.byId(newId);
}

/// محتوى السلة (يُستخدم في الورقة السفلية على الجوال وفي اللوحة الجانبية على الشاشات الكبيرة)
class CartContents extends StatelessWidget {
  final ScrollController? scrollController;
  final bool showGrabber;
  final VoidCallback onPay;
  const CartContents({super.key, this.scrollController, this.showGrabber = false, required this.onPay});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final cart = CartController.instance;
    final primary = Theme.of(context).colorScheme.primary;

    Future<void> editQty(CartLine l) async {
      final v = await iosPrompt(context, title: l.product.name, initial: formatQty(l.qty), number: true);
      if (v == null) return;
      final err = cart.setQty(l.product.id, parseNum(v), ar: s.isArabic);
      if (err != null && context.mounted) showSnack(context, err, error: true);
    }

    Future<void> editPrice(CartLine l) async {
      final v = await iosPrompt(context,
          title: s.tr('سعر الوحدة', 'Unit price'), message: l.product.name, initial: formatQty(l.price), number: true);
      if (v == null) return;
      cart.setPrice(l.product.id, parseNum(v));
    }

    Future<void> editDiscount() async {
      final percent = await iosPick<bool>(context, title: s.tr('نوع الخصم', 'Discount type'), options: [
        (true, s.tr('نسبة مئوية %', 'Percentage %')),
        (false, s.tr('مبلغ ثابت', 'Fixed amount')),
      ]);
      if (percent == null || !context.mounted) return;
      final v = await iosPrompt(context, title: s.tr('قيمة الخصم', 'Discount'), number: true,
          initial: cart.discountValue > 0 && cart.discountPercent == percent ? formatQty(cart.discountValue) : '');
      if (v == null) return;
      cart.setDiscount(parseNum(v), percent: percent);
    }

    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) {
        final lines = cart.lines;
        return Column(
          children: [
            if (showGrabber) const SheetGrabber(),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(s.tr('السلة', 'Cart'),
                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: IosColors.label(context))),
                  ),
                  if (!cart.isEmpty) ...[
                    CupertinoButton(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      onPressed: () {
                        cart.hold();
                        showSnack(context, s.tr('تم تعليق الطلب', 'Order held'), success: true);
                      },
                      child: Text(s.tr('تعليق', 'Hold')),
                    ),
                    CupertinoButton(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      onPressed: () async {
                        final ok = await iosConfirm(context,
                            title: s.tr('إفراغ السلة؟', 'Clear cart?'), confirm: s.tr('إفراغ', 'Clear'), destructive: true);
                        if (ok) cart.clear();
                      },
                      child: Text(s.tr('إفراغ', 'Clear'), style: const TextStyle(color: IosColors.red)),
                    ),
                  ],
                ],
              ),
            ),
            // العميل
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GestureDetector(
                onTap: () async {
                  final p = await pickCustomer(context);
                  if (p != null) cart.setCustomer(p);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(color: IosColors.card(context), borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    children: [
                      Icon(CupertinoIcons.person_crop_circle, color: primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(cart.customer?.name ?? s.tr('عميل نقدي (اختر عميلاً)', 'Walk-in (select customer)'),
                            style: TextStyle(color: IosColors.label(context), fontWeight: FontWeight.w600)),
                      ),
                      if (cart.customer != null)
                        GestureDetector(
                          onTap: () => cart.setCustomer(null),
                          child: Icon(CupertinoIcons.xmark_circle_fill, color: IosColors.tertiary(context), size: 20),
                        )
                      else
                        Icon(CupertinoIcons.chevron_forward, size: 16, color: IosColors.tertiary(context)),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: lines.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(CupertinoIcons.cart, size: 54, color: IosColors.tertiary(context)),
                          const SizedBox(height: 8),
                          Text(s.tr('السلة فارغة', 'Cart is empty'), style: TextStyle(color: IosColors.secondary(context))),
                        ],
                      ),
                    )
                  : ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                      itemCount: lines.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final l = lines[i];
                        return Dismissible(
                          key: ValueKey('cart_${l.product.id}'),
                          direction: DismissDirection.endToStart,
                          onDismissed: (_) => cart.remove(l.product.id),
                          background: Container(
                            alignment: AlignmentDirectional.centerEnd,
                            padding: const EdgeInsetsDirectional.only(end: 20),
                            decoration: BoxDecoration(color: IosColors.red, borderRadius: BorderRadius.circular(14)),
                            child: const Icon(CupertinoIcons.trash, color: Colors.white),
                          ),
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                            decoration: BoxDecoration(color: IosColors.card(context), borderRadius: BorderRadius.circular(14)),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(l.product.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontWeight: FontWeight.w600, color: IosColors.label(context))),
                                      const SizedBox(height: 2),
                                      GestureDetector(
                                        onTap: () => editPrice(l),
                                        child: Text(
                                          '${formatMoney(l.price)} × ${formatQty(l.qty)} = ${formatMoney(l.gross)}',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: l.price != l.product.price ? AppColors.warning : IosColors.secondary(context),
                                            decoration: TextDecoration.underline,
                                            decorationStyle: TextDecorationStyle.dotted,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                QtyStepper(
                                  qty: l.qty,
                                  onMinus: () => cart.setQty(l.product.id, l.qty - 1),
                                  onPlus: () {
                                    final err = cart.setQty(l.product.id, l.qty + 1, ar: s.isArabic);
                                    if (err != null) showSnack(context, err, error: true);
                                  },
                                  onTapQty: () => editQty(l),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            // الإجماليات
            Container(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.paddingOf(context).bottom),
              decoration: BoxDecoration(
                color: IosColors.card(context),
                border: Border(top: BorderSide(color: IosColors.separator(context), width: 0.5)),
              ),
              child: Column(
                children: [
                  TotalRow(label: s.tr('المجموع', 'Subtotal'), value: money(s, cart.subtotal)),
                  GestureDetector(
                    onTap: cart.isEmpty ? null : editDiscount,
                    behavior: HitTestBehavior.opaque,
                    child: TotalRow(
                      label: cart.discount > 0
                          ? '${s.tr('الخصم', 'Discount')}${cart.discountPercent ? ' (${formatQty(cart.discountValue)}%)' : ''}'
                          : s.tr('إضافة خصم +', 'Add discount +'),
                      value: cart.discount > 0 ? '- ${money(s, cart.discount)}' : '',
                      color: cart.discount > 0 ? AppColors.green : primary,
                    ),
                  ),
                  if (cart.tax > 0) TotalRow(label: s.tr('الضريبة', 'Tax'), value: money(s, cart.tax)),
                  const Divider(height: 14),
                  TotalRow(label: s.tr('الإجمالي', 'Total'), value: money(s, cart.total), big: true),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: CupertinoButton.filled(
                      borderRadius: BorderRadius.circular(14),
                      onPressed: cart.isEmpty ? null : onPay,
                      child: Text(s.tr('الدفع', 'Checkout'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// ورقة الدفع: اختيار العملة، طريقة الدفع، المبلغ المستلم والباقي، والآجل
Future<void> showPaymentSheet(BuildContext context) async {
  final currencies = await CurrencyService.instance.usable();
  if (!context.mounted) return;
  final sale = await showModalBottomSheet<Sale>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: IosColors.groupedBg(context),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (_) => _PaymentSheet(currencies: currencies),
  );
  if (sale != null && context.mounted) {
    await showReceiptSheet(context, sale, success: true);
  }
}

class _PaymentSheet extends StatefulWidget {
  final List<Currency> currencies;
  const _PaymentSheet({required this.currencies});

  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  final cart = CartController.instance;
  final _tendered = TextEditingController();
  late Currency _cur = widget.currencies.firstWhere((c) => c.isBase, orElse: () => widget.currencies.first);
  PayMethod _method = PayMethod.cash;
  bool _busy = false;

  @override
  void dispose() {
    _tendered.dispose();
    super.dispose();
  }

  double get _totalFc => _round(cart.total / _cur.rate);
  double get _tenderedFc => _tendered.text.trim().isEmpty ? _totalFc : parseNum(_tendered.text);
  double get _changeFc => (_tenderedFc - _totalFc).clamp(0, double.infinity).toDouble();
  double get _dueFc => _method == PayMethod.credit ? _totalFc : (_totalFc - _tenderedFc).clamp(0, double.infinity).toDouble();

  double _round(double v) {
    final f = _cur.decimals == 0 ? 1 : (_cur.decimals == 1 ? 10 : 100);
    return (v * f).ceil() / f;
  }

  /// مبالغ نقدية سريعة مقترحة
  List<double> get _quick {
    final t = _totalFc;
    if (t <= 0) return const [];
    final steps = _cur.decimals == 0 ? <double>[100, 500, 1000, 5000, 10000] : <double>[1, 5, 10, 50, 100];
    final out = <double>{};
    for (final st in steps) {
      final v = (t / st).ceil() * st;
      if (v > t) out.add(v);
      if (out.length >= 3) break;
    }
    return out.toList();
  }

  Future<void> _confirm() async {
    final s = AppStrings.of(context);
    if (_busy) return;
    final due = _dueFc;
    if (due > 0.001 && cart.customer == null) {
      final p = await pickCustomer(context);
      if (p == null) {
        if (mounted) showSnack(context, s.tr('البيع الآجل يتطلب تحديد العميل', 'Credit sale requires a customer'), error: true);
        return;
      }
      cart.setCustomer(p);
    }
    setState(() => _busy = true);
    try {
      final paidFc = _method == PayMethod.credit ? 0.0 : (_tenderedFc < _totalFc ? _tenderedFc : _totalFc);
      final sale = await SalesService.instance.checkout(
        cart: cart,
        currency: _cur,
        method: _method,
        paidFc: paidFc,
        tenderedFc: _method == PayMethod.cash ? _tenderedFc : paidFc,
      );
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.pop(context, sale);
    } on StateError catch (e) {
      final m = e.message;
      if (mounted) {
        showSnack(
          context,
          m == 'customer_required'
              ? s.tr('البيع الآجل يتطلب تحديد العميل', 'Credit sale requires a customer')
              : m.startsWith('stock:')
                  ? s.tr('الكمية غير كافية: ${m.substring(6)}', 'Insufficient stock: ${m.substring(6)}')
                  : m,
          error: true,
        );
      }
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    final bottom = MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom;

    Widget chip(String label, bool sel, VoidCallback onTap, {IconData? icon}) => GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: sel ? primary : IosColors.card(context),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 17, color: sel ? Colors.white : primary),
                  const SizedBox(width: 6),
                ],
                Text(label,
                    style: TextStyle(fontWeight: FontWeight.w700, color: sel ? Colors.white : IosColors.label(context))),
              ],
            ),
          ),
        );

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetGrabber(),
              Text(s.tr('الدفع', 'Payment'),
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: IosColors.label(context))),
              const SizedBox(height: 12),
              // الإجمالي
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(18)),
                child: Column(
                  children: [
                    Text(s.tr('المطلوب', 'Amount due'), style: TextStyle(color: Colors.white.withValues(alpha: 0.85))),
                    const SizedBox(height: 4),
                    FittedBox(
                      child: Text(moneyIn(_cur, _totalFc),
                          style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800)),
                    ),
                    if (!_cur.isBase)
                      Text('${money(s, cart.total)}  •  1 ${_cur.code} = ${formatMoney(_cur.rate)}',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12.5)),
                  ],
                ),
              ),
              // العملة
              if (widget.currencies.length > 1) ...[
                const SizedBox(height: 16),
                Text(s.tr('العملة', 'Currency'), style: TextStyle(color: IosColors.secondary(context), fontSize: 13)),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final c in widget.currencies)
                    chip('${c.code} ${c.symbol}', c.code == _cur.code, () => setState(() {
                          _cur = c;
                          _tendered.clear();
                        })),
                ]),
              ],
              // طريقة الدفع
              const SizedBox(height: 16),
              Text(s.tr('طريقة الدفع', 'Payment method'), style: TextStyle(color: IosColors.secondary(context), fontSize: 13)),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final m in PayMethod.values)
                  chip(m.label(s.isArabic), m == _method, () => setState(() {
                        _method = m;
                        _tendered.clear();
                      }), icon: m.icon),
              ]),
              if (_method != PayMethod.credit) ...[
                const SizedBox(height: 16),
                Text(
                  _method == PayMethod.cash
                      ? s.tr('المبلغ المستلم (${_cur.code})', 'Cash received (${_cur.code})')
                      : s.tr('المبلغ المدفوع (${_cur.code}) — أقل من الإجمالي = آجل جزئي',
                          'Amount paid (${_cur.code}) — less = partial credit'),
                  style: TextStyle(color: IosColors.secondary(context), fontSize: 13),
                ),
                const SizedBox(height: 6),
                CupertinoTextField(
                  controller: _tendered,
                  keyboardType: numKeyboard,
                  placeholder: formatQty(_totalFc),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: IosColors.label(context)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(color: IosColors.card(context), borderRadius: BorderRadius.circular(12)),
                  onChanged: (_) => setState(() {}),
                ),
                if (_method == PayMethod.cash && _quick.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    chip(s.tr('المبلغ بالضبط', 'Exact'), _tendered.text.isEmpty, () => setState(() => _tendered.clear())),
                    for (final q in _quick)
                      chip(formatMoney(q, decimals: _cur.decimals), parseNum(_tendered.text) == q,
                          () => setState(() => _tendered.text = formatQty(q))),
                  ]),
                ],
              ],
              const SizedBox(height: 14),
              if (_changeFc > 0 && _method == PayMethod.cash)
                TotalRow(label: s.tr('الباقي للعميل', 'Change'), value: moneyIn(_cur, _changeFc), big: true, color: AppColors.green),
              if (_dueFc > 0.001)
                TotalRow(
                  label: '${s.tr('المتبقي آجل على', 'Credit to')} ${cart.customer?.name ?? s.tr('(اختر عميلاً)', '(select customer)')}',
                  value: moneyIn(_cur, _dueFc),
                  big: true,
                  color: AppColors.warning,
                ),
              const SizedBox(height: 12),
              CupertinoButton.filled(
                borderRadius: BorderRadius.circular(14),
                onPressed: _busy ? null : _confirm,
                child: _busy
                    ? const CupertinoActivityIndicator(color: Colors.white)
                    : Text(s.tr('تأكيد البيع', 'Confirm sale'), style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
