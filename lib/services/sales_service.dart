import 'package:flutter/foundation.dart';

import '../data/db.dart';
import '../data/models.dart';
import 'accounting_service.dart';
import 'inventory_service.dart';

/// سطر في سلة الكاشير
class CartLine {
  final Product product;
  double qty;
  double price; // سعر الوحدة بالعملة الأساسية (قابل للتعديل)
  CartLine(this.product, {this.qty = 1}) : price = product.price;

  double get gross => price * qty;
  double get tax => gross * product.taxRate;
}

/// السلة الحالية في الكاشير
class CartController extends ChangeNotifier {
  CartController._();
  static final CartController instance = CartController._();

  final Map<int, CartLine> _lines = {};
  double discountValue = 0;
  bool discountPercent = true;
  Party? customer;
  String note = '';

  List<CartLine> get lines => _lines.values.toList();
  bool get isEmpty => _lines.isEmpty;
  double get count => _lines.values.fold(0.0, (s, l) => s + l.qty);
  double qtyOf(int productId) => _lines[productId]?.qty ?? 0;

  double get subtotal => _lines.values.fold(0.0, (s, l) => s + l.gross);
  double get discount {
    final d = discountPercent ? subtotal * discountValue / 100 : discountValue;
    return d.clamp(0, subtotal).toDouble();
  }

  double get tax {
    final raw = _lines.values.fold(0.0, (s, l) => s + l.tax);
    if (subtotal <= 0) return 0;
    return raw * (1 - discount / subtotal);
  }

  double get total => subtotal - discount + tax;

  /// يعيد رسالة خطأ أو null
  String? add(Product p, {double qty = 1, bool ar = true}) {
    final current = qtyOf(p.id);
    if (p.trackStock && current + qty > p.stock + 0.0001) {
      return ar ? 'الكمية المتوفرة من "${p.name}" هي ${_fmt(p.stock)} فقط' : 'Only ${_fmt(p.stock)} of "${p.name}" in stock';
    }
    _lines.update(p.id, (l) => l..qty += qty, ifAbsent: () => CartLine(p, qty: qty));
    notifyListeners();
    return null;
  }

  String? setQty(int productId, double qty, {bool ar = true}) {
    final l = _lines[productId];
    if (l == null) return null;
    if (qty <= 0) {
      _lines.remove(productId);
    } else {
      if (l.product.trackStock && qty > l.product.stock + 0.0001) {
        return ar ? 'الكمية المتوفرة ${_fmt(l.product.stock)} فقط' : 'Only ${_fmt(l.product.stock)} in stock';
      }
      l.qty = qty;
    }
    notifyListeners();
    return null;
  }

  void setPrice(int productId, double price) {
    final l = _lines[productId];
    if (l == null || price < 0) return;
    l.price = price;
    notifyListeners();
  }

  void remove(int productId) {
    _lines.remove(productId);
    notifyListeners();
  }

  void setDiscount(double v, {required bool percent}) {
    discountPercent = percent;
    discountValue = v < 0 ? 0 : (percent && v > 100 ? 100 : v);
    notifyListeners();
  }

  void setCustomer(Party? p) {
    customer = p;
    notifyListeners();
  }

  void clear() {
    _lines.clear();
    discountValue = 0;
    customer = null;
    note = '';
    notifyListeners();
  }

  // ───────────── الطلبات المعلقة ─────────────
  final List<({DateTime date, List<CartLine> lines, double discount, Party? customer})> held = [];

  void hold() {
    if (_lines.isEmpty) return;
    held.insert(0, (
      date: DateTime.now(),
      lines: _lines.values.map((l) => CartLine(l.product, qty: l.qty)..price = l.price).toList(),
      discount: discount,
      customer: customer,
    ));
    clear();
  }

  void resume(int index) {
    final h = held.removeAt(index);
    _lines
      ..clear()
      ..addEntries(h.lines.map((l) => MapEntry(l.product.id, l)));
    discountValue = h.discount;
    discountPercent = false;
    customer = h.customer;
    notifyListeners();
  }

  static String _fmt(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
}

/// المبيعات: إتمام البيع، المرتجعات، الاستعلام
class SalesService {
  SalesService._();
  static final SalesService instance = SalesService._();

  final _db = AppDatabase.instance;

