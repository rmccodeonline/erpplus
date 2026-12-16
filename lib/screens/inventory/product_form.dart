import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/localization/app_strings.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../services/inventory_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/ios_page.dart';
import '../../widgets/ios_widgets.dart';

/// إضافة / تعديل صنف
class ProductFormScreen extends StatefulWidget {
  final Product? product;
  final String? initialBarcode;
  const ProductFormScreen({super.key, this.product, this.initialBarcode});

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final inv = InventoryService.instance;
  late final _name = TextEditingController(text: widget.product?.name ?? '');
  late final _barcode = TextEditingController(text: widget.product?.barcode ?? widget.initialBarcode ?? '');
  late final _sku = TextEditingController(text: widget.product?.sku ?? '');
  late final _unit = TextEditingController(text: widget.product?.unit ?? '');
  late final _cost = TextEditingController(text: _n(widget.product?.cost));
  late final _price = TextEditingController(text: _n(widget.product?.price));
  late final _stock = TextEditingController();
  late final _min = TextEditingController(text: _n(widget.product?.minStock));
  late final _tax = TextEditingController(text: widget.product == null ? '' : _n(widget.product!.taxRate * 100));
  int? _categoryId;
  bool _track = true;
  bool _saving = false;
  List<ProductCategory> _cats = [];

  static String _n(double? v) => v == null || v == 0 ? '' : formatQty(v);

  @override
  void initState() {
    super.initState();
    _categoryId = widget.product?.categoryId;
    _track = widget.product?.trackStock ?? true;
    _loadCats();
  }

  Future<void> _loadCats() async {
    final c = await inv.categories();
    if (mounted) setState(() => _cats = c);
  }

