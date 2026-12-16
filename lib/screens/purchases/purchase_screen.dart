import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/localization/app_strings.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../services/currency_service.dart';
import '../../services/inventory_service.dart';
import '../../services/party_service.dart';
import '../../services/purchase_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/db_builder.dart';
import '../../widgets/ios_page.dart';
import '../../widgets/ios_widgets.dart';
import '../pos/pos_widgets.dart';

/// توريد بضاعة (فاتورة شراء): يزيد المخزون ويحدّث متوسط التكلفة
class PurchaseScreen extends StatefulWidget {
  const PurchaseScreen({super.key});

  @override
  State<PurchaseScreen> createState() => _PurchaseScreenState();
}

class _PurchaseScreenState extends State<PurchaseScreen> {
  final List<PurchaseLine> _lines = [];
  Party? _supplier;
  Currency? _currency;
  PayMethod _method = PayMethod.cash;
  final _paid = TextEditingController();
  final _note = TextEditingController();
  bool _saving = false;
  bool _paidEdited = false;

  @override
  void initState() {
    super.initState();
    CurrencyService.instance.base().then((c) {
      if (mounted) setState(() => _currency = c);
    });
  }

  @override
  void dispose() {
    _paid.dispose();
    _note.dispose();
    super.dispose();
  }

  double get _totalFc => _lines.fold(0.0, (s, l) => s + l.totalFc);

  void _syncPaid() {
    if (!_paidEdited) _paid.text = _totalFc == 0 ? '' : formatQty(_totalFc);
  }

  Future<void> _addProduct() async {
    final s = AppStrings.of(context);
    final products = await InventoryService.instance.products();
    if (!mounted) return;
    if (products.isEmpty) {
      showSnack(context, s.tr('أضف أصنافاً أولاً من شاشة المخزون', 'Add products first'), error: true);
      return;
    }
    final p = await showModalBottomSheet<Product>(
      context: context,
      isScrollControlled: true,
      backgroundColor: IosColors.groupedBg(context),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => _ProductPicker(products: products),
    );
    if (p == null || !mounted) return;
    final rate = _currency?.rate ?? 1;
    setState(() {
      final existing = _lines.where((l) => l.product.id == p.id).firstOrNull;
      if (existing != null) {
        existing.qty += 1;
      } else {
        _lines.add(PurchaseLine(p, qty: 1, costFc: rate > 0 ? p.cost / rate : p.cost));
      }
      _syncPaid();
    });
  }

  Future<void> _pickSupplier() async {
    final s = AppStrings.of(context);
    final list = await PartyService.instance.list('S');
    if (!mounted) return;
    final id = await iosPick<int>(context, title: s.tr('المورد', 'Supplier'), selected: _supplier?.id, options: [
      (-1, s.tr('بدون مورد (شراء نقدي)', 'No supplier (cash)')),
      for (final p in list) (p.id, p.name),
      (-2, s.tr('+ مورد جديد', '+ New supplier')),
    ]);
    if (id == null || !mounted) return;
    if (id == -2) {
      final name = await iosPrompt(context, title: s.tr('مورد جديد', 'New supplier'), placeholder: s.tr('الاسم', 'Name'));
      if (name == null || name.trim().isEmpty) return;
      final newId = await PartyService.instance.add('S', name: name);
      final p = await PartyService.instance.byId(newId);
      if (mounted) setState(() => _supplier = p);
    } else {
      setState(() => _supplier = id == -1 ? null : list.firstWhere((p) => p.id == id));
    }
  }

  Future<void> _pickCurrency() async {
    final s = AppStrings.of(context);
    final list = await CurrencyService.instance.usable();
    if (!mounted) return;
    final code = await iosPick<String>(context,
        title: s.tr('عملة الفاتورة', 'Invoice currency'),
        selected: _currency?.code,
        options: [for (final c in list) (c.code, '${c.code} — ${c.name(s.isArabic)}')]);
    if (code == null) return;
    final old = _currency;
    final c = list.firstWhere((x) => x.code == code);
    setState(() {
      // تحويل تكاليف السطور للعملة الجديدة
      for (final l in _lines) {
        if (old != null) l.costFc = CurrencyService.convert(l.costFc, old, c);
      }
      _currency = c;
      _paidEdited = false;
      _syncPaid();
    });
  }