  /// إتمام عملية البيع وترحيل كل آثارها في Transaction واحدة:
  /// الفاتورة + خصم المخزون + الدفعة + القيد المحاسبي + رصيد العميل
  ///
  /// [paidFc] المبلغ المدفوع فعلياً بعملة البيع (أقل من الإجمالي = آجل جزئي)
  /// [tenderedFc] المبلغ الذي سلّمه العميل نقداً (لحساب الباقي)
  Future<Sale> checkout({
    required CartController cart,
    required Currency currency,
    required PayMethod method,
    required double paidFc,
    double tenderedFc = 0,
  }) async {
    if (cart.isEmpty) throw StateError('empty cart');
    final d = await _db.db;
    final now = DateTime.now();
    final rate = currency.rate;
    final total = cart.total;
    final tax = cart.tax;
    final paid = method == PayMethod.credit ? 0.0 : (paidFc * rate).clamp(0, total).toDouble();
    final due = total - paid;
    if (due > 0.01 && cart.customer == null) {
      throw StateError('customer_required');
    }
    final status = due <= 0.01 ? 'paid' : (paid <= 0.01 ? 'credit' : 'partial');
    late int saleId;
    late String number;

    await d.transaction((txn) async {
      number = await AppDatabase.nextNumber(txn, 'sales', 'INV');
      double costTotal = 0;

      // التحقق من المخزون من قاعدة البيانات (وليس من السلة فقط)
      for (final l in cart.lines) {
        final r = await txn.query('products', where: 'id = ?', whereArgs: [l.product.id], limit: 1);
        if (r.isEmpty) throw StateError('product_missing');
        final p = Product.fromMap(r.first);
        if (p.trackStock && p.stock + 0.0001 < l.qty) {
          throw StateError('stock:${p.name}');
        }
        costTotal += p.cost * l.qty;
      }

      saleId = await txn.insert('sales', {
        'number': number,
        'date': now.toIso8601String(),
        'customer_id': cart.customer?.id,
        'currency': currency.code,
        'rate': rate,
        'subtotal': cart.subtotal,
        'discount': cart.discount,
        'tax': tax,
        'total': total,
        'paid': paid,
        'tendered_fc': method == PayMethod.cash ? (tenderedFc > 0 ? tenderedFc : paidFc) : paidFc,
        'cost_total': costTotal,
        'method': method.name,
        'status': status,
        'note': cart.note,
      });

      final share = cart.subtotal <= 0 ? 0.0 : cart.discount / cart.subtotal;
      for (final l in cart.lines) {
        final r = await txn.query('products', columns: ['cost', 'track_stock'], where: 'id = ?', whereArgs: [l.product.id]);
        final cost = (r.first['cost'] as num).toDouble();
        await txn.insert('sale_items', {
          'sale_id': saleId,
          'product_id': l.product.id,
          'name': l.product.name,
          'qty': l.qty,
          'price': l.price,
          'cost': cost,
          'discount': l.gross * share,
          'tax': l.tax * (1 - share),
        });
        if ((r.first['track_stock'] as num).toInt() == 1) {
          await txn.rawUpdate('UPDATE products SET stock = stock - ?, updated_at = ? WHERE id = ?',
              [l.qty, now.toIso8601String(), l.product.id]);
          await txn.insert('stock_movements', {
            'product_id': l.product.id,
            'type': 'sale',
            'qty': -l.qty,
            'unit_cost': cost,
            'ref_type': 'sale',
            'ref_id': saleId,
            'note': number,
            'date': now.toIso8601String(),
          });
        }
      }

      if (paid > 0) {
        await txn.insert('payments', {
          'date': now.toIso8601String(),
          'direction': 'in',
          'kind': 'sale',
          'party_id': cart.customer?.id,
          'ref_type': 'sale',
          'ref_id': saleId,
          'method': method.name,
          'currency': currency.code,
          'rate': rate,
          'amount_fc': paid / rate,
          'amount': paid,
          'note': number,
        });
      }
      if (due > 0.01 && cart.customer != null) {
        await txn.rawUpdate('UPDATE parties SET balance = balance + ? WHERE id = ?', [due, cart.customer!.id]);
      }

      await AccountingService.post(txn,
          date: now,
          memo: 'فاتورة مبيعات $number',
          refType: 'sale',
          refId: saleId,
          lines: [
            JournalLine(Acc.forMethod(method == PayMethod.credit ? PayMethod.cash : method), debit: paid),
            JournalLine(Acc.receivable, debit: due > 0.01 ? due : 0),
            JournalLine(Acc.sales, credit: total - tax - (due > 0.01 ? 0 : due)),
            JournalLine(Acc.taxPayable, credit: tax),
            JournalLine(Acc.cogs, debit: costTotal),
            JournalLine(Acc.inventory, credit: costTotal),
          ]);
    });

    cart.clear();
    DataBus.instance.changed();
    return (await byId(saleId))!;
  }