  @override
  void dispose() {
    for (final c in [_name, _barcode, _sku, _unit, _cost, _price, _stock, _min, _tax]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickCategory() async {
    final s = AppStrings.of(context);
    final picked = await iosPick<int>(
      context,
      title: s.tr('التصنيف', 'Category'),
      selected: _categoryId,
      options: [
        (-1, s.tr('بدون تصنيف', 'No category')),
        for (final c in _cats) (c.id, c.name),
        (-2, s.tr('+ تصنيف جديد', '+ New category')),
      ],
    );
    if (picked == null || !mounted) return;
    if (picked == -2) {
      final name = await iosPrompt(context, title: s.tr('تصنيف جديد', 'New category'), placeholder: s.tr('الاسم', 'Name'));
      if (name == null || name.trim().isEmpty) return;
      final id = await inv.addCategory(name);
      await _loadCats();
      if (mounted) setState(() => _categoryId = id);
    } else {
      setState(() => _categoryId = picked == -1 ? null : picked);
    }
  }

  Future<void> _save() async {
    final s = AppStrings.of(context);
    final name = _name.text.trim();
    final price = parseNum(_price.text);
    final cost = parseNum(_cost.text);
    if (name.isEmpty) {
      showSnack(context, s.tr('اسم الصنف مطلوب', 'Name is required'), error: true);
      return;
    }
    if (price <= 0) {
      showSnack(context, s.tr('سعر البيع مطلوب', 'Price is required'), error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final unit = _unit.text.trim().isEmpty ? s.tr('قطعة', 'pcs') : _unit.text.trim();
      if (widget.product == null) {
        await inv.addProduct(
          name: name,
          sku: _sku.text,
          barcode: _barcode.text,
          categoryId: _categoryId,
          unit: unit,
          cost: cost,
          price: price,
          openingStock: parseNum(_stock.text),
          minStock: parseNum(_min.text),
          taxRate: parseNum(_tax.text) / 100,
          trackStock: _track,
        );
      } else {
        await inv.updateProduct(
          widget.product!.id,
          name: name,
          sku: _sku.text,
          barcode: _barcode.text,
          categoryId: _categoryId,
          unit: unit,
          cost: cost,
          price: price,
          minStock: parseNum(_min.text),
          taxRate: parseNum(_tax.text) / 100,
          trackStock: _track,
        );
      }
      if (!mounted) return;
      showSnack(context, s.tr('تم حفظ الصنف', 'Product saved'), success: true);
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().contains('UNIQUE')
          ? s.tr('الباركود مستخدم لصنف آخر', 'Barcode already used')
          : e.toString();
      showSnack(context, msg, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final editing = widget.product != null;
    final catName = _cats.where((c) => c.id == _categoryId).map((c) => c.name).firstOrNull;
    final price = parseNum(_price.text);
    final cost = parseNum(_cost.text);
    final margin = price > 0 ? (price - cost) / price * 100 : 0;

    return IosPage(
      title: editing ? s.tr('تعديل صنف', 'Edit product') : s.tr('صنف جديد', 'New product'),
      trailing: _saving
          ? const CupertinoActivityIndicator()
          : CupertinoButton(padding: EdgeInsets.zero, onPressed: _save, child: Text(s.tr('حفظ', 'Save'))),
      slivers: [
        SliverList.list(children: [
          IosGroup(
            header: s.tr('البيانات الأساسية', 'Basics'),
            children: [
              IosFieldRow(label: s.tr('الاسم', 'Name'), controller: _name, placeholder: s.tr('مثال: حليب 1 لتر', 'e.g. Milk 1L'), autofocus: !editing),
              IosFieldRow(label: s.tr('الباركود', 'Barcode'), controller: _barcode, placeholder: s.tr('اختياري', 'Optional'), keyboardType: TextInputType.number),
              IosFieldRow(label: s.tr('رمز الصنف', 'SKU'), controller: _sku, placeholder: s.tr('اختياري', 'Optional')),
              IosFieldRow(label: s.tr('الوحدة', 'Unit'), controller: _unit, placeholder: s.tr('قطعة، كيلو، كرتون…', 'pcs, kg, box…')),
              IosRow(
                title: s.tr('التصنيف', 'Category'),
                value: catName ?? s.tr('بدون', 'None'),
                chevron: true,
                onTap: _pickCategory,
              ),
            ],
          ),
          IosGroup(
            header: s.tr('الأسعار (بالريال اليمني)', 'Pricing (YER)'),
            footer: price > 0 ? '${s.tr('هامش الربح', 'Margin')}: ${margin.toStringAsFixed(1)}%' : null,
            children: [
              IosFieldRow(
                label: s.tr('سعر البيع', 'Price'),
                controller: _price,
                keyboardType: numKeyboard,
                placeholder: '0',
                onChanged: (_) => setState(() {}),
              ),
              IosFieldRow(
                label: s.tr('التكلفة', 'Cost'),
                controller: _cost,
                keyboardType: numKeyboard,
                placeholder: '0',
                onChanged: (_) => setState(() {}),
              ),
              IosFieldRow(label: s.tr('الضريبة %', 'Tax %'), controller: _tax, keyboardType: numKeyboard, placeholder: '0'),
            ],
          ),
          IosGroup(
            header: s.tr('المخزون', 'Stock'),
            footer: editing
                ? s.tr('لتعديل الكمية استخدم "تسوية المخزون" من صفحة الصنف.', 'Use "Adjust stock" to change quantity.')
                : s.tr('الرصيد الافتتاحي يُسجل محاسبياً على رأس المال.', 'Opening stock is posted against capital.'),
            children: [
              IosRow(
                title: s.tr('تتبع الكمية', 'Track quantity'),
                trailing: CupertinoSwitch(value: _track, onChanged: (v) => setState(() => _track = v)),
              ),
              if (_track && !editing)
                IosFieldRow(label: s.tr('الكمية الحالية', 'Opening qty'), controller: _stock, keyboardType: numKeyboard, placeholder: '0'),
              if (_track)
                IosFieldRow(label: s.tr('حد التنبيه', 'Min stock'), controller: _min, keyboardType: numKeyboard, placeholder: '0'),
            ],
          ),
        ]),
      ],
    );
  }
}