  Future<void> _save() async {
    final s = AppStrings.of(context);
    if (_lines.isEmpty || _currency == null) return;
    final paid = parseNum(_paid.text);
    if (paid + 0.001 < _totalFc && _supplier == null) {
      showSnack(context, s.tr('اختر المورد لتسجيل المتبقي آجلاً', 'Choose a supplier for the unpaid balance'), error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await PurchaseService.instance.create(
        lines: _lines,
        currency: _currency!,
        supplier: _supplier,
        paidFc: paid,
        method: _method,
        note: _note.text,
      );
      if (!mounted) return;
      showSnack(context, s.tr('تم تسجيل التوريد وتحديث المخزون', 'Purchase saved, stock updated'), success: true);
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final c = _currency;
    return IosPage(
      title: s.tr('توريد بضاعة', 'Receive stock'),
      trailing: _saving
          ? const CupertinoActivityIndicator()
          : CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: _lines.isEmpty ? null : _save,
              child: Text(s.tr('حفظ', 'Save')),
            ),
      slivers: [
        SliverList.list(children: [
          IosGroup(children: [
            IosRow(
              icon: CupertinoIcons.building_2_fill,
              iconColors: const [Color(0xFFFFB340), Color(0xFFFF7A00)],
              title: s.tr('المورد', 'Supplier'),
              value: _supplier?.name ?? s.tr('بدون', 'None'),
              chevron: true,
              onTap: _pickSupplier,
            ),
            IosRow(
              icon: CupertinoIcons.money_dollar_circle_fill,
              iconColors: const [Color(0xFF4CD964), Color(0xFF1E9E4A)],
              title: s.tr('العملة', 'Currency'),
              value: c == null ? '…' : '${c.code} (${c.symbol})',
              chevron: true,
              onTap: _pickCurrency,
            ),
          ]),
          IosSectionHeader(s.tr('الأصناف', 'Items')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                for (final l in _lines)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: IosColors.card(context), borderRadius: BorderRadius.circular(14)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(l.product.name,
                                  style: TextStyle(fontWeight: FontWeight.w600, color: IosColors.label(context))),
                            ),
                            GestureDetector(
                              onTap: () => setState(() {
                                _lines.remove(l);
                                _syncPaid();
                              }),
                              child: const Icon(CupertinoIcons.xmark_circle_fill, color: IosColors.red, size: 22),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            QtyStepper(
                              qty: l.qty,
                              onMinus: () => setState(() {
                                if (l.qty <= 1) {
                                  _lines.remove(l);
                                } else {
                                  l.qty -= 1;
                                }
                                _syncPaid();
                              }),
                              onPlus: () => setState(() {
                                l.qty += 1;
                                _syncPaid();
                              }),
                              onTapQty: () async {
                                final v = await iosPrompt(context, title: s.tr('الكمية', 'Quantity'), initial: formatQty(l.qty), number: true);
                                if (v == null) return;
                                final n = parseNum(v);
                                if (n > 0) setState(() {
                                  l.qty = n;
                                  _syncPaid();
                                });
                              },
                            ),
                            const Spacer(),
                            GestureDetector(
                              onTap: () async {
                                final v = await iosPrompt(context,
                                    title: '${s.tr('تكلفة الوحدة', 'Unit cost')} (${c?.code ?? ''})',
                                    initial: formatQty(l.costFc),
                                    number: true);
                                if (v == null) return;
                                setState(() {
                                  l.costFc = parseNum(v);
                                  _syncPaid();
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${s.tr('التكلفة', 'Cost')}: ${c == null ? formatQty(l.costFc) : moneyIn(c, l.costFc)}',
                                  style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                SizedBox(
                  width: double.infinity,
                  child: CupertinoButton(
                    color: IosColors.card(context),
                    onPressed: _addProduct,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(CupertinoIcons.add, color: Theme.of(context).colorScheme.primary),
                        const SizedBox(width: 6),
                        Text(s.tr('إضافة صنف', 'Add item'),
                            style: TextStyle(color: Theme.of(context).colorScheme.primary)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          IosGroup(
            header: s.tr('الدفع', 'Payment'),
            footer: _supplier != null && parseNum(_paid.text) + 0.001 < _totalFc
                ? '${s.tr('المتبقي يُسجل آجلاً على المورد', 'Remaining is recorded as payable')}: ${c == null ? '' : moneyIn(c, _totalFc - parseNum(_paid.text))}'
                : null,
            children: [
              IosRow(title: s.tr('الإجمالي', 'Total'), value: c == null ? '' : moneyIn(c, _totalFc)),
              IosFieldRow(
                label: s.tr('المدفوع', 'Paid'),
                controller: _paid,
                keyboardType: numKeyboard,
                placeholder: '0',
                onChanged: (_) => setState(() => _paidEdited = true),
              ),
              IosRow(
                title: s.tr('طريقة الدفع', 'Method'),
                value: _method.label(s.isArabic),
                chevron: true,
                onTap: () async {
                  final m = await iosPick<PayMethod>(context,
                      title: s.tr('طريقة الدفع', 'Method'),
                      selected: _method,
                      options: [for (final m in [PayMethod.cash, PayMethod.card, PayMethod.transfer]) (m, m.label(s.isArabic))]);
                  if (m != null) setState(() => _method = m);
                },
              ),
              IosFieldRow(label: s.tr('ملاحظة', 'Note'), controller: _note, placeholder: s.tr('اختياري', 'Optional')),
            ],
          ),
          const SizedBox(height: 10),
          const _PurchasesHistory(),
        ]),
      ],
    );
  }
}

class _ProductPicker extends StatefulWidget {
  final List<Product> products;
  const _ProductPicker({required this.products});
  @override
  State<_ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends State<_ProductPicker> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final list = widget.products
        .where((p) => _q.isEmpty || p.name.toLowerCase().contains(_q.toLowerCase()) || p.barcode == _q)
        .toList();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      builder: (ctx, controller) => Column(
        children: [
          const SheetGrabber(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: CupertinoSearchTextField(
              autofocus: true,
              placeholder: s.tr('ابحث عن صنف', 'Search product'),
              style: TextStyle(color: IosColors.label(context)),
              onChanged: (v) => setState(() => _q = v.trim()),
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: controller,
              itemCount: list.length,
              itemBuilder: (_, i) => ListTile(
                title: Text(list[i].name, style: TextStyle(color: IosColors.label(context))),
                subtitle: Text('${s.tr('المخزون', 'Stock')}: ${formatQty(list[i].stock)} • ${s.tr('التكلفة', 'Cost')}: ${formatMoney(list[i].cost)}',
                    style: TextStyle(color: IosColors.secondary(context))),
                onTap: () => Navigator.pop(context, list[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PurchasesHistory extends StatelessWidget {
  const _PurchasesHistory();
  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return DbBuilder<List<Map<String, Object?>>>(
      load: () => PurchaseService.instance.list(limit: 20),
      loading: const SizedBox(),
      builder: (context, list) {
        if (list.isEmpty) return const SizedBox();
        return IosGroup(
          header: s.tr('آخر التوريدات', 'Recent purchases'),
          children: [
            for (final m in list)
              IosRow(
                title: '${m['number']}${m['supplier_name'] == null ? '' : ' • ${m['supplier_name']}'}',
                value: money(s, (m['total'] as num).toDouble()),
              ),
          ],
        );
      },
    );
  }
}