  /// إرجاع فاتورة كاملة: إعادة المخزون + رد المبلغ + عكس القيود + تعديل رصيد العميل
  Future<void> returnSale(int saleId, {String note = ''}) async {
    final d = await _db.db;
    final sale = await byId(saleId);
    if (sale == null || sale.isReturned) return;
    final now = DateTime.now();
    await d.transaction((txn) async {
      for (final it in sale.items) {
        if (it.productId == null) continue;
        final r = await txn.query('products', columns: ['track_stock'], where: 'id = ?', whereArgs: [it.productId]);
        if (r.isEmpty || (r.first['track_stock'] as num).toInt() != 1) continue;
        await InventoryService.receive(txn, it.productId!, it.qty, it.cost,
            refType: 'return', refId: saleId, date: now);
      }
      if (sale.paid > 0) {
        await txn.insert('payments', {
          'date': now.toIso8601String(),
          'direction': 'out',
          'kind': 'refund',
          'party_id': sale.customerId,
          'ref_type': 'sale',
          'ref_id': saleId,
          'method': sale.method.name,
          'currency': sale.currency,
          'rate': sale.rate,
          'amount_fc': sale.paid / sale.rate,
          'amount': sale.paid,
          'note': note.isEmpty ? 'مرتجع ${sale.number}' : note,
        });
      }
      if (sale.due > 0.01 && sale.customerId != null) {
        await txn.rawUpdate('UPDATE parties SET balance = balance - ? WHERE id = ?', [sale.due, sale.customerId]);
      }
      await txn.update('sales', {'status': 'returned'}, where: 'id = ?', whereArgs: [saleId]);
      await AccountingService.post(txn,
          date: now,
          memo: 'مرتجع فاتورة ${sale.number}',
          refType: 'return',
          refId: saleId,
          lines: [
            JournalLine(Acc.salesReturns, debit: sale.total - sale.tax - (sale.due > 0.01 ? 0 : sale.due)),
            JournalLine(Acc.taxPayable, debit: sale.tax),
            JournalLine(Acc.forMethod(sale.method == PayMethod.credit ? PayMethod.cash : sale.method), credit: sale.paid),
            JournalLine(Acc.receivable, credit: sale.due > 0.01 ? sale.due : 0),
            JournalLine(Acc.inventory, debit: sale.costTotal),
            JournalLine(Acc.cogs, credit: sale.costTotal),
          ]);
    });
    DataBus.instance.changed();
  }

  /// تحصيل المتبقي على فاتورة آجلة
  Future<void> collectDue(Sale sale, {required double amountFc, required Currency currency, required PayMethod method}) async {
    final d = await _db.db;
    final now = DateTime.now();
    final amount = (amountFc * currency.rate).clamp(0, sale.due).toDouble();
    if (amount <= 0) return;
    await d.transaction((txn) async {
      final newPaid = sale.paid + amount;
      await txn.update('sales', {'paid': newPaid, 'status': (sale.total - newPaid) <= 0.01 ? 'paid' : 'partial'},
          where: 'id = ?', whereArgs: [sale.id]);
      if (sale.customerId != null) {
        await txn.rawUpdate('UPDATE parties SET balance = balance - ? WHERE id = ?', [amount, sale.customerId]);
      }
      await txn.insert('payments', {
        'date': now.toIso8601String(),
        'direction': 'in',
        'kind': 'sale',
        'party_id': sale.customerId,
        'ref_type': 'sale',
        'ref_id': sale.id,
        'method': method.name,
        'currency': currency.code,
        'rate': currency.rate,
        'amount_fc': amount / currency.rate,
        'amount': amount,
        'note': 'تحصيل ${sale.number}',
      });
      await AccountingService.post(txn,
          date: now,
          memo: 'تحصيل فاتورة ${sale.number}',
          refType: 'collection',
          refId: sale.id,
          lines: [
            JournalLine(Acc.forMethod(method == PayMethod.credit ? PayMethod.cash : method), debit: amount),
            JournalLine(Acc.receivable, credit: amount),
          ]);
    });
    DataBus.instance.changed();
  }

  Future<Sale?> byId(int id) async {
    final d = await _db.db;
    final r = await d.rawQuery('''
      SELECT s.*, p.name AS customer_name FROM sales s LEFT JOIN parties p ON p.id = s.customer_id
      WHERE s.id = ? LIMIT 1
    ''', [id]);
    if (r.isEmpty) return null;
    final items = await d.query('sale_items', where: 'sale_id = ?', whereArgs: [id], orderBy: 'id');
    return Sale.fromMap(r.first, items: items.map(SaleItem.fromMap).toList());
  }

  Future<List<Sale>> list({DateRange? range, String query = '', int limit = 200}) async {
    final d = await _db.db;
    final where = <String>[];
    final args = <Object>[];
    if (range != null) {
      where.add('s.date >= ? AND s.date < ?');
      args.addAll([range.fromIso, range.toIso]);
    }
    if (query.trim().isNotEmpty) {
      where.add('(s.number LIKE ? OR p.name LIKE ?)');
      args.addAll(['%${query.trim()}%', '%${query.trim()}%']);
    }
    final r = await d.rawQuery('''
      SELECT s.*, p.name AS customer_name FROM sales s LEFT JOIN parties p ON p.id = s.customer_id
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      ORDER BY s.id DESC LIMIT $limit
    ''', args);
    return r.map((m) => Sale.fromMap(m)).toList();
  }
}
